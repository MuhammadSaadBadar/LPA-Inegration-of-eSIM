import 'dart:convert';
import 'dart:typed_data';

import '../messages/es9plus_messages.dart';
import '../util/bytes.dart';
import '../util/log.dart';
import '../messages/es10c_messages.dart';
import 'es9plus/es9plus_interface.dart';
import 'hardware/hardware_interface.dart';

class DownloadManager {
  static const String TAG = "DownloadManager";

  final HardwareInterface _hardware;
  final Es9PlusInterface _es9plus;

  DownloadManager(this._hardware, this._es9plus);

  Future<void> downloadProfile(
    String smdpAddress,
    String matchingId, {
    Function(String)? onStatusUpdate,
  }) async {
    void updateStatus(String msg) {
      Log.info(TAG, msg);
      onStatusUpdate?.call(msg);
    }

    updateStatus("Starting profile download...");
    _es9plus.setSmdpAddress(smdpAddress);

    try {
      await _hardware.setWakeLock(true);
      await _hardware.connect();

      // 1. Get eUICC Challenge
      updateStatus("Step 1/8: Getting eUICC Challenge...");
      final euiccChallenge = await _hardware.getEuiccChallenge();
      final euiccChallengeBase64 = base64.encode(euiccChallenge);

      // 2. Initiate Authentication
      updateStatus("Step 2/8: Initiating Authentication...");
      final initAuthRequest = {
        "header": {
          "functionExecutionStatus": {"status": "InProgress"},
        },
        "euiccChallenge": euiccChallengeBase64,
        "smdpAddress": smdpAddress,
      };

      final initAuthResponse = await _es9plus.initiateAuthentication(
        initAuthRequest,
      );
      final transactionId = initAuthResponse['transactionId'];
      final serverSigned1 = initAuthResponse['serverSigned1'];
      final serverSignature1 = initAuthResponse['serverSignature1'];
      final euiccCiPKIdToBeUsed = initAuthResponse['euiccCiPKIdToBeUsed'];
      final serverCertificate = initAuthResponse['serverCertificate'];

      // 3. Authenticate Server (eUICC)
      updateStatus("Step 3/8: Authenticating Server on eUICC...");
      final authServerApdu = Es9PlusMessages.createAuthenticateServerApdu(
        serverSigned1,
        serverSignature1,
        euiccCiPKIdToBeUsed,
        serverCertificate,
      );
      final authServerResponse = await _hardware.transmitApdu(authServerApdu);
      final authServerResponseBase64 = base64.encode(authServerResponse);

      // 4. Authenticate Client
      updateStatus("Step 4/8: Authenticating Client...");
      final authClientRequest = {
        "transactionId": transactionId,
        "authenticateServerResponse": authServerResponseBase64,
      };
      final authClientResponse = await _es9plus.authenticateClient(
        authClientRequest,
      );

      final smdpSigned2 = authClientResponse['smdpSigned2'];
      final smdpSignature2 = authClientResponse['smdpSignature2'];
      final smdpCertificate = authClientResponse['smdpCertificate'];

      // 5. Prepare Download (eUICC)
      updateStatus("Step 5/8: Preparing Download on eUICC...");
      // For simplicity, hashCc is empty for now
      final prepareDownloadApdu = Es9PlusMessages.createPrepareDownloadApdu(
        smdpSigned2,
        smdpSignature2,
        "",
        smdpCertificate,
      );
      final prepareDownloadResponse = await _hardware.transmitApdu(
        prepareDownloadApdu,
      );
      final prepareDownloadResponseBase64 = base64.encode(
        prepareDownloadResponse,
      );

      // 6. Get Bound Profile Package
      updateStatus("Step 6/8: Downloading Profile Package...");
      final getBppRequest = {
        "transactionId": transactionId,
        "prepareDownloadResponse": prepareDownloadResponseBase64,
      };
      final getBppResponse = await _es9plus.getBoundProfilePackage(
        getBppRequest,
      );
      final boundProfilePackage = getBppResponse['boundProfilePackage'];

      // 7. Load Bound Profile Package (eUICC)
      updateStatus("Step 7/8: Installing Profile on eUICC...");
      await _loadBoundProfilePackage(boundProfilePackage);

      // 8. Process Notifications
      updateStatus("Step 8/8: Finalizing Installation...");
      await processPendingNotifications();

      updateStatus("Success! Profile Installed.");
    } catch (e) {
      Log.error(msg: "Profile download failed", error: e);
      rethrow;
    } finally {
      await _hardware.setWakeLock(false);
      await _hardware.disconnect();
    }
  }

  Future<void> processPendingNotifications() async {
    try {
      Log.debug(TAG, "Checking for notifications to report...");

      // 1. Get List of notifications
      final notifications = await _hardware.getPendingNotifications();
      Log.debug(TAG, "Found ${notifications.length} pending notifications");

      if (notifications.isEmpty) {
        return;
      }

      for (final notification in notifications) {
        await _handleNotification(notification.seqNumber, notification.iccid);
      }
    } catch (e) {
      Log.error(msg: "Error processing notifications", error: e);
      // We don't verify strict success here as the profile is already installed
      // But we should try our best to report it.
    }
  }

  Future<void> _handleNotification(int seqNumber, String iccid) async {
    try {
      final notificationBytes = await _hardware.retrieveNotification(seqNumber);
      final notificationBase64 = base64.encode(notificationBytes);

      Log.debug(TAG, "Sending notification for $iccid (seq: $seqNumber)");

      final handleNotificationRequest = {
        "pendingNotification": notificationBase64,
      };

      await _es9plus.handleNotification(handleNotificationRequest);

      Log.debug(TAG, "Notification sent. Removing from eUICC...");
      await _hardware.removeNotification(seqNumber);

      Log.info(TAG, "Notification processed successfully for seq: $seqNumber");
    } catch (e) {
      Log.error(msg: "Failed to handle notification $seqNumber", error: e);
      // If we fail to send to server, we might NOT want to remove it,
      // so it can be retried later.
      // For now, we just log it.
    }
  }

  Future<void> _loadBoundProfilePackage(String bppBase64) async {
    final bpp = base64.decode(bppBase64);

    // SGP.22: BoundProfilePackage is a sequence of tags.
    // We need to split them and send them as segmented STORE DATA APDUs if they are large.
    // For now, let's implement basic segmentation.

    final segments = Bytes.split(
      Uint8List.fromList(bpp),
      240,
    ); // Standard APDU length
    for (int i = 0; i < segments.length; i++) {
      final isLast = i == segments.length - 1;
      final cla = isLast ? 0x80 : 0x81; // 0x81 means more segments coming
      final segment = segments[i];

      final header = Uint8List.fromList([
        cla,
        0xE2,
        0x91,
        0x00,
        segment.length,
      ]);
      final apdu = Bytes.concatenate([header, segment]);

      final response = await _hardware.transmitApdu(apdu);
      ES10cMessages.checkResponseSuccess(response);
    }
  }
}

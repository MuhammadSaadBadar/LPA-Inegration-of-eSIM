import 'dart:convert';
import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';
import 'package:esim_lpa_flutter/util/log.dart';
import 'package:flutter/services.dart';

import '../../messages/es10c_messages.dart';
import '../../messages/pending_notification.dart';
import '../../providers/lpa_state.dart';
import '../../util/bytes.dart';
import '../../util/error_handler.dart';
import '../../util/lpa_exception.dart';
import '../dtos/euicc_info.dart';

class HardwareInterface {
  static const String TAG = "HardwareInterface";
  static const MethodChannel _channel = MethodChannel(
    'com.infineon.esim.lpa/hardware',
  );

  static int _connectionCount = 0;
  static bool _isDisconnecting = false;

  Future<void> connect() async {
    _connectionCount++;
    Log.debug(TAG, "Request connect. Active consumers: $_connectionCount");

    // Always call connect to ensure native side is ready.
    // The native implementation checks 'isConnected' and returns immediately if so.
    // This handles cases where native connection might have been lost but Dart count > 0.
    try {
      await _channel.invokeMethod('connect');
    } catch (e) {
      _connectionCount--;
      // Categorize the error using ErrorHandler
      final lpaError = ErrorHandler.categorize(
        e,
        context: 'HardwareInterface.connect',
      );
      throw lpaError;
    }
  }

  Future<void> disconnect() async {
    if (_connectionCount > 0) {
      _connectionCount--;
    }
    Log.debug(TAG, "Request disconnect. Active consumers: $_connectionCount");

    if (_connectionCount == 0) {
      Log.debug(TAG, "Disconnecting from eUICC (last consumer left)...");
      try {
        _isDisconnecting = true;
        await _channel.invokeMethod('disconnect');
      } finally {
        _isDisconnecting = false;
      }
    } else {
      Log.debug(TAG, "Keeping eUICC connection alive for other consumers.");
    }
  }

  Future<Uint8List> transmitApdu(Uint8List command) async {
    // Log.debug(TAG, "APDU -> ${command.toHexString()}");
    try {
      final result = await _channel.invokeMethod('transmit', command);
      return result as Uint8List;
    } on PlatformException catch (e) {
      if (e.message != null && e.message!.contains("Not connected")) {
        Log.warn(TAG, "APDU failed: Not connected. Attempting to reconnect...");
        try {
          await _channel.invokeMethod('connect');
          final result = await _channel.invokeMethod('transmit', command);
          return result as Uint8List;
        } catch (re) {
          Log.error(msg: "Reconnection/Retransmission failed", error: re);
          throw Exception(
            "APDU Transmission failed after reconnect: ${re.toString()}",
          );
        }
      }
      Log.error(msg: "Error sending APDU", error: e);
      throw Exception("APDU Transmission failed: ${e.message}");
    }
  }

  Future<List<ProfileMetadata>> getProfilesInfo() async {
    Log.debug(TAG, "Requesting Profiles Info...");
    final request = ES10cMessages.createGetProfilesInfoRequest();
    final response = await transmitApdu(request);
    return ES10cMessages.parseProfileInfoList(response);
  }

  Future<Uint8List> getEuiccInfo() async {
    Log.debug(TAG, "Requesting eUICC Info...");
    final request = ES10cMessages.createGetEuiccInfoRequest();
    return await transmitApdu(request);
  }

  Future<Uint8List> getEuiccChallenge() async {
    Log.debug(TAG, "Requesting eUICC Challenge...");
    final request = ES10cMessages.createGetEuiccChallengeRequest();
    final response = await transmitApdu(request);
    return ES10cMessages.parseEuiccChallenge(response);
  }

  Future<void> enableProfile(String iccid) async {
    Log.debug(TAG, "Enabling Profile $iccid...");
    final request = ES10cMessages.createEnableProfileRequest(iccid);
    final response = await transmitApdu(request);
    ES10cMessages.checkResponseSuccess(response);
  }

  Future<void> disableProfile(String iccid) async {
    Log.debug(TAG, "Disabling Profile $iccid...");
    final request = ES10cMessages.createDisableProfileRequest(iccid);
    final response = await transmitApdu(request);
    ES10cMessages.checkResponseSuccess(response);
  }

  Future<void> deleteProfile(String iccid) async {
    Log.debug(TAG, "Deleting Profile $iccid...");
    final request = ES10cMessages.createDeleteProfileRequest(iccid);
    final response = await transmitApdu(request);
    ES10cMessages.checkResponseSuccess(response);
  }

  Future<List<PendingNotification>> getPendingNotifications() async {
    Log.debug(TAG, "Listing pending notifications...");
    final request = ES10cMessages.createListNotificationRequest();
    final response = await transmitApdu(request);
    return ES10cMessages.parseNotificationList(response);
  }

  Future<Uint8List> retrieveNotification(int seqNumber) async {
    Log.debug(TAG, "Retrieving notification $seqNumber...");
    final request = ES10cMessages.createRetrieveNotificationRequest(seqNumber);
    return await transmitApdu(request);
  }

  Future<void> removeNotification(int seqNumber) async {
    Log.debug(TAG, "Removing notification $seqNumber...");
    final request = ES10cMessages.createRemoveNotificationRequest(seqNumber);
    final response = await transmitApdu(request);
    ES10cMessages.checkResponseSuccess(response);
  }

  Future<EuiccInfo> getEuiccDetails() async {
    Log.debug(TAG, "Fetching eUICC details...");

    // 1. Get EID
    final eidRequest = ES10cMessages.createGetEidRequest();
    final eidResponse = await transmitApdu(eidRequest);
    final eid = ES10cMessages.parseEidResponse(eidResponse);

    // 2. Get Info (SVN)
    // Note: Some cards might not support BF20 standardly or return empty
    String? svn;
    try {
      final infoRequest = ES10cMessages.createGetEuiccInfoRequest();
      final infoResponse = await transmitApdu(infoRequest);
      svn = ES10cMessages.parseEuiccInfoSvn(infoResponse);
    } catch (e) {
      Log.warn(TAG, "Failed to get/parse EuiccInfo: $e");
    }

    return EuiccInfo(eid: eid, svn: svn);
  }

  Future<void> setWakeLock(bool enable) async {
    try {
      await _channel.invokeMethod('setWakeLock', {'enable': enable});
    } catch (e) {
      Log.warn(TAG, "Failed to set WakeLock: $e");
    }
  }
}

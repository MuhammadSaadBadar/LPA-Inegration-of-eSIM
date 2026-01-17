import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';

import '../providers/lpa_state.dart';
import '../util/bytes.dart';
import '../util/lpa_exception.dart';
import 'pending_notification.dart';

class ES10cMessages {
  static const int TAG_GET_PROFILES_INFO = 0xBF2D;
  static const int TAG_PROFILE_INFO_LIST = 0xBF2D;
  static const int TAG_PROFILE_INFO = 0xE3;

  static const int TAG_ENABLE_PROFILE = 0xBF31;
  static const int TAG_DISABLE_PROFILE = 0xBF32;
  static const int TAG_DELETE_PROFILE = 0xBF33;

  static const int TAG_ICCID = 0x5A;
  static const int TAG_ISDP_AID = 0x4F;
  static const int TAG_PROFILE_STATE = 0x9F70;
  static const int TAG_NICKNAME = 0x90;
  static const int TAG_SERVICE_PROVIDER_NAME = 0x91;
  static const int TAG_PROFILE_NAME = 0x92;
  static const int TAG_PROFILE_CLASS = 0x95;

  // Additional tags for eUICC operations
  static const int TAG_GET_EUICC_INFO = 0xBF20;
  static const int TAG_GET_EUICC_CHALLENGE = 0xBF2E;
  static const int TAG_EUICC_CHALLENGE = 0x80;
  static const int TAG_LIST_NOTIFICATION = 0xBF28;
  static const int TAG_RETRIEVE_NOTIFICATION = 0xBF2B;
  static const int TAG_REMOVE_NOTIFICATION = 0xBF30;
  static const int TAG_SEQ_NUMBER = 0x80;

  static const int TAG_GET_EID = 0xBF3E;
  static const int TAG_EID = 0x5A;
  static const int TAG_EUICC_INFO_2 =
      0xBF22; // In SGP.22 GetEuiccInfo1 returns EuiccInfo1, using tag BF20 usually gets basic info but there's structure.
  static const int TAG_SVN = 0x82; // Version tag inside EuiccInfo or similar

  /// Creates a GetProfilesInfo request APDU
  static Uint8List createGetProfilesInfoRequest() {
    // Basic GetProfilesInfo request is just the tag with no content if we want everything
    var obj = _createCustomTagObject(TAG_GET_PROFILES_INFO, Uint8List(0));
    return _wrapInStoreData(obj);
  }

  /// Creates an EnableProfile request APDU
  static Uint8List createEnableProfileRequest(String iccid) {
    var iccidBytes = Bytes.decodeHexString(iccid);
    var iccidObj = _createCustomTagObject(TAG_ICCID, iccidBytes);

    // Build the sequence manually with custom tag
    var seqContent = iccidObj;
    var seq = _createCustomTagObject(TAG_ENABLE_PROFILE, seqContent);

    return _wrapInStoreData(seq);
  }

  /// Creates a DisableProfile request APDU
  static Uint8List createDisableProfileRequest(String iccid) {
    var iccidBytes = Bytes.decodeHexString(iccid);
    var iccidObj = _createCustomTagObject(TAG_ICCID, iccidBytes);

    // Build the sequence manually with custom tag
    var seqContent = iccidObj;
    var seq = _createCustomTagObject(TAG_DISABLE_PROFILE, seqContent);

    return _wrapInStoreData(seq);
  }

  /// Creates a DeleteProfile request APDU
  static Uint8List createDeleteProfileRequest(String iccid) {
    var iccidBytes = Bytes.decodeHexString(iccid);
    var iccidObj = _createCustomTagObject(TAG_ICCID, iccidBytes);

    // Build the sequence manually with custom tag
    var seqContent = iccidObj;
    var seq = _createCustomTagObject(TAG_DELETE_PROFILE, seqContent);

    return _wrapInStoreData(seq);
  }

  /// Creates a GetEuiccInfo request APDU
  static Uint8List createGetEuiccInfoRequest() {
    var obj = _createCustomTagObject(TAG_GET_EUICC_INFO, Uint8List(0));
    return _wrapInStoreData(obj);
  }

  /// Creates a GetEID request APDU
  static Uint8List createGetEidRequest() {
    var obj = _createCustomTagObject(TAG_GET_EID, Uint8List(0));
    return _wrapInStoreData(obj);
  }

  /// Creates a GetEuiccChallenge request APDU
  static Uint8List createGetEuiccChallengeRequest() {
    var obj = _createCustomTagObject(TAG_GET_EUICC_CHALLENGE, Uint8List(0));
    return _wrapInStoreData(obj);
  }

  /// Creates a ListNotification request APDU
  static Uint8List createListNotificationRequest() {
    var obj = _createCustomTagObject(TAG_LIST_NOTIFICATION, Uint8List(0));
    return _wrapInStoreData(obj);
  }

  /// Creates a RetrieveNotification request APDU
  static Uint8List createRetrieveNotificationRequest(int seqNumber) {
    // Encode sequence number as integer
    var seqBytes = Uint8List.fromList([seqNumber]);
    var seqObj = _createCustomTagObject(TAG_SEQ_NUMBER, seqBytes);

    var req = _createCustomTagObject(TAG_RETRIEVE_NOTIFICATION, seqObj);
    return _wrapInStoreData(req);
  }

  /// Creates a RemoveNotification request APDU
  static Uint8List createRemoveNotificationRequest(int seqNumber) {
    // Encode sequence number as integer
    var seqBytes = Uint8List.fromList([seqNumber]);
    var seqObj = _createCustomTagObject(TAG_SEQ_NUMBER, seqBytes);

    var req = _createCustomTagObject(TAG_REMOVE_NOTIFICATION, seqObj);
    return _wrapInStoreData(req);
  }

  /// Creates a custom tagged ASN.1 object
  static Uint8List _createCustomTagObject(int tag, Uint8List content) {
    // Encode the tag
    List<int> encoded = [];

    // Handle multi-byte tags (for tags > 0xFF)
    if (tag > 0xFF) {
      encoded.add((tag >> 8) & 0xFF);
      encoded.add(tag & 0xFF);
    } else {
      encoded.add(tag);
    }

    // Encode length
    if (content.length < 128) {
      encoded.add(content.length);
    } else if (content.length < 256) {
      encoded.add(0x81);
      encoded.add(content.length);
    } else {
      encoded.add(0x82);
      encoded.add((content.length >> 8) & 0xFF);
      encoded.add(content.length & 0xFF);
    }

    // Add content
    encoded.addAll(content);

    return Uint8List.fromList(encoded);
  }

  /// Checks if the response indicates success (Status Word 9000)
  static void checkResponseSuccess(Uint8List response) {
    if (response.length < 2) {
      throw Exception("Invalid response length");
    }
    final statusWord = response.sublist(response.length - 2);
    final sw1 = statusWord[0];
    final sw2 = statusWord[1];

    if (sw1 == 0x90 && sw2 == 0x00) {
      return;
    }

    // Smart Error Handling for common non-eSIM scenarios
    if (sw1 == 0x6A && sw2 == 0x82) {
      throw LpaException(
        type: LpaErrorType.deviceIncompatible,
        message: "Device is not an eSIM (ISD-R File Not Found)",
        technicalDetails:
            "SW: 6A82. The inserted card does not recognize eSIM commands.",
        troubleshootingSteps: [
          "Ensure you inserted an eSIM-capable card, not a standard SIM.",
          "Check if the card is inserted correctly.",
        ],
      );
    }

    if (sw1 == 0x69 && sw2 == 0x85) {
      throw LpaException(
        type: LpaErrorType.deviceIncompatible,
        message: "eSIM is locked or in invalid state",
        technicalDetails: "SW: 6985. Conditions of use not satisfied.",
      );
    }

    if (sw1 == 0x69 && sw2 == 0x99) {
      throw LpaException(
        type: LpaErrorType.permissionDenied,
        message: "Operation not allowed on this SIM",
        technicalDetails: "SW: 6999. Command not allowed.",
      );
    }

    throw Exception(
      "Operation failed with status: ${Bytes.encodeHexString(statusWord)}",
    );
  }

  /// Wraps the ASN.1 command in a STORE DATA APDU
  static Uint8List _wrapInStoreData(Uint8List data) {
    // CLA: 80, INS: E2, P1: 91, P2: 00, Lc: data.length
    var header = Uint8List.fromList([0x80, 0xE2, 0x91, 0x00, data.length]);
    return Bytes.concatenate([header, data]);
  }

  /// Parses the ProfileInfoList response
  static List<ProfileMetadata> parseProfileInfoList(Uint8List response) {
    // Check for success status word (9000) at the end
    if (response.length < 2) return [];
    // final statusWord = Bytes.sub(response, response.length - 2, 2);
    // TODO: Verify statusWord == 9000

    final payload = Bytes.sub(response, 0, response.length - 2);
    if (payload.isEmpty) return [];

    try {
      final parser = ASN1Parser(payload);
      final listObj = parser.nextObject();

      // The response should be tagged with BF2D (which often appears as constructed object)
      // If tag is multi-byte, asn1lib might handle it or we might need to skip bytes.
      // For now, assuming listObj.elements contains the ProfileInfo objects.

      List<ProfileMetadata> profiles = [];

      if (listObj is ASN1Sequence) {
        for (var element in listObj.elements) {
          if (element.tag == TAG_PROFILE_INFO) {
            final profile = _parseProfileInfo(element.contentBytes());
            if (profile != null) {
              profiles.add(profile);
            }
          }
        }
      }

      return profiles;
    } catch (e) {
      print('Error parsing ProfileInfoList: $e');
      return [];
    }
  }

  /// Parses the eUICC Challenge response
  static Uint8List parseEuiccChallenge(Uint8List response) {
    if (response.length < 2) {
      throw Exception("Invalid eUICC challenge response");
    }

    // Check status word
    final statusWord = response.sublist(response.length - 2);
    if (statusWord[0] != 0x90 || statusWord[1] != 0x00) {
      throw Exception(
        "eUICC challenge failed with status: ${Bytes.encodeHexString(statusWord)}",
      );
    }

    final payload = Bytes.sub(response, 0, response.length - 2);
    if (payload.isEmpty) {
      throw Exception("Empty eUICC challenge response");
    }

    try {
      final parser = ASN1Parser(payload);
      final obj = parser.nextObject();

      // Look for the challenge tag (0x80)
      if (obj.tag == TAG_EUICC_CHALLENGE) {
        return obj.contentBytes();
      }

      // If it's a sequence, look inside
      if (obj is ASN1Sequence) {
        for (var element in obj.elements) {
          if (element.tag == TAG_EUICC_CHALLENGE) {
            return element.contentBytes();
          }
        }
      }

      throw Exception("Challenge tag not found in response");
    } catch (e) {
      throw Exception("Error parsing eUICC challenge: $e");
    }
  }

  /// Parses the NotificationList response
  static List<PendingNotification> parseNotificationList(Uint8List response) {
    if (response.length < 2) return [];

    final payload = Bytes.sub(response, 0, response.length - 2);
    if (payload.isEmpty) return [];

    try {
      final parser = ASN1Parser(payload);
      final listObj = parser.nextObject();

      List<PendingNotification> notifications = [];

      if (listObj is ASN1Sequence) {
        for (var element in listObj.elements) {
          final notification = _parseNotificationMetadata(element);
          if (notification != null) {
            notifications.add(notification);
          }
        }
      }

      return notifications;
    } catch (e) {
      print('Error parsing NotificationList: $e');
      return [];
    }
  }

  static PendingNotification? _parseNotificationMetadata(ASN1Object obj) {
    try {
      if (obj is! ASN1Sequence) return null;

      int? seqNumber;
      String? profileManagementOperation;
      String? iccid;

      for (var element in obj.elements) {
        // Parse based on tag
        // Sequence number tag
        if (element.tag == TAG_SEQ_NUMBER || element.tag == 0x80) {
          if (element.contentBytes().isNotEmpty) {
            seqNumber = element.contentBytes()[0];
          }
        }
        // Profile Management Operation tag (0x81)
        else if (element.tag == 0x81) {
          if (element.contentBytes().isNotEmpty) {
            final opCode = element.contentBytes()[0];
            profileManagementOperation = _getOperationName(opCode);
          }
        }
        // ICCID tag
        else if (element.tag == TAG_ICCID) {
          iccid = Bytes.encodeHexString(element.contentBytes());
        }
      }

      // All fields are required for PendingNotification
      if (seqNumber == null ||
          profileManagementOperation == null ||
          iccid == null) {
        return null;
      }

      return PendingNotification(
        seqNumber: seqNumber,
        profileManagementOperation: profileManagementOperation,
        iccid: iccid,
      );
    } catch (e) {
      return null;
    }
  }

  /// Maps operation code to operation name
  static String _getOperationName(int opCode) {
    switch (opCode) {
      case 1:
        return 'install';
      case 2:
        return 'enable';
      case 3:
        return 'disable';
      case 4:
        return 'delete';
      default:
        return 'unknown';
    }
  }

  static ProfileMetadata? _parseProfileInfo(Uint8List bytes) {
    try {
      final parser = ASN1Parser(bytes);
      String iccid = '';
      String? nickname;
      String? serviceProviderName;
      String profileClass = 'operational';
      bool isEnabled = false;

      while (parser.hasNext()) {
        final obj = parser.nextObject();
        switch (obj.tag) {
          case TAG_ICCID:
            iccid = Bytes.encodeHexString(obj.contentBytes());
            break;
          case TAG_NICKNAME:
            nickname = String.fromCharCodes(obj.contentBytes());
            break;
          case TAG_SERVICE_PROVIDER_NAME:
            serviceProviderName = String.fromCharCodes(obj.contentBytes());
            break;
          case TAG_PROFILE_STATE:
            // 0 = disabled, 1 = enabled
            if (obj.contentBytes().isNotEmpty) {
              isEnabled = obj.contentBytes()[0] == 0x01;
            }
            break;
          case TAG_PROFILE_CLASS:
            if (obj.contentBytes().isNotEmpty) {
              final val = obj.contentBytes()[0];
              if (val == 0)
                profileClass = 'test';
              else if (val == 1)
                profileClass = 'provisioning';
              else
                profileClass = 'operational';
            }
            break;
        }
      }

      if (iccid.isEmpty) return null;

      return ProfileMetadata(
        iccid: iccid,
        nickname: nickname,
        serviceProviderName: serviceProviderName,
        profileClass: profileClass,
        isEnabled: isEnabled,
      );
    } catch (e) {
      return null;
    }
  }

  /// Parses the EID response
  static String parseEidResponse(Uint8List response) {
    if (response.length < 2) throw Exception("Invalid response");

    final payload = Bytes.sub(response, 0, response.length - 2);
    if (payload.isEmpty) throw Exception("Empty EID response");

    try {
      final parser = ASN1Parser(payload);
      final obj = parser.nextObject();

      // Usually tagged with 0xBF3E or just the 0x5A tag inside
      if (obj.tag == TAG_EID) {
        return Bytes.encodeHexString(obj.contentBytes());
      }

      if (obj is ASN1Sequence) {
        for (var element in obj.elements) {
          if (element.tag == TAG_EID) {
            return Bytes.encodeHexString(element.contentBytes());
          }
        }
      }

      // Fallback: sometimes raw 5A tag is wrapped differently
      // Simple scan for 5A
      // ...

      throw Exception("EID tag not found");
    } catch (e) {
      throw Exception("Error parsing EID: $e");
    }
  }

  /// Parses the EuiccInfo response
  static String? parseEuiccInfoSvn(Uint8List response) {
    if (response.length < 2) return null;
    final payload = Bytes.sub(response, 0, response.length - 2);

    try {
      final parser = ASN1Parser(payload);
      final obj = parser.nextObject();

      // SGP.22: euiccInfo1 (BF20) -> svn (82)
      if (obj is ASN1Sequence || obj.tag == TAG_GET_EUICC_INFO) {
        // If it is the constructed tag BF20
        var elements = (obj as dynamic)
            .elements; // Dynamic cast as ASN1Object structure varies lib to lib
        if (obj is ASN1Sequence) elements = obj.elements;

        if (elements != null) {
          for (var el in elements) {
            if (el.tag == TAG_SVN) {
              return Bytes.encodeHexString(el.contentBytes());
            }
          }
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}

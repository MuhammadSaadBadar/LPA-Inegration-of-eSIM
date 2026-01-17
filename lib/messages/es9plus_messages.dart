import 'dart:convert';
import 'dart:typed_data';
import 'package:asn1lib/asn1lib.dart';
import '../util/bytes.dart';

class Es9PlusMessages {
  // Tags for ES10b (eUICC to LPA) - often used inside ES9+ messages
  static const int TAG_AUTHENTICATE_SERVER_RESPONSE = 0xBF38;
  static const int TAG_PREPARE_DOWNLOAD_RESPONSE = 0xBF21;
  
  /// Encodes the InitiateAuthentication request (EuiccConfiguredAddresses)
  /// This is actually usually JSON, but some parts are ASN.1
  
  /// Parses the EuiccSigned1 structure if needed
  /// (Usually this comes from the SIM after we send it the SM-DP+ challenge)

  /// Creates AuthenticateServer (ES10b.AuthenticateServer) command for eUICC
  static Uint8List createAuthenticateServerApdu(String serverSigned1Base64, String serverSignature1Base64, String euiccCiPKIdToBeUsedBase64, String serverCertificateBase64) {
    // This command is sent to the eUICC to verify the SM-DP+
    // Tag: BF38
    
    var seq = ASN1Sequence(tag: 0xBF38);
    seq.add(ASN1OctetString(base64Decode(serverSigned1Base64)));
    seq.add(ASN1OctetString(base64Decode(serverSignature1Base64)));
    seq.add(ASN1OctetString(base64Decode(euiccCiPKIdToBeUsedBase64)));
    seq.add(ASN1OctetString(base64Decode(serverCertificateBase64)));

    return _wrapInStoreData(seq.encodedBytes);
  }

  /// Creates PrepareDownload (ES10b.PrepareDownload) command for eUICC
  static Uint8List createPrepareDownloadApdu(String smdpSigned2Base64, String smdpSignature2Base64, String hashCcBase64, String smdpCertificateBase64) {
    // Tag: BF21
    var seq = ASN1Sequence(tag: 0xBF21);
    seq.add(ASN1OctetString(base64Decode(smdpSigned2Base64)));
    seq.add(ASN1OctetString(base64Decode(smdpSignature2Base64)));
    if (hashCcBase64.isNotEmpty) {
      seq.add(ASN1OctetString(base64Decode(hashCcBase64)));
    }
    seq.add(ASN1OctetString(base64Decode(smdpCertificateBase64)));

    return _wrapInStoreData(seq.encodedBytes);
  }

  /// Wraps APDU in STORE DATA
  static Uint8List _wrapInStoreData(Uint8List data) {
    var header = Uint8List.fromList([0x80, 0xE2, 0x91, 0x00, data.length]);
    return Bytes.concatenate([header, data]);
  }
  
  // Helper for base64 (since it's common in ES9+)
  static Uint8List base64Decode(String input) {
    return Uint8List.fromList(base64.decode(input));
  }
}

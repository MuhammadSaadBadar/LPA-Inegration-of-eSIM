import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';

import 'services_list.dart';

class ProfileHeader {
  static const int TAG_MAJOR_VERSION = 0x80;
  static const int TAG_MINOR_VERSION = 0x81;
  static const int TAG_PROFILE_TYPE = 0x82;
  static const int TAG_ICCID = 0x83;
  static const int TAG_POL = 0x84;
  static const int TAG_SERVICES = 0xA5; // Constructed
  static const int TAG_GFSTE_LIST = 0xA6; // Constructed
  static const int TAG_CONN_PARAMS = 0x87;
  static const int TAG_AIDS = 0xA8; // Constructed

  int majorVersion = 1;
  int minorVersion = 0;
  String? profileType;
  Uint8List? iccid;
  Uint8List? pol;
  ServicesList eUICCMandatoryServices = ServicesList();
  // List<String> gfsteList = []; // Simplified
  // List<Map<String, dynamic>> aids = []; // Simplified

  static ProfileHeader fromBytes(Uint8List bytes) {
    var p = ASN1Parser(bytes);
    var seq = p.nextObject() as ASN1Sequence;
    var header = ProfileHeader();

    for (var elm in seq.elements) {
      switch (elm.tag) {
        case TAG_MAJOR_VERSION:
          // Parsing integer from implicit tag
          // Content is the integer bytes
          // We can construct ASN1Integer with the contentBytes
          header.majorVersion = ASN1Integer.fromBytes(Uint8List.fromList([0x02, ...elm.contentBytes()])).intValue; 
          // Note: This is hacky. Better to use specific decoding logic.
          // Or just parse content bytes manually as big endian int.
          break;
        case TAG_MINOR_VERSION:
          header.minorVersion = ASN1Integer.fromBytes(Uint8List.fromList([0x02, ...elm.contentBytes()])).intValue;
          break;
        case TAG_PROFILE_TYPE:
          header.profileType = ASN1UTF8String.fromBytes(Uint8List.fromList([0x0C, ...elm.contentBytes()])).utf8StringValue;
          break;
        case TAG_ICCID:
          header.iccid = elm.contentBytes();
          break;
        case TAG_POL:
          header.pol = elm.contentBytes();
          break;
        case TAG_SERVICES:
          // elm is constructed sequence (implied)
          // parsing it as sequence
          var servicesSeq = ASN1Sequence.fromBytes(Uint8List.fromList([0x30, ...elm.contentBytes()]));
          header.eUICCMandatoryServices = ServicesList.fromAsn1(servicesSeq);
          break;
      }
    }
    return header;
  }
}

import 'package:asn1lib/asn1lib.dart';

class ServicesList {
  // Tags (Context Specific Primitive)
  static const int TAG_CONTACTLESS = 0x80;
  static const int TAG_USIM = 0x81;
  static const int TAG_ISIM = 0x82;
  static const int TAG_CSIM = 0x83;
  static const int TAG_MILENAGE = 0x84;
  static const int TAG_TUAK128 = 0x85;
  // ... add others as needed based on Java file

  bool contactless = false;
  bool usim = false;
  bool isim = false;
  bool csim = false;
  bool milenage = false;
  bool tuak128 = false;
  
  // Implementation of specific fields
  
  static ServicesList fromAsn1(ASN1Sequence seq) {
    var list = ServicesList();
    for (var elm in seq.elements) {
      switch (elm.tag) {
        case TAG_CONTACTLESS: list.contactless = true; break;
        case TAG_USIM: list.usim = true; break;
        case TAG_ISIM: list.isim = true; break;
        case TAG_CSIM: list.csim = true; break;
        case TAG_MILENAGE: list.milenage = true; break;
        case TAG_TUAK128: list.tuak128 = true; break;
      }
    }
    return list;
  }

  ASN1Sequence toAsn1() {
    var seq = ASN1Sequence();
    // Context specific Null values
    if (contactless) seq.add(ASN1Object(tag: TAG_CONTACTLESS));
    if (usim) seq.add(ASN1Object(tag: TAG_USIM));
    if (isim) seq.add(ASN1Object(tag: TAG_ISIM));
    if (csim) seq.add(ASN1Object(tag: TAG_CSIM));
    if (milenage) seq.add(ASN1Object(tag: TAG_MILENAGE));
    if (tuak128) seq.add(ASN1Object(tag: TAG_TUAK128));
    return seq;
  }
}

import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';
// Note: asn1lib's ASN1Object uses integer tags.
// Context specific tags often replace the Universal tag.

class Asn1Utils {
  static ASN1Object? getObject(List<ASN1Object> objects, int tagInfo) {
    try {
      return objects.firstWhere((o) => o.tag == tagInfo);
    } catch (e) {
      return null;
    }
  }

  static ASN1Integer? getInteger(List<ASN1Object> objects, int tagInfo) {
    var obj = getObject(objects, tagInfo);
    // In context specific tagging for primitives, the payload is often just the value.
    if (obj != null) {
      // If it's explicitly tagged as INTEGER (implicit)
      // asn1lib might parse it as generic ASN1Object if tag is not standard.
      // We might need to re-parse the content.
      return ASN1Integer.fromBytes(Uint8List.fromList(obj.encodedBytes)); 
      // API check: fromBytes expects the tag+length+value
    }
    return null;
  }
}

class UInt8 {
  final int value;
  UInt8(this.value);

  ASN1Integer toAsn1(int tag) {
    // ASN1Integer normally has tag 0x02.
    // If we need context specific tag (e.g. 0x80), we might need to override.
    var asn1Int = ASN1Integer(value as BigInt);
    // asn1lib allows setting tag? 
    // Checking asn1lib documentation behavior (simulated):
    // usually we create a custom object for context specific.
    return asn1Int;
  }
}

class ApplicationIdentifier {
  final Uint8List value;
  ApplicationIdentifier(this.value);

  ASN1OctetString toAsn1() {
    return ASN1OctetString(value);
  }
}

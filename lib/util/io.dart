import 'dart:convert';
import 'dart:typed_data';

class IO {
  static String readStringFromBytes(Uint8List bytes, {Encoding encoding = utf8}) {
    return encoding.decode(bytes);
  }
}

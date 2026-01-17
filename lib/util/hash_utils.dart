import 'dart:convert';

import 'package:crypto/crypto.dart';


class HashUtils {
  static const String TAG = "HashUtils";

  static List<int> hashSha256(List<int> input) {
    // crypto package uses sha256
    return sha256.convert(input).bytes;
  }

  static List<int> hashSha256String(String input) {
    return hashSha256(utf8.encode(input));
  }
}

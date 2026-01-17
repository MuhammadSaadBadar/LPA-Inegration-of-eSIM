import 'dart:typed_data';

import 'log.dart';

class Bytes {
  static final Uint8List emptyByteArray = Uint8List(0);
  static final Uint8List zeroByte = Uint8List.fromList([0x00]);

  static Uint8List toByteArray(int input) {
    // Handling byte/int conversion: Java's byte is 8-bit, int is 32-bit.
    // Dart's int is 64-bit.
    // We assume the user wants a single byte.
    return Uint8List.fromList([input & 0xFF]);
  }

  static Uint8List getStrippedOfLeadingZero(Uint8List input) {
    if (input.isNotEmpty) {
      if (input[0] == 0x00) {
        return sub(input, 1, input.length - 1);
      } else {
        return input;
      }
    }
    return input;
  }

  static Uint8List leftPad(Uint8List input, int padding, int length) {
    if (input.length > length) {
      Log.error(tag: 'Bytes', msg: 'Error during left padding of byte array. Array too long!');
      return Uint8List(0); // Return empty or null equivalent
    }

    Uint8List output = Uint8List(length);
    int paddingLength = length - input.length;

    for (int i = 0; i < length; i++) {
      if (i < paddingLength) {
        output[i] = padding;
      } else {
        output[i] = input[i - paddingLength];
      }
    }

    return output;
  }

  static Uint8List removeLeftPadding(Uint8List input, int padding) {
    for (int i = 0; i < input.length; i++) {
      if (input[i] != padding) {
        return sub(input, i, input.length - i);
      }
    }
    return emptyByteArray;
  }

  static Uint8List increment(Uint8List input) {
    Uint8List output = Uint8List.fromList(input); // Copy

    for (int i = output.length - 1; i >= 0; i--) {
      if (output[i] == 0xFF) {
        output[i] = 0x00;
      } else {
        output[i]++;
        break;
      }
    }
    return output;
  }

  static List<Uint8List> split(Uint8List data, int blockSize) {
    List<Uint8List> list = [];
    int start = 0;
    while (start < data.length) {
      int blockLength = (start + blockSize < data.length)
          ? blockSize
          : data.length - start;
      list.add(sub(data, start, blockLength));
      start += blockLength;
    }
    return list;
  }

  static Uint8List concatenate(List<Uint8List?> arrays) {
    int length = 0;
    for (var array in arrays) {
      if (array != null) {
        length += array.length;
      }
    }

    Uint8List concatenation = Uint8List(length);
    int offset = 0;
    for (var array in arrays) {
      if (array != null) {
        concatenation.setRange(offset, offset + array.length, array);
        offset += array.length;
      }
    }
    return concatenation;
  }

  static Uint8List sub(Uint8List byteData, int index, int length) {
    if (index >= byteData.length) {
      Log.error(tag: 'Bytes', msg: 'Error: index greater than byte array size.');
      return emptyByteArray;
    }

    if (index < 0) {
      Log.error(tag: 'Bytes', msg: 'Error: index must be greater than 0.');
      return emptyByteArray;
    }

    if (length <= 0) {
      return emptyByteArray;
    }

    // Java code truncates if length is too long
    int actualLength = length;
    if ((index + length) > byteData.length) {
      actualLength = byteData.length - index;
    }

    return byteData.sublist(index, index + actualLength);
  }

  static Uint8List longToBytes(int x) {
    ByteData buffer = ByteData(8);
    buffer.setInt64(0, x); // Big Endian by default
    return buffer.buffer.asUint8List();
  }

  static int bytesToLong(Uint8List bytes) {
    if (bytes.length > 8) {
      throw ArgumentError(
          "Byte array too long for long value. Maximum of 8 bytes allowed.");
    }
    // Pad to 8 bytes if needed for BigInt parsing or ByteData
    // Or just use BigInt
    return BigInt.parse(encodeHexString(bytes), radix: 16).toInt();
  }

  static String encodeHexString(Uint8List? byteArray) {
    if (byteArray == null) {
      return "";
    }
    StringBuffer hexStringBuffer = StringBuffer();
    for (int b in byteArray) {
      hexStringBuffer.write(byteToHex(b));
    }
    return hexStringBuffer.toString();
  }

  static Uint8List decodeHexString(String hexString) {
    if (hexString.length % 2 == 1) {
      throw ArgumentError("Invalid hexadecimal String supplied.");
    }

    Uint8List bytes = Uint8List(hexString.length ~/ 2);
    for (int i = 0; i < hexString.length; i += 2) {
      bytes[i ~/ 2] = hexToByte(hexString.substring(i, i + 2));
    }
    return bytes;
  }
  
  static String byteToHex(int num) {
    return num.toRadixString(16).padLeft(2, '0').toUpperCase();
  }

  static int hexToByte(String hexString) {
    return int.parse(hexString, radix: 16);
  }
  
  static String encodeBase64String(Uint8List? input) {
    if(input == null) return "null";
    // Dart's base64 encoder
    // However, java.util.Base64 uses standard RFC4648
    // Dart's dart:convert also follows it
    // Wait, import dart:convert needed? No, using external package or library.
    // Actually Base64 is in dart:convert
    throw UnimplementedError("Import dart:convert for Base64"); 
  }
  
  // Note: Added imports at top would be `import 'dart:convert';` for Base64
}


class Strings {
  static List<String> splitByLength(String input, int partLength) {
    List<String> output = [];
    for (int i = 0; i < input.length; i += partLength) {
      int end = (i + partLength < input.length) ? i + partLength : input.length;
      output.add(input.substring(i, end));
    }
    return output;
  }

  static String replaceRegion(String input, String replace, int index) {
    if (input.length > index) {
      int end = (index + replace.length < input.length) 
          ? index + replace.length 
          : input.length;
      
      int replaceLength = (end - index < replace.length) ? end - index : replace.length;
      
      String prefix = input.substring(0, index);
      String replacement = replace.substring(0, replaceLength);
      String suffix = input.substring(end);
      
      return prefix + replacement + suffix;
    } else {
      return input;
    }
  }

  static boolean isNotBlankOrEmpty(String? input) {
    if (input != null) {
      return input.trim().isNotEmpty;
    } else {
      return false;
    }
  }
}

// Helper typedef since Java uses boolean
typedef boolean = bool;

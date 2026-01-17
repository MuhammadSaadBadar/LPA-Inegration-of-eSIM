import 'package:logger/logger.dart' as l;

class Log {
  static final l.Logger _logger = l.Logger();

  static void verbose(String tag, String msg) {
    _logger.v("[$tag] $msg");
  }

  static void debug(String tag, String msg) {
    _logger.d("[$tag] $msg");
  }

  static void info(String tag, String msg) {
    _logger.i("[$tag] $msg");
  }

  static void warn(String tag, String msg, [Object? error]) {
    _logger.w("[$tag] $msg", error: error);
  }

  static void error({String? tag, required String msg, Object? error}) {
    String tagStr = tag != null ? "[$tag] " : "";
    _logger.e("$tagStr$msg", error: error);
  }
}

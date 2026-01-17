/// Base exception class for all LPA-related errors
class LpaException implements Exception {
  final LpaErrorType type;
  final String message;
  final String? technicalDetails;
  final List<String>? troubleshootingSteps;

  const LpaException({
    required this.type,
    required this.message,
    this.technicalDetails,
    this.troubleshootingSteps,
  });

  @override
  String toString() => 'LpaException: $message';
}

/// Categories of errors that can occur in the LPA
enum LpaErrorType {
  // Device-side errors
  deviceIncompatible,
  hardwareUnavailable,
  permissionDenied,
  osVersionTooOld,

  // Connection errors
  connectionTimeout,
  connectionLost,
  initializationFailed,

  // App-side errors
  networkError,
  authenticationFailed,
  parsingError,
  profileManagementError,

  // General errors
  unknown,
}

/// Extension to get user-friendly titles for error types
extension LpaErrorTypeExtension on LpaErrorType {
  String get title {
    switch (this) {
      case LpaErrorType.deviceIncompatible:
        return '⚠️ Device Not Supported';
      case LpaErrorType.hardwareUnavailable:
        return '⚠️ eSIM Hardware Not Found';
      case LpaErrorType.permissionDenied:
        return '🔒 Permission Required';
      case LpaErrorType.osVersionTooOld:
        return '📱 OS Update Required';
      case LpaErrorType.connectionTimeout:
        return '⏱️ Connection Timeout';
      case LpaErrorType.connectionLost:
        return '📡 Connection Lost';
      case LpaErrorType.initializationFailed:
        return '🔌 Failed to Initialize';
      case LpaErrorType.networkError:
        return '🌐 Network Error';
      case LpaErrorType.authenticationFailed:
        return '🔐 Authentication Failed';
      case LpaErrorType.parsingError:
        return '⚠️ Data Processing Error';
      case LpaErrorType.profileManagementError:
        return '📋 Profile Operation Failed';
      case LpaErrorType.unknown:
        return '❌ Error';
    }
  }

  bool get isDeviceIssue {
    return this == LpaErrorType.deviceIncompatible ||
        this == LpaErrorType.hardwareUnavailable ||
        this == LpaErrorType.osVersionTooOld;
  }

  bool get isRetryable {
    return this == LpaErrorType.connectionTimeout ||
        this == LpaErrorType.networkError ||
        this == LpaErrorType.connectionLost;
  }
}

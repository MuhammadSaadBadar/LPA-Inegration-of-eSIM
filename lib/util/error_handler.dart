import 'package:flutter/services.dart';
import 'lpa_exception.dart';
import 'log.dart';

/// Centralized error handler for the LPA application
class ErrorHandler {
  static const String TAG = "ErrorHandler";

  /// Categorizes a raw exception into a structured LpaException
  static LpaException categorize(dynamic error, {String? context}) {
    Log.error(msg: "Categorizing error in context: $context", error: error);

    // Handle already categorized exceptions
    if (error is LpaException) {
      return error;
    }

    // Handle PlatformException from MethodChannel
    if (error is PlatformException) {
      return _categorizePlatformException(error);
    }

    // Handle generic exceptions
    final errorString = error.toString().toLowerCase();

    // Device compatibility issues
    if (errorString.contains('no se readers') ||
        errorString.contains('no secure element') ||
        errorString.contains('readers available after') ||
        errorString.contains('readers found')) {
      return _createDeviceIncompatibleError(error.toString());
    }

    // Connection issues
    if (errorString.contains('timeout') || errorString.contains('timed out')) {
      return LpaException(
        type: LpaErrorType.connectionTimeout,
        message: 'Connection to eSIM hardware timed out.',
        technicalDetails: error.toString(),
        troubleshootingSteps: [
          'Close other apps that might be using the SIM card',
          'Restart your device',
          'Try again in a few moments',
        ],
      );
    }

    if (errorString.contains('connection') && errorString.contains('lost')) {
      return LpaException(
        type: LpaErrorType.connectionLost,
        message: 'Lost connection to eSIM hardware during operation.',
        technicalDetails: error.toString(),
        troubleshootingSteps: [
          'Ensure your device is not in power saving mode',
          'Try again',
        ],
      );
    }

    // Network issues
    if (errorString.contains('network') ||
        errorString.contains('unreachable') ||
        errorString.contains('host') ||
        errorString.contains('timeout') && errorString.contains('http')) {
      return LpaException(
        type: LpaErrorType.networkError,
        message: 'Unable to reach the activation server.',
        technicalDetails: error.toString(),
        troubleshootingSteps: [
          'Check your internet connection',
          'Try using Wi-Fi instead of mobile data',
          'Verify the activation code is correct',
        ],
      );
    }

    // Authentication failures
    if (errorString.contains('authentication') ||
        errorString.contains('unauthorized') ||
        errorString.contains('invalid activation code')) {
      return LpaException(
        type: LpaErrorType.authenticationFailed,
        message: 'The activation code is invalid or expired.',
        technicalDetails: error.toString(),
        troubleshootingSteps: [
          'Double-check the activation code',
          'Ensure the code hasn\'t expired',
          'Contact your carrier for a new activation code',
        ],
      );
    }

    // Parsing errors
    if (errorString.contains('parse') ||
        errorString.contains('asn1') ||
        errorString.contains('decode')) {
      return LpaException(
        type: LpaErrorType.parsingError,
        message: 'Failed to process data from the server or eSIM.',
        technicalDetails: error.toString(),
        troubleshootingSteps: [
          'Try again',
          'If the problem persists, contact support',
        ],
      );
    }

    // Default to unknown
    return LpaException(
      type: LpaErrorType.unknown,
      message: 'An unexpected error occurred.',
      technicalDetails: error.toString(),
      troubleshootingSteps: [
        'Try again',
        'Restart the app',
        'If the problem persists, contact support',
      ],
    );
  }

  static LpaException _categorizePlatformException(PlatformException error) {
    final code = error.code.toLowerCase();
    final message = (error.message ?? '').toLowerCase();

    if (code.contains('connect') || message.contains('no se readers')) {
      return _createDeviceIncompatibleError(error.message ?? error.code);
    }

    if (code.contains('timeout')) {
      return LpaException(
        type: LpaErrorType.connectionTimeout,
        message: 'Connection timeout',
        technicalDetails: '${error.code}: ${error.message}',
        troubleshootingSteps: ['Restart your device', 'Try again'],
      );
    }

    if (code.contains('permission')) {
      return LpaException(
        type: LpaErrorType.permissionDenied,
        message: 'App requires additional permissions.',
        technicalDetails: '${error.code}: ${error.message}',
        troubleshootingSteps: [
          'Grant the required permissions in Settings',
          'Restart the app',
        ],
      );
    }

    return LpaException(
      type: LpaErrorType.initializationFailed,
      message: error.message ?? 'Failed to initialize eSIM connection.',
      technicalDetails: '${error.code}: ${error.message}',
    );
  }

  static LpaException _createDeviceIncompatibleError(String details) {
    // Try to detect specific device issues
    final detailsLower = details.toLowerCase();

    String message;
    List<String> steps;

    if (detailsLower.contains('xiaomi') || detailsLower.contains('miui')) {
      message =
          'Your Xiaomi device doesn\'t allow eSIM management apps due to manufacturer restrictions (MIUI/HyperOS limitation).';
      steps = [
        'Use a Samsung, Google Pixel, or OnePlus device',
        'Contact your carrier for alternative activation methods',
      ];
    } else if (detailsLower.contains('infinix')) {
      message =
          'Your Infinix device doesn\'t have built-in eSIM hardware support.';
      steps = [
        'Use a device with native eSIM support',
        'Consider using an eSIM.me adapter card',
      ];
    } else {
      message =
          'No eSIM hardware detected. Your device may not support eSIM management.';
      steps = [
        'Check Settings → SIM cards → eSIM to verify eSIM is available',
        'Restart your device',
        'Try using a Samsung, Google Pixel, or OnePlus device',
      ];
    }

    return LpaException(
      type: LpaErrorType.deviceIncompatible,
      message: message,
      technicalDetails: details,
      troubleshootingSteps: steps,
    );
  }

  /// Creates a device-specific compatibility error with device info
  static LpaException createDeviceIncompatibleError({
    required String deviceManufacturer,
    required String deviceModel,
    String? additionalInfo,
  }) {
    final manufacturer = deviceManufacturer.toLowerCase();

    String message;
    List<String> steps;

    if (manufacturer.contains('xiaomi') ||
        manufacturer.contains('redmi') ||
        manufacturer.contains('poco')) {
      message =
          'Your $deviceManufacturer $deviceModel doesn\'t allow eSIM management apps due to MIUI/HyperOS restrictions.';
      steps = [
        'This is a known limitation on Xiaomi devices',
        'Use a Samsung, Google Pixel, or OnePlus device instead',
        'Contact your carrier for alternative activation methods',
      ];
    } else if (manufacturer.contains('infinix') ||
        manufacturer.contains('tecno')) {
      message =
          'Your $deviceManufacturer $deviceModel doesn\'t have built-in eSIM hardware.';
      steps = [
        'Use a device with native eSIM support',
        'Compatible brands: Samsung, Google, OnePlus, Motorola',
      ];
    } else {
      message =
          'No eSIM readers found on your $deviceManufacturer $deviceModel.';
      steps = [
        'Verify your device supports eSIM in Settings → SIM cards',
        'Restart your device and try again',
        'If your device has eSIM, check manufacturer settings',
      ];
    }

    return LpaException(
      type: LpaErrorType.deviceIncompatible,
      message: message,
      technicalDetails:
          'Device: $deviceManufacturer $deviceModel${additionalInfo != null ? '\n$additionalInfo' : ''}',
      troubleshootingSteps: steps,
    );
  }
}

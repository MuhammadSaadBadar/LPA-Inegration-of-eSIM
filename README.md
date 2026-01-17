# eSIM LPA Flutter

A Flutter-based Local Profile Assistant (LPA) application for managing eSIM profiles on Android devices. This project is a conversion of the original Java Android LPA implementation to Flutter/Dart with a hybrid architecture.

## 🏗️ Architecture

```
┌─────────────────────────────────────────┐
│         Flutter UI Layer                │
│  (Material Design 3, Provider)          │
└──────────────┬──────────────────────────┘
               │
┌──────────────▼──────────────────────────┐
│      Dart Business Logic Layer          │
│  • Profile Management                   │
│  • ES9+ Interface (HTTP/TLS)            │
│  • ASN.1 Encoding/Decoding              │
│  • Activation Code Parser               │
└──────────────┬──────────────────────────┘
               │
        ┌──────┴──────┐
        │             │
┌───────▼────┐  ┌────▼──────────────────┐
│ ES9+ HTTP  │  │  MethodChannel Bridge │
│ (SM-DP+)   │  │  (Hardware Interface) │
└────────────┘  └────┬──────────────────┘
                     │
              ┌──────▼──────────────────┐
              │  Native Kotlin Layer    │
              │  (Android OMAPI)        │
              └──────┬──────────────────┘
                     │
              ┌──────▼──────────────────┐
              │  eUICC Hardware         │
              │  (Secure Element)       │
              └─────────────────────────┘
```

## ✨ Features

- 📱 **Profile Management**: View, enable, disable, and delete eSIM profiles
- 📷 **QR Code Scanner**: Scan activation codes from QR codes
- ⌨️ **Manual Entry**: Enter activation codes manually
- 🔄 **Profile Download**: Download profiles from SM-DP+ servers
- 🌓 **Dark Mode**: Full Material Design 3 with dark theme support
- 🔌 **Hardware Support**: Works with both embedded and external USB eUICC readers

## 🚀 Getting Started

### Prerequisites

- **Flutter SDK**: 3.0 or higher
- **Android Studio**: Latest version
- **Android Device**: Android 9.0 (API 28) or higher with eUICC support
- **Dart SDK**: Included with Flutter

### Installation

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd esim_lpa_flutter
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Run the app**
   ```bash
   flutter run
   ```

### Building for Release

```bash
flutter build apk --release
# or
flutter build appbundle --release
```

## 📦 Dependencies

### Core Dependencies
- `provider: ^6.0.0` - State management
- `http: latest` - HTTP client for ES9+ communication
- `crypto: ^3.0.7` - SHA-256 hashing
- `logger: ^2.0.0` - Logging framework
- `asn1lib: latest` - ASN.1 encoding/decoding

### UI Dependencies
- `qr_code_scanner: latest` - QR code scanning functionality

## 🔧 Configuration

### Permissions

The app requires the following permissions (already configured in `AndroidManifest.xml`):

- `INTERNET` - For SM-DP+ server communication
- `ACCESS_NETWORK_STATE` - Network status monitoring
- `CAMERA` - QR code scanning
- `android.hardware.usb.host` - External USB eUICC readers (optional)

### Trusted Root Certificates

The app uses GSMA-approved root certificates for TLS connections. These are configured in the ES9+ interface.

## 📱 Usage

### Viewing Profiles

1. Launch the app
2. The main screen displays all installed eSIM profiles
3. Pull down to refresh the profile list
4. Tap on a profile to view details

### Downloading a Profile

1. Tap the **"Download Profile"** button
2. Choose one of two methods:
   - **QR Scanner**: Scan the QR code provided by your carrier
   - **Manual Entry**: Tap the keyboard icon and enter the activation code manually
3. Review the profile details
4. Tap **"Download"** to confirm

**Activation Code Format:**
```
LPA:1$<SM-DP+ Address>$<Matching ID>[$<OID>][$<CC Required Flag>]
```

Example:
```
LPA:1$smdp.example.com$MATCHING-ID-12345
```

### Managing Profiles

**Enable/Disable:**
1. Tap the three-dot menu on a profile
2. Select "Enable" or "Disable"

**Delete:**
1. Tap the three-dot menu on a profile
2. Select "Delete"
3. Confirm the deletion

## 🏛️ Project Structure

```
lib/
├── core/
│   ├── dtos/
│   │   └── activation_code.dart      # Activation code parser
│   ├── es9plus/
│   │   └── es9plus_interface.dart    # SM-DP+ HTTP client
│   └── hardware/
│       └── hardware_interface.dart   # MethodChannel bridge
├── messages/
│   ├── profile_header.dart           # ASN.1 profile header
│   ├── services_list.dart            # ASN.1 services list
│   └── primitive_types.dart          # ASN.1 helpers
├── providers/
│   └── lpa_state.dart                # App state management
├── ui/
│   └── screens/
│       ├── profile_list_screen.dart  # Main profile list
│       └── download_profile_screen.dart # Download screen
├── util/
│   ├── bytes.dart                    # Byte utilities
│   ├── log.dart                      # Logging wrapper
│   ├── strings.dart                  # String utilities
│   ├── hash_utils.dart               # Cryptographic utilities
│   └── io.dart                       # I/O utilities
└── main.dart                         # App entry point

android/
└── app/src/main/kotlin/.../MainActivity.kt  # Native OMAPI implementation
```

## 🔬 Technical Details

### Hybrid Architecture

This app uses a **hybrid architecture** to maximize Dart usage while maintaining necessary native functionality:

- **~95% Dart**: All business logic, UI, networking, and data processing
- **~5% Kotlin**: Only hardware access via Android OMAPI

### Native Bridge (MethodChannel)

The Dart-Kotlin bridge uses Flutter's MethodChannel:

**Dart Side:**
```dart
Future<Uint8List> transmitApdu(Uint8List command) async {
  final result = await _channel.invokeMethod('transmit', command);
  return result as Uint8List;
}
```

**Kotlin Side:**
```kotlin
private fun transmitApdu(command: ByteArray): ByteArray {
  val activeChannel = channel ?: throw Exception("Not connected")
  return activeChannel.transmit(command)
}
```

### OMAPI Integration

The app uses Android's **Open Mobile API (OMAPI)** to communicate with the eUICC:

1. Connects to Secure Element via `SEService`
2. Opens logical channel to eUICC applet (AID: `A0000005591010FFFFFFFF8900000100`)
3. Transmits APDU commands
4. Returns responses to Dart layer

## 🧪 Testing

### Requirements
- Physical Android device with eUICC (eSIM) support
- Android 9.0 (API 28) or higher
- Active internet connection for profile downloads

### Test Checklist
- [ ] Connect to eUICC successfully
- [ ] View installed profiles
- [ ] Scan QR code activation code
- [ ] Enter activation code manually
- [ ] Download profile from SM-DP+
- [ ] Enable/disable profiles
- [ ] Delete profiles
- [ ] Test on different Android versions (9.0+)

## 🐛 Troubleshooting

### "No SE readers available"
- Ensure your device has eUICC support
- Check that the device is running Android 9.0 or higher
- Try restarting the app

### "Failed to connect to eUICC"
- Verify eUICC is not locked by another application
- Check device permissions
- Ensure the device supports OMAPI

### QR Scanner not working
- Grant camera permission in device settings
- Ensure adequate lighting
- Try manual entry as alternative

## 📄 License

This project is licensed under the same terms as the original Infineon LPA implementation.

## 🙏 Acknowledgments

- Original Java implementation by Infineon Technologies
- GSMA SGP.22 specification
- Flutter and Dart teams
- Android OMAPI documentation

## 📞 Support

For issues and questions:
1. Check the troubleshooting section
2. Review the original Java project documentation
3. Consult GSMA SGP.22 specification

## 🔄 Migration from Java

This project is a complete conversion of the original Java Android LPA. Key changes:

- **UI**: Android XML → Flutter widgets
- **Logic**: Java → Dart
- **State**: LiveData → Provider
- **Async**: Java Executors → Dart async/await
- **Hardware**: Direct OMAPI → MethodChannel bridge

For detailed migration documentation, see `walkthrough.md`.

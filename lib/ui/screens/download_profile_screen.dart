import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../core/dtos/activation_code.dart';
import '../../core/download_manager.dart';
import '../../core/es9plus/es9plus_interface.dart';
import '../../core/hardware/hardware_interface.dart';
import '../../providers/lpa_state.dart';
import '../../util/log.dart';
import '../../util/error_handler.dart';
import '../../util/lpa_exception.dart';
import '../widgets/error_dialog.dart';

class DownloadProfileScreen extends StatefulWidget {
  const DownloadProfileScreen({super.key});

  @override
  State<DownloadProfileScreen> createState() => _DownloadProfileScreenState();
}

class _DownloadProfileScreenState extends State<DownloadProfileScreen> {
  final MobileScannerController controller = MobileScannerController();
  final TextEditingController _manualInputController = TextEditingController();
  final DownloadManager _downloadManager = DownloadManager(
    HardwareInterface(),
    Es9PlusInterface(),
  );
  bool _isManualEntry = false;
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Download Profile'),
        actions: [
          IconButton(
            icon: Icon(_isManualEntry ? Icons.qr_code_scanner : Icons.keyboard),
            onPressed: () {
              setState(() {
                _isManualEntry = !_isManualEntry;
              });
            },
          ),
        ],
      ),
      body: _isManualEntry ? _buildManualEntry() : _buildQrScanner(),
    );
  }

  Widget _buildQrScanner() {
    return Column(
      children: [
        Expanded(
          flex: 5,
          child: MobileScanner(
            controller: controller,
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (!_isProcessing && barcode.rawValue != null) {
                  _processActivationCode(barcode.rawValue!);
                  break; // Process only the first valid barcode
                }
              }
            },
          ),
        ),
        Expanded(
          flex: 1,
          child: Center(
            child: _isProcessing
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(_statusMessage, textAlign: TextAlign.center),
                    ],
                  )
                : const Text(
                    'Scan QR code to download profile',
                    style: TextStyle(fontSize: 16),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildManualEntry() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Enter Activation Code',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _manualInputController,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'LPA:1\$smdp.example.com\$MATCHING_ID',
              labelText: 'Activation Code',
            ),
            maxLines: 3,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _isProcessing
                ? null
                : () => _processActivationCode(_manualInputController.text),
            child: _isProcessing
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Download'),
          ),
          const SizedBox(height: 16),
          const Text(
            'Format: LPA:1\$<SM-DP+ Address>\$<Matching ID>',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Future<void> _processActivationCode(String code) async {
    setState(() {
      _isProcessing = true;
    });

    try {
      final activationCode = ActivationCode(code);

      if (!activationCode.isValid) {
        _showError('Invalid activation code format');
        return;
      }

      // Show confirmation dialog
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirm Download'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildInfoRow(
                'SM-DP+ Server',
                activationCode.smdpServer ?? 'Unknown',
              ),
              _buildInfoRow(
                'Matching ID',
                activationCode.matchingId ?? 'Unknown',
              ),
              if (activationCode.confirmationCodeRequiredFlag != null)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Confirmation code required',
                    style: TextStyle(
                      color: Colors.orange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Download'),
            ),
          ],
        ),
      );

      if (confirmed == true) {
        await _downloadProfile(activationCode);
      }
    } catch (e) {
      final lpaError = ErrorHandler.categorize(
        e,
        context: 'Download Profile - QR Scan',
      );
      await ErrorDialog.show(context, lpaError);
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _statusMessage = "";

  Future<void> _downloadProfile(ActivationCode activationCode) async {
    setState(() {
      _isProcessing = true;
      _statusMessage = "Starting...";
    });

    try {
      if (activationCode.smdpServer == null) {
        throw Exception("SM-DP+ server address is missing in activation code.");
      }

      await _downloadManager.downloadProfile(
        activationCode.smdpServer!,
        activationCode.matchingId ?? "",
        onStatusUpdate: (status) {
          if (mounted) {
            setState(() {
              _statusMessage = status;
            });
          }
        },
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile downloaded successfully'),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pop(context);
      }
    } catch (e) {
      Log.error(msg: 'Download error', error: e);
      if (mounted) {
        final lpaError = ErrorHandler.categorize(
          e,
          context: 'Download Profile - Execution',
        );
        await ErrorDialog.show(
          context,
          lpaError,
          onRetry: lpaError.type.isRetryable
              ? () => _downloadProfile(activationCode)
              : null,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _statusMessage = "";
        });
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    _manualInputController.dispose();
    super.dispose();
  }
}

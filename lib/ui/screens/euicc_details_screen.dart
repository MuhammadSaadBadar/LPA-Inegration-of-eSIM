import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/hardware/hardware_interface.dart';
import '../../core/dtos/euicc_info.dart';

class EuiccDetailsScreen extends StatefulWidget {
  const EuiccDetailsScreen({super.key});

  @override
  State<EuiccDetailsScreen> createState() => _EuiccDetailsScreenState();
}

class _EuiccDetailsScreenState extends State<EuiccDetailsScreen> {
  final HardwareInterface _hardware = HardwareInterface();
  bool _isLoading = true;
  EuiccInfo? _euiccInfo;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await _hardware.connect();
      final info = await _hardware.getEuiccDetails();
      setState(() {
        _euiccInfo = info;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
      // We don't disconnect immediately to keep connection alive if needed,
      // or we can disconnect in dispose.
    }
  }

  @override
  void dispose() {
    _hardware.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('eUICC Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading ? null : _loadDetails,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 48,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 16),
                    Text('Error: $_error', textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _loadDetails,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : _euiccInfo == null
          ? const Center(child: Text("No details available"))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildInfoCard(
                  title: 'EID',
                  value: _euiccInfo!.eid,
                  icon: Icons.sim_card,
                  allowCopy: true,
                ),
                const SizedBox(height: 16),
                _buildInfoCard(
                  title: 'OS Version (SVN)',
                  value: _euiccInfo!.svn ?? 'Unknown',
                  icon: Icons.system_update_alt,
                ),
                const SizedBox(height: 24),
                const Text(
                  "This screen displays the information read directly from the eUICC chip.",
                  style: TextStyle(color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
    );
  }

  Widget _buildInfoCard({
    required String title,
    required String value,
    required IconData icon,
    bool allowCopy = false,
  }) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).primaryColor),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(value, style: const TextStyle(fontSize: 18)),
                ),
                if (allowCopy)
                  IconButton(
                    icon: const Icon(Icons.copy),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: value));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('$title copied to clipboard')),
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

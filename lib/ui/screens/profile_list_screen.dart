import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/lpa_state.dart';
import '../../core/hardware/hardware_interface.dart';
import '../../util/error_handler.dart';
import '../../util/lpa_exception.dart';
import '../widgets/error_dialog.dart';
import 'euicc_details_screen.dart';

class ProfileListScreen extends StatefulWidget {
  const ProfileListScreen({super.key});

  @override
  State<ProfileListScreen> createState() => _ProfileListScreenState();
}

class _ProfileListScreenState extends State<ProfileListScreen> {
  final HardwareInterface _hardware = HardwareInterface();

  @override
  void initState() {
    super.initState();
    // Schedule the load after the current frame to avoid build conflicts
    Future.delayed(Duration.zero, () {
      if (mounted) {
        _connectAndLoadProfiles();
      }
    });
  }

  Future<void> _connectAndLoadProfiles() async {
    final state = context.read<LpaState>();
    state.setLoading(true);

    try {
      await _hardware.connect();
      state.setConnected(true);

      final profiles = await _hardware.getProfilesInfo();
      state.updateProfiles(profiles);

      state.setError(null);
    } catch (e) {
      final lpaError = ErrorHandler.categorize(
        e,
        context: 'Profile List - Refresh',
      );
      state.setError(lpaError.message);
      state.setConnected(false);

      if (mounted) {
        await ErrorDialog.show(
          context,
          lpaError,
          onRetry: lpaError.type.isRetryable
              ? () => _connectAndLoadProfiles()
              : null,
        );
      }
    } finally {
      state.setLoading(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('eSIM Profiles'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'eUICC Info',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EuiccDetailsScreen(),
                ),
              );
            },
          ),
          Consumer<LpaState>(
            builder: (context, state, _) => Icon(
              state.isConnected ? Icons.check_circle : Icons.error,
              color: state.isConnected ? Colors.green : Colors.red,
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Consumer<LpaState>(
        builder: (context, state, _) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                  const SizedBox(height: 16),
                  Text(state.error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _connectAndLoadProfiles,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          if (state.profiles.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.sim_card_outlined,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No profiles installed',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _connectAndLoadProfiles,
            child: ListView.builder(
              itemCount: state.profiles.length,
              itemBuilder: (context, index) {
                final profile = state.profiles[index];
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: profile.isEnabled
                          ? Colors.green
                          : Colors.grey,
                      child: Icon(
                        profile.isEnabled ? Icons.check : Icons.close,
                        color: Colors.white,
                      ),
                    ),
                    title: Text(profile.displayName),
                    subtitle: Text('ICCID: ${profile.iccid}'),
                    trailing: PopupMenuButton(
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(profile.isEnabled ? 'Disable' : 'Enable'),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                      onSelected: (value) {
                        if (value == 'toggle') {
                          _toggleProfile(profile);
                        } else if (value == 'delete') {
                          _showDeleteConfirmation(profile);
                        }
                      },
                    ),
                    onTap: () => _showProfileDetails(profile),
                  ),
                );
              },
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(
          context,
          '/download',
        ).then((_) => _connectAndLoadProfiles()),
        icon: const Icon(Icons.add),
        label: const Text('Download Profile'),
      ),
    );
  }

  void _showProfileDetails(ProfileMetadata profile) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(profile.displayName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('ICCID', profile.iccid),
            _buildDetailRow(
              'Provider',
              profile.serviceProviderName ?? 'Unknown',
            ),
            _buildDetailRow(
              'Status',
              profile.isEnabled ? 'Enabled' : 'Disabled',
            ),
            _buildDetailRow('Class', profile.profileClass),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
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

  Future<void> _toggleProfile(ProfileMetadata profile) async {
    final state = context.read<LpaState>();
    state.setLoading(true);
    try {
      if (profile.isEnabled) {
        await _hardware.disableProfile(profile.iccid);
      } else {
        await _hardware.enableProfile(profile.iccid);
      }
      // Reload the list to get fresh state from eUICC
      await _connectAndLoadProfiles();
    } catch (e) {
      _showError(
        'Failed to ${profile.isEnabled ? 'disable' : 'enable'} profile: $e',
      );
    } finally {
      state.setLoading(false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showDeleteConfirmation(ProfileMetadata profile) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Profile'),
        content: Text(
          'Are you sure you want to delete "${profile.displayName}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final state = context.read<LpaState>();
              state.setLoading(true);
              try {
                await _hardware.deleteProfile(profile.iccid);
                await _connectAndLoadProfiles();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Profile deleted')),
                );
              } catch (e) {
                _showError('Failed to delete profile: $e');
              } finally {
                state.setLoading(false);
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _hardware.disconnect();
    super.dispose();
  }
}

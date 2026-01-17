import 'package:flutter/material.dart';

class ProfileMetadata {
  final String iccid;
  final String? nickname;
  final String? serviceProviderName;
  final String profileClass;
  final bool isEnabled;

  ProfileMetadata({
    required this.iccid,
    this.nickname,
    this.serviceProviderName,
    required this.profileClass,
    required this.isEnabled,
  });

  String get displayName =>
      nickname ?? serviceProviderName ?? iccid.substring(0, 10);
}

class LpaState extends ChangeNotifier {
  List<ProfileMetadata> _profiles = [];
  bool _isLoading = false;
  String? _error;
  bool _isConnected = false;

  List<ProfileMetadata> get profiles => _profiles;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isConnected => _isConnected;

  void setLoading(bool loading) {
    if (_isLoading != loading) {
      _isLoading = loading;
      // Use microtask to ensure we are out of the build phase
      Future.microtask(() => notifyListeners());
    }
  }

  void setError(String? error) {
    if (_error != error) {
      _error = error;
      Future.microtask(() => notifyListeners());
    }
  }

  void setConnected(bool connected) {
    if (_isConnected != connected) {
      _isConnected = connected;
      Future.microtask(() => notifyListeners());
    }
  }

  void updateProfiles(List<ProfileMetadata> profiles) {
    _profiles = profiles;
    notifyListeners();
  }

  void addProfile(ProfileMetadata profile) {
    _profiles.add(profile);
    notifyListeners();
  }

  void removeProfile(String iccid) {
    _profiles.removeWhere((p) => p.iccid == iccid);
    notifyListeners();
  }

  void toggleProfile(String iccid) {
    final index = _profiles.indexWhere((p) => p.iccid == iccid);
    if (index != -1) {
      final profile = _profiles[index];
      _profiles[index] = ProfileMetadata(
        iccid: profile.iccid,
        nickname: profile.nickname,
        serviceProviderName: profile.serviceProviderName,
        profileClass: profile.profileClass,
        isEnabled: !profile.isEnabled,
      );
      notifyListeners();
    }
  }
}

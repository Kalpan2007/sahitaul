// lib/providers/phone_profile_provider.dart
// Provider for phone profile state management

import 'package:flutter/foundation.dart';
import '../data/phone_profile_repository.dart';
import '../data/bill_repository.dart';
import '../data/scale_check_repository.dart';

class PhoneProfileProvider extends ChangeNotifier {
  final PhoneProfileRepository _repository = PhoneProfileRepository();
  final BillRepository _billRepository = BillRepository();
  final ScaleCheckRepository _scaleCheckRepository = ScaleCheckRepository();

  PhoneProfile? _profile;
  bool _isLoading = false;
  String? _error;

  PhoneProfile? get profile => _profile;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasProfile => _profile != null;
  double get phoneWeight => _profile?.weightGrams ?? 0;
  String? get deviceLabel => _profile?.deviceLabel;
  String get languageCode => _profile?.languageCode ?? 'en-IN';

  /// Load profile from database
  Future<void> loadProfile() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _profile = await _repository.getProfile();
    } catch (e) {
      _error = 'Failed to load profile: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Save or update profile
  Future<bool> saveProfile({
    required double weightGrams,
    String? deviceLabel,
    required String languageCode,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.saveProfile(
        weightGrams: weightGrams,
        deviceLabel: deviceLabel,
        languageCode: languageCode,
      );
      await loadProfile();
      return true;
    } catch (e) {
      _error = 'Failed to save profile: $e';
      notifyListeners();
      return false;
    } finally {
      _isLoading = false;
    }
  }

  /// Update phone weight only (for recalibration)
  Future<bool> updatePhoneWeight(double weightGrams) async {
    if (_profile == null) return false;

    return saveProfile(
      weightGrams: weightGrams,
      deviceLabel: _profile!.deviceLabel,
      languageCode: _profile!.languageCode,
    );
  }

  /// Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }
}
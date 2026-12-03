import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/constants.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  UserModel? _user;
  UserRole _selectedRole = UserRole.customer;
  bool _isInitialized = false;
  bool _isLoading = false;
  bool _isOtpSending = false;
  bool _hasSeenOnboarding = false;
  bool _isDemoOtpMode = false;
  String? _verificationId;
  int? _resendToken;
  String? _errorMessage;

  UserModel? get user => _user;
  UserRole get selectedRole => _selectedRole;
  bool get isAuthenticated => _user != null;
  bool get isInitialized => _isInitialized;
  bool get isLoading => _isLoading;
  bool get isOtpSending => _isOtpSending;
  bool get hasSeenOnboarding => _hasSeenOnboarding;
  bool get isDemoOtpMode => _isDemoOtpMode;
  String? get verificationId => _verificationId;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      _hasSeenOnboarding = prefs.getBool(AppConstants.prefOnboardingSeen) ?? false;
      final savedRole = prefs.getString(AppConstants.prefSelectedRole);
      if (savedRole != null) {
        _selectedRole = UserRoleX.fromString(savedRole);
      }
      _user = await _authService.restoreSession();
      if (_user != null) {
        _selectedRole = _user!.role;
      }
    } catch (e) {
      debugPrint('Auth initialize error: $e');
    } finally {
      _isInitialized = true;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> completeOnboarding() async {
    _hasSeenOnboarding = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefOnboardingSeen, true);
    notifyListeners();
  }

  Future<void> setSelectedRole(UserRole role) async {
    _selectedRole = role;
    _errorMessage = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefSelectedRole, role.key);
    notifyListeners();
  }

  UserRole? roleForReservedDemoPhone(String rawPhone) =>
      _authService.roleForReservedDemoPhone(rawPhone);

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<bool> sendOtp(String rawPhone, {bool isResend = false}) async {
    _isOtpSending = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _authService.sendPhoneOtp(
        phoneNumber: rawPhone,
        role: _selectedRole,
        forceResendingToken: isResend ? _resendToken : null,
      );
      _verificationId = result.verificationId;
      _resendToken = result.resendToken;
      _isDemoOtpMode = result.isDemoMode;

      if (result.autoVerified) {
        _user = await _authService.restoreSession();
      }
      _isOtpSending = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isOtpSending = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> verifyOtp({
    required String phoneNumber,
    required String otpCode,
    String? overrideVerificationId,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final verId = overrideVerificationId ??
          _verificationId ??
          'demo-${_selectedRole.key}-$phoneNumber';
      _user = await _authService.verifyOtp(
        phoneNumber: phoneNumber,
        verificationId: verId,
        smsCode: otpCode,
        role: _selectedRole,
      );
      await NotificationService.instance.initialize();
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateProfile({
    required String name,
    required String email,
    required String address,
    required String area,
    XFile? avatarFile,
  }) async {
    if (_user == null) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updatedModel = _user!.copyWith(
        name: name.trim(),
        email: email.trim(),
        address: address.trim(),
        area: area.trim(),
      );
      _user = await _authService.updateProfile(
        updatedModel,
        newAvatarFile: avatarFile,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> saveDeliveryAddress(SavedAddress address) async {
    if (_user == null) return;
    final list = List<SavedAddress>.from(_user!.savedAddresses);
    final idx = list.indexWhere((a) => a.id == address.id);

    final updatedList = list.map((a) {
      return address.isDefault ? a.copyWith(isDefault: false) : a;
    }).toList();

    if (idx >= 0) {
      updatedList[idx] = address;
    } else {
      updatedList.insert(0, address);
    }

    _user = _user!.copyWith(
      address: address.isDefault ? address.fullAddress : _user!.address,
      area: address.isDefault ? address.area : _user!.area,
      latitude: address.isDefault ? address.latitude : _user!.latitude,
      longitude: address.isDefault ? address.longitude : _user!.longitude,
      savedAddresses: updatedList,
    );

    await _authService.persistLocalSession(_user!);
    notifyListeners();
  }

  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();
    await _authService.signOut();
    _user = null;
    _verificationId = null;
    _resendToken = null;
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }
}

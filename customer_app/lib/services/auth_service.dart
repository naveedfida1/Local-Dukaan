import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/constants.dart';
import '../models/user_model.dart';
import 'api_service.dart';

class OtpDispatchResult {
  final String verificationId;
  final bool autoVerified;
  final bool isDemoMode;
  final int? resendToken;

  const OtpDispatchResult({
    required this.verificationId,
    this.autoVerified = false,
    this.isDemoMode = false,
    this.resendToken,
  });
}

class AuthService {
  final ApiService _apiService = ApiService.instance;

  bool get isFirebaseReady => Firebase.apps.isNotEmpty;

  String normalizePakistaniPhone(String rawPhone) {
    var digits = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.startsWith('+92')) {
      return digits;
    }
    if (digits.startsWith('92')) {
      return '+$digits';
    }
    if (digits.startsWith('0')) {
      return '+92${digits.substring(1)}';
    }
    return '+92$digits';
  }

  /// Returns which role owns [normalizedPhone] if it is one of the 3 reserved
  /// role demo numbers, or null for any ordinary phone number.
  UserRole? roleForReservedDemoPhone(String rawPhone) {
    final normalized = normalizePakistaniPhone(rawPhone);
    if (normalized == AppConstants.demoCustomerPhone) {
      return UserRole.customer;
    }
    if (normalized == AppConstants.demoVendorPhone) {
      return UserRole.vendor;
    }
    if (normalized == AppConstants.demoAdminPhone) {
      return UserRole.admin;
    }
    return null;
  }

  void validateRoleForPhone(String normalizedPhone, UserRole selectedRole) {
    final reservedOwner = roleForReservedDemoPhone(normalizedPhone);
    if (reservedOwner != null && reservedOwner != selectedRole) {
      throw Exception(
        'Demo number ${reservedOwner.demoFormatted} is reserved for '
        '${reservedOwner.statementTitle}. Switch role or enter your '
        '${selectedRole.label.toLowerCase()} number.',
      );
    }
  }

  Future<OtpDispatchResult> sendPhoneOtp({
    required String phoneNumber,
    UserRole role = UserRole.customer,
    int? forceResendingToken,
  }) async {
    final normalized = normalizePakistaniPhone(phoneNumber);
    validateRoleForPhone(normalized, role);

    if (!isFirebaseReady) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return OtpDispatchResult(
        verificationId: 'demo-${role.key}-$normalized',
        isDemoMode: true,
      );
    }

    final completer = Completer<OtpDispatchResult>();

    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: normalized,
      timeout: AppConstants.otpTimeout,
      forceResendingToken: forceResendingToken,
      verificationCompleted: (PhoneAuthCredential credential) async {
        try {
          await FirebaseAuth.instance.signInWithCredential(credential);
          if (!completer.isCompleted) {
            completer.complete(
              const OtpDispatchResult(
                verificationId: 'auto-verified',
                autoVerified: true,
              ),
            );
          }
        } catch (e) {
          if (!completer.isCompleted) {
            completer.completeError(e);
          }
        }
      },
      verificationFailed: (FirebaseAuthException e) {
        if (!completer.isCompleted) {
          completer.completeError(
            Exception(e.message ?? 'Phone verification failed.'),
          );
        }
      },
      codeSent: (String verificationId, int? resendToken) {
        if (!completer.isCompleted) {
          completer.complete(
            OtpDispatchResult(
              verificationId: verificationId,
              resendToken: resendToken,
            ),
          );
        }
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        if (!completer.isCompleted) {
          completer.complete(
            OtpDispatchResult(verificationId: verificationId),
          );
        }
      },
    );

    return completer.future;
  }

  Future<UserModel> verifyOtp({
    required String phoneNumber,
    required String verificationId,
    required String smsCode,
    UserRole role = UserRole.customer,
  }) async {
    final normalized = normalizePakistaniPhone(phoneNumber);
    validateRoleForPhone(normalized, role);

    if (!isFirebaseReady || verificationId.startsWith('demo-')) {
      await Future<void>.delayed(const Duration(milliseconds: 550));
      if (smsCode.trim().length != 6) {
        throw Exception('Please enter the 6-digit verification code.');
      }
      final user = await _loadOrCreateLocalUser(normalized, role);
      await persistLocalSession(user, token: 'demo-jwt-${user.id}');
      return user;
    }

    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode.trim(),
    );

    final userCredential =
        await FirebaseAuth.instance.signInWithCredential(credential);
    final fbUser = userCredential.user;
    if (fbUser == null) {
      throw Exception('Authentication failed. Please try again.');
    }

    final idToken = await fbUser.getIdToken();
    final user = await _syncFirebaseUserProfile(
      uid: fbUser.uid,
      phone: fbUser.phoneNumber ?? normalized,
      role: role,
    );

    await persistLocalSession(user, token: idToken ?? '');
    return user;
  }

  Future<UserModel> _syncFirebaseUserProfile({
    required String uid,
    required String phone,
    required UserRole role,
  }) async {
    final firestore = FirebaseFirestore.instance;
    final docRef = firestore.collection('users').doc(uid);
    final doc = await docRef.get();

    UserModel user;
    if (doc.exists && doc.data() != null) {
      user = UserModel.fromJson({...doc.data()!, 'id': uid}).copyWith(role: role);
    } else {
      user = _buildDefaultUser(id: uid, phone: phone, role: role);
      await docRef.set(user.toJson(), SetOptions(merge: true));
    }

    try {
      await _apiService.post(
        ApiEndpoints.login,
        data: {'uid': uid, 'phone': phone, 'role': role.key},
      );
    } catch (e) {
      debugPrint('Backend sync skipped (offline): $e');
    }

    return user;
  }

  Future<UserModel> _loadOrCreateLocalUser(String phone, UserRole role) async {
    final prefs = await SharedPreferences.getInstance();
    final existingJson = prefs.getString(AppConstants.prefUserJson);
    if (existingJson != null && existingJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(existingJson) as Map<String, dynamic>;
        final existing = UserModel.fromJson(decoded);
        if (existing.phone == phone && existing.role == role) {
          return existing;
        }
      } catch (_) {}
    }

    return _buildDefaultUser(
      id: '${role.key}_${phone.replaceAll('+', '')}',
      phone: phone,
      role: role,
    );
  }

  UserModel _buildDefaultUser({
    required String id,
    required String phone,
    required UserRole role,
  }) {
    switch (role) {
      case UserRole.vendor:
        return UserModel(
          id: id,
          name: role.defaultDisplayName,
          phone: phone,
          email: 'vendor.alrehman@localdukan.pk',
          area: 'Gulberg III, Lahore',
          address: 'Shop 4, Main Market, Block K, Gulberg III, Lahore',
          latitude: 31.5179,
          longitude: 74.3542,
          role: UserRole.vendor,
          vendorId: 'v_sabzi_1',
          createdAt: DateTime.now(),
        );
      case UserRole.admin:
        return UserModel(
          id: id,
          name: role.defaultDisplayName,
          phone: phone,
          email: 'admin@localdukan.pk',
          area: 'Lahore Metro Ops',
          address: 'LocalDukan HQ, Main Boulevard, Gulberg III, Lahore',
          latitude: AppConstants.defaultLatitude,
          longitude: AppConstants.defaultLongitude,
          role: UserRole.admin,
          createdAt: DateTime.now(),
        );
      case UserRole.customer:
        return UserModel(
          id: id,
          name: role.defaultDisplayName,
          phone: phone,
          email: 'ali.customer@localdukan.pk',
          area: AppConstants.defaultArea,
          address: 'House 24-B, Block K, Gulberg III, Lahore',
          latitude: AppConstants.defaultLatitude,
          longitude: AppConstants.defaultLongitude,
          role: UserRole.customer,
          savedAddresses: const [
            SavedAddress(
              id: 'addr_home',
              label: 'Home',
              fullAddress: 'House 24-B, Block K, Gulberg III, Lahore',
              area: 'Gulberg III, Lahore',
              landmark: 'Near Main Market',
              latitude: 31.5204,
              longitude: 74.3587,
              isDefault: true,
            ),
            SavedAddress(
              id: 'addr_office',
              label: 'Office',
              fullAddress: 'Suite 12, Siddiq Trade Center, Gulberg II, Lahore',
              area: 'Gulberg II, Lahore',
              landmark: 'Main Boulevard',
              latitude: 31.5276,
              longitude: 74.3490,
              isDefault: false,
            ),
          ],
          createdAt: DateTime.now(),
        );
    }
  }

  Future<UserModel?> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString(AppConstants.prefUserJson);
    if (userJson == null || userJson.isEmpty) return null;

    try {
      final decoded = jsonDecode(userJson) as Map<String, dynamic>;
      return UserModel.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> persistLocalSession(UserModel user, {String? token}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefUserJson, jsonEncode(user.toJson()));
    await prefs.setString(AppConstants.prefSelectedRole, user.role.key);
    if (token != null && token.isNotEmpty) {
      await prefs.setString(AppConstants.prefAuthToken, token);
    }
  }

  Future<UserModel> updateProfile(
    UserModel user, {
    XFile? newAvatarFile,
  }) async {
    var updated = user;

    if (newAvatarFile != null) {
      final bytes = await newAvatarFile.readAsBytes();
      final dataUri =
          Uri.dataFromBytes(bytes, mimeType: 'image/jpeg').toString();

      if (isFirebaseReady) {
        try {
          final ref = FirebaseStorage.instance
              .ref()
              .child('avatars')
              .child('${user.id}.jpg');
          await ref.putData(bytes);
          final downloadUrl = await ref.getDownloadURL();
          updated = updated.copyWith(avatarUrl: downloadUrl);
        } catch (e) {
          debugPrint('Avatar upload fallback to inline data URI: $e');
          updated = updated.copyWith(avatarUrl: dataUri);
        }
      } else {
        updated = updated.copyWith(avatarUrl: dataUri);
      }
    }

    if (isFirebaseReady) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(updated.id)
            .set(updated.toJson(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('Firestore profile update skipped: $e');
      }
    }

    try {
      await _apiService.put(ApiEndpoints.profile, data: updated.toJson());
    } catch (e) {
      debugPrint('API profile update skipped (offline): $e');
    }

    await persistLocalSession(updated);
    return updated;
  }

  Future<void> signOut() async {
    if (isFirebaseReady) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.prefAuthToken);
    await prefs.remove(AppConstants.prefUserJson);
  }
}

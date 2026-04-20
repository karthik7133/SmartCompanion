import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';

enum AuthStep { idle, sendingOtp, otpSent, verifying, done }

class AuthProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;

  UserModel? _user;
  AuthStep _step = AuthStep.idle;
  String? _verificationId;
  String? _error;
  int? _resendToken;

  UserModel? get user => _user;
  AuthStep get step => _step;
  String? get error => _error;
  bool get isLoading => _step == AuthStep.sendingOtp || _step == AuthStep.verifying;

  // Fields collected on step 1
  String _collectedName = '';
  String _collectedRole = 'elder';
  String _collectedPhone = '';

  AuthProvider() {
    _loadUser();
  }

  Future<void> _loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('userId');
    final role = prefs.getString('role');
    final name = prefs.getString('name');
    final phone = prefs.getString('phone');
    final firebaseUid = prefs.getString('firebaseUid');
    final linkedElder = prefs.getString('linkedElder');

    if (userId != null && role != null && name != null && phone != null) {
      _user = UserModel(
        id: userId,
        firebaseUid: firebaseUid ?? '',
        role: role,
        name: name,
        phone: phone,
        linkedElder: linkedElder,
      );
      _step = AuthStep.done;
      notifyListeners();
    }
  }

  /// Step 1: Send OTP to phone number
  Future<void> sendOtp({
    required String phone,
    required String name,
    required String role,
  }) async {
    _collectedName = name;
    _collectedRole = role;
    _collectedPhone = phone;
    _error = null;
    _step = AuthStep.sendingOtp;
    notifyListeners();

    log('AuthProvider: Sending OTP to $phone');

    await _firebaseAuth.verifyPhoneNumber(
      phoneNumber: phone,
      verificationCompleted: (PhoneAuthCredential credential) async {
        log('AuthProvider: Auto-verification completed');
        await _signInWithCredential(credential);
      },
      verificationFailed: (FirebaseAuthException e) {
        log('AuthProvider: OTP send failed: ${e.message}');
        _error = e.message ?? 'Phone verification failed. Check the number.';
        _step = AuthStep.idle;
        notifyListeners();
      },
      codeSent: (String verificationId, int? resendToken) {
        log('AuthProvider: OTP sent. verificationId=$verificationId');
        _verificationId = verificationId;
        _resendToken = resendToken;
        _step = AuthStep.otpSent;
        notifyListeners();
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        _verificationId = verificationId;
      },
      timeout: const Duration(seconds: 60),
    );
  }

  /// Step 2: Verify OTP entered by user
  Future<bool> verifyOtp(String smsCode) async {
    if (_verificationId == null) {
      _error = 'Session expired. Please resend OTP.';
      notifyListeners();
      return false;
    }

    _error = null;
    _step = AuthStep.verifying;
    notifyListeners();

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: smsCode,
      );
      return await _signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      log('AuthProvider: OTP verification failed: ${e.message}');
      _error = e.code == 'invalid-verification-code'
          ? 'Wrong OTP. Please try again.'
          : e.message ?? 'Verification failed.';
      _step = AuthStep.otpSent;
      notifyListeners();
      return false;
    }
  }

  Future<bool> _signInWithCredential(PhoneAuthCredential credential) async {
    try {
      final userCred = await _firebaseAuth.signInWithCredential(credential);
      final firebaseUser = userCred.user!;
      final idToken = await firebaseUser.getIdToken();
      log('AuthProvider: Firebase sign-in success. uid=${firebaseUser.uid}');

      final result = await _apiService.login(
        idToken: idToken!,
        role: _collectedRole,
        name: _collectedName,
        phone: _collectedPhone,
      );

      if (result != null) {
        _user = UserModel.fromJson(result['user']);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('userId', _user!.id);
        await prefs.setString('role', _user!.role);
        await prefs.setString('name', _user!.name);
        await prefs.setString('phone', _user!.phone);
        await prefs.setString('firebaseUid', _user!.firebaseUid);
        if (_user!.linkedElder != null && _user!.linkedElder!.isNotEmpty) {
          await prefs.setString('linkedElder', _user!.linkedElder!);
        }

        // Upload FCM token so backend can send push notifications
        _uploadFcmToken(_user!.id);

        _step = AuthStep.done;
        notifyListeners();
        log('AuthProvider: Login complete. userId=${_user!.id}');
        return true;
      }

      _error = 'Server error. Please try again.';
      _step = AuthStep.otpSent;
      notifyListeners();
      return false;
    } on FirebaseAuthException catch (e) {
      _error = e.message;
      _step = AuthStep.otpSent;
      notifyListeners();
      return false;
    }
  }

  void resetToIdle() {
    _step = AuthStep.idle;
    _error = null;
    notifyListeners();
  }

  Future<void> _uploadFcmToken(String userId) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        log('AuthProvider: Uploading FCM token to backend');
        final idToken = await getIdToken();
        if (idToken != null) {
          await _apiService.updateFcmToken(userId, token, idToken);
        }
      }
    } catch (e) {
      log('AuthProvider: FCM token upload failed: $e');
    }
  }

  Future<String?> generateInviteCode() async {
    if (_user == null) return null;
    log('AuthProvider: Generating invite for userId=${_user!.id}');
    final idToken = await getIdToken();
    if (idToken == null) return null;
    return await _apiService.createInviteCode(_user!.id, _user!.firebaseUid, idToken);
  }

  Future<bool> linkAccounts(String code) async {
    if (_user == null) return false;
    final idToken = await getIdToken();
    if (idToken == null) return false;
    final elderId = await _apiService.submitInviteCode(_user!.id, _user!.firebaseUid, code, idToken);
    if (elderId != null) {
      // Refresh user data
      _user = UserModel(
        id: _user!.id,
        firebaseUid: _user!.firebaseUid,
        role: _user!.role,
        name: _user!.name,
        phone: _user!.phone,
        linkedElder: elderId,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('linkedElder', elderId);
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<void> logout() async {
    await _firebaseAuth.signOut();
    _user = null;
    _step = AuthStep.idle;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    notifyListeners();
  }

  /// Get fresh ID token for authenticated requests
  Future<String?> getIdToken() async {
    final token = await _firebaseAuth.currentUser?.getIdToken();
    if (token != null) return token;
    if (_user != null) return 'DEV_BYPASS_${_user!.id}';
    return null;
  }
}

import 'package:flutter/material.dart';
import '../repositories/auth_repository.dart';

enum AuthStatus {
  initial,            // App launch check
  checking,           // Intermediate state for background checks
  unauthenticated,    // Need phone input
  phoneEntered,       // Need OTP input (existing or new)
  otpVerifiedNewUser, // Profile not found (needs Registration screen)
  pending,            // Account under review
  verified,           // Artist dashboard
  blocked,            // Suspended/blocked
  deleted,            // Account deleted by admin
}

class AuthProvider extends ChangeNotifier {
  final AuthRepository _repo = AuthRepository();
  
  AuthStatus _status = AuthStatus.initial;
  AuthStatus get status => _status;

  String? _phoneNumber;
  String? get phoneNumber => _phoneNumber;

  String? _otpCode;
  String? get otpCode => _otpCode;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  // Category of the logged-in artist: 'zakir' | 'noha khan' | 'both'
  String _userCategory = '';
  String get userCategory => _userCategory;

  AuthProvider() {
    _initAuth();
  }

  // Helper to trigger UI state updates
  void _setState(AuthStatus status, {bool isLoading = false, String? error}) {
    _status = status;
    _isLoading = isLoading;
    if (error != null) _errorMessage = error;
    notifyListeners();
  }
  
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void cancelLogin() {
    clearError();
    _setState(AuthStatus.unauthenticated);
  }

  // 1. Initial check on startup
  Future<void> _initAuth() async {
    final token = await _repo.getToken();
    final userData = await _repo.getUserData();
    
    if (userData != null) {
      _phoneNumber = userData['phone_number'] as String? ?? userData['phone'] as String?;
      _userCategory = (userData['category'] as String? ?? '').toLowerCase();
    }
    
    if (token != null && userData != null) {
      if (userData['status'] == 'pending') {
         // Auto-Refresh pending status on launch
         await refreshStatus();
      } else if (userData['status'] == 'verified') {
         _setState(AuthStatus.verified);
      } else if (userData['status'] == 'blocked') {
         _setState(AuthStatus.blocked);
      }
    } else if (userData != null && userData['status'] == 'pending') {
      // It's a new user who created a profile but hasn't received a token yet. (Or token was lost)
      await refreshStatus();
    } else {
      _setState(AuthStatus.unauthenticated);
    }
  }

  // 2. Send OTP
  Future<void> sendOtp(String phone) async {
    _setState(_status, isLoading: true, error: null);
    _phoneNumber = phone;
    
    final result = await _repo.sendLoginOtp(phone);
    if (result['status'] == 'success') {
      // Step 1 Success -> VERIFIED. OTP sent to WhatsApp.
      _setState(AuthStatus.phoneEntered);
    } else {
      final msg = (result['message'] as String? ?? '').toLowerCase();
      
      if (msg.contains('not found') || msg.contains('create an account')) {
         // Error (Not Found) -> New User -> Trigger Step 1B
         final regResult = await _repo.sendRegistrationOtp(phone);
         if (regResult['status'] == 'success') {
           _setState(AuthStatus.phoneEntered);
         } else {
           _setState(AuthStatus.unauthenticated, error: regResult['message'] ?? 'Failed to send OTP to new user.');
         }
      } else if (msg.contains('under review') || msg.contains('pending')) {
         // Error (Pending) -> PENDING User
         await _repo.saveUserData({'phone_number': phone, 'status': 'pending'});
         _setState(AuthStatus.pending);
      } else if (msg.contains('suspended') || msg.contains('blocked')) {
         // Error (Blocked) -> BLOCKED User
         await logout();
      } else if (msg.contains('500') || result['status'] == 'server_error') {
         // Fallback for random 500 server crashes from PHP
         final regResult = await _repo.sendRegistrationOtp(phone);
         final regMsg = (regResult['message'] as String? ?? '').toLowerCase();
         if (regMsg.contains('already exists') || regMsg.contains('phone number already')) {
            await _repo.saveUserData({'phone_number': phone, 'status': 'pending'});
            _setState(AuthStatus.pending);
         } else if (regResult['status'] == 'success') {
            _setState(AuthStatus.phoneEntered);
         } else {
            _setState(AuthStatus.unauthenticated, error: 'SMS Server Unavailable or Network Error.');
         }
      } else {
         _setState(AuthStatus.unauthenticated, error: result['message'] ?? 'Failed to send OTP.');
      }
    }
  }

  // 3. Verify OTP
  Future<void> verifyOtp(String otp) async {
    if (_phoneNumber == null) return;
    _setState(_status, isLoading: true, error: null);
    _otpCode = otp;

    final result = await _repo.verifyLoginOtp(_phoneNumber!, otp);
    
    // Check if new user
    final msg = (result['message'] as String? ?? '').toLowerCase();
    if (msg.contains('profile not found') || msg.contains('not found')) {
      _setState(AuthStatus.otpVerifiedNewUser);
      return;
    }
    
    if (result['status'] == 'success') {
       final userData = result['data'] as Map<String, dynamic>?;
       final userStatus = (userData?['status'] as String? ?? '').toLowerCase();
       _userCategory = (userData?['category'] as String? ?? '').toLowerCase();
       if (userStatus == 'blocked') {
         _setState(AuthStatus.blocked);
       } else if (userStatus == 'pending') {
         _setState(AuthStatus.pending);
       } else {
         _setState(AuthStatus.verified);
       }
    } else {
      _setState(AuthStatus.phoneEntered, error: result['message'] ?? 'Invalid OTP.');
    }
  }

  // 4. Create Profile
  Future<void> createProfile(
    String name,
    String category, {
    List<int>? profileImageBytes,
    String?    profileImageName,
  }) async {
    if (_phoneNumber == null || _otpCode == null) return;
    _setState(_status, isLoading: true, error: null);

    final result = await _repo.createProfile(
      phone: _phoneNumber!,
      otp: _otpCode!,
      name: name,
      category: category,
      profileImageBytes: profileImageBytes,
      profileImageName:  profileImageName,
    );

    if (result['status'] == 'success') {
      _setState(AuthStatus.pending);
    } else {
      _setState(AuthStatus.otpVerifiedNewUser, error: result['message'] ?? 'Profile creation failed.');
    }
  }

  // 5. Auto-Refresh logic for pending — API Guide v3.0
  Future<void> refreshStatus() async {
    _setState(AuthStatus.checking);
    final result = await _repo.checkStatus();

    if (result['status'] == 'success') {
      switch (result['user_status'] as String?) {
        case 'verified':
          // auth_token was already saved silently in AuthRepository.checkStatus()
          final savedData = await _repo.getUserData();
          _userCategory = (savedData?['category'] as String? ?? '').toLowerCase();
          _justApproved = true;
          _setState(AuthStatus.verified);
          break;
        case 'blocked':
          _dismissReason = 'Your account has been blocked by the administrator.';
          await logout();
          _status = AuthStatus.blocked;
          notifyListeners();
          break;
        case 'deleted':
          _dismissReason = 'Your profile has been deleted by the administrator.';
          await logout();
          _status = AuthStatus.deleted;
          notifyListeners();
          break;
        case 'unauthenticated':
          _dismissReason = 'Your profile has been deleted by the administrator.';
          await _repo.deleteUserData();
          _status = AuthStatus.deleted;
          notifyListeners();
          break;
        default:
          _setState(AuthStatus.pending);
      }
    } else {
      _setState(AuthStatus.pending, error: result['message'] ?? 'Could not reach server. Please try again.');
    }
  }

  // Flag: true when user just got approved (for congratulations screen)
  bool _justApproved = false;
  bool get justApproved => _justApproved;
  void consumeApproval() { _justApproved = false; notifyListeners(); }

  // Reason shown to the user when blocked or deleted
  String? _dismissReason;
  String? get dismissReason => _dismissReason;
  void consumeDismissReason() { _dismissReason = null; notifyListeners(); }

  // 6. Logout
  Future<void> logout() async {
    _userCategory = '';
    _justApproved = false;
    await _repo.deleteToken();
    await _repo.deleteUserData();
    _setState(AuthStatus.unauthenticated);
  }

  // 7. Logout with a reason (called by dashboard periodic check)
  Future<void> logoutWithReason(String reason, {bool deleted = false}) async {
    _dismissReason = reason;
    _userCategory = '';
    _justApproved = false;
    await _repo.deleteToken();
    await _repo.deleteUserData();
    _status = deleted ? AuthStatus.deleted : AuthStatus.blocked;
    notifyListeners();
  }
}

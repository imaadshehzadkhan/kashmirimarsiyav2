import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// ============================================================
///  AuthService — strictly follows the API guide:
///  https://marsiyaapp.site/api/
///
///  Registration flow  (new user):
///   1. send_whatsapp_otp.php   → sends 4-digit WhatsApp OTP
///   2. verify_otp_and_create_profile.php
///                              → OTP + name + category
///                              → returns status = "pending"
///
///  Login flow (existing user):
///   1. login_send_otp.php      → sends OTP (ONLY works if account is verified)
///   2. login_verify_otp.php    → returns auth_token + user data
///                              → check user.status:
///                                  "verified" → full access
///                                  "pending"  → show banner, hide upload
///                                  "blocked"  → logout + show dialog
/// ============================================================
class AuthService {
  static const String baseUrl = 'https://marsiyaapp.site/api';
  static const String apiKey  = 'MOHAMMADASKERYMALIKFROMNOWLARI';
  static const _storage       = FlutterSecureStorage();

  static const String _tokenKey    = 'auth_token';
  static const String _userDataKey = 'user_data';

  // ─── Storage helpers ──────────────────────────────────────────────────────

  static Future<void>   saveToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  static Future<String?> getToken() =>
      _storage.read(key: _tokenKey);

  static Future<bool> isLoggedIn() async {
    final t = await getToken();
    return t != null && t.isNotEmpty;
  }

  static Future<void> saveUserData(Map<String, dynamic> data) =>
      _storage.write(key: _userDataKey, value: jsonEncode(_sanitize(data)));

  static Future<Map<String, dynamic>?> getUserData() async {
    final raw = await _storage.read(key: _userDataKey);
    if (raw == null) return null;
    try { return jsonDecode(raw) as Map<String, dynamic>; }
    catch (_) { return null; }
  }

  static Future<void> logout() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userDataKey);
  }

  // ─── URL fixer (handles misconfigured localhost URLs from backend) ─────────

  static String _fixUrl(String url) {
    var fixed = url
        .replaceAll('http://localhost/admin/', 'https://marsiyaapp.site/Kashmirmarsiyaadmin/')
        .replaceAll('http://localhost/', 'https://marsiyaapp.site/')
        .replaceAll('http://127.0.0.1/admin/', 'https://marsiyaapp.site/Kashmirmarsiyaadmin/')
        .replaceAll('http://127.0.0.1/', 'https://marsiyaapp.site/');
    if (!fixed.startsWith('http')) {
      if (fixed.startsWith('/')) {
        fixed = 'https://marsiyaapp.site$fixed';
      } else if (fixed.isNotEmpty) {
        fixed = 'https://marsiyaapp.site/$fixed';
      }
    }
    return fixed;
  }

  static Map<String, dynamic> _sanitize(Map<String, dynamic> data) {
    final r = Map<String, dynamic>.from(data);
    if (r['profile_image'] is String) {
      r['profile_image'] = _fixUrl(r['profile_image'] as String);
    }
    return r;
  }

  // ─── Utility: safe POST ────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> _post(
    String endpoint,
    Map<String, dynamic> body, {
    String? debugTag,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/$endpoint'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ).timeout(timeout);

      if (response.body.trim().isEmpty) {
        debugPrint('[$debugTag] empty body (${response.statusCode})');
        return {'status': 'server_error', 'message': 'Server returned an empty response. Please try again.'};
      }

      // Some endpoints return HTML on 500
      if (response.statusCode >= 500) {
        debugPrint('[$debugTag] HTTP ${response.statusCode}');
        return {'status': 'server_error', 'message': 'Server error (${response.statusCode}). Please try again.'};
      }

      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        debugPrint('[$debugTag] $data');
        return data;
      } on FormatException {
        debugPrint('[$debugTag] non-JSON body: ${response.body.substring(0, 200)}');
        return {'status': 'server_error', 'message': 'Unexpected server response. Please try again.'};
      }
    } on Exception catch (e) {
      final msg = e.toString().toLowerCase().contains('timeout')
          ? 'Request timed out. Check your internet connection.'
          : 'Network error. Please check your connection and try again.';
      debugPrint('[$debugTag] exception: $e');
      return {'status': 'error', 'message': msg};
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  // REGISTRATION FLOW (new user)
  // ══════════════════════════════════════════════════════════════════════════

  /// STEP 1 — Send a WhatsApp OTP for a brand-new user registration.
  /// Endpoint: send_whatsapp_otp.php
  /// Works for any phone number.
  static Future<Map<String, dynamic>> sendRegistrationOtp(String phoneNumber) =>
      _post('send_whatsapp_otp.php', {'phone_number': phoneNumber}, debugTag: 'REG_OTP');

  /// STEP 2 — Create profile (verifies OTP + creates account with status=pending).
  /// Endpoint: verify_otp_and_create_profile.php
  /// Returns: { status: "success", data: { ..., status: "pending" } }
  static Future<Map<String, dynamic>> createProfile({
    required String phoneNumber,
    required String otpCode,
    required String name,
    required String category,
    String? email,
    List<int>? profileImageBytes,
    String? profileImageName,
  }) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/verify_otp_and_create_profile.php'));
      request.fields['phone_number'] = phoneNumber;
      request.fields['otp_code'] = otpCode;
      request.fields['name'] = name;
      request.fields['category'] = category;
      if (email != null && email.isNotEmpty) request.fields['email'] = email;

      if (profileImageBytes != null && profileImageName != null) {
        request.files.add(
          http.MultipartFile.fromBytes('profile_image', profileImageBytes, filename: profileImageName),
        );
      }

      final streamedResponse = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamedResponse);

      if (response.body.trim().isEmpty) {
        return {'status': 'server_error', 'message': 'Empty server response.'};
      }
      if (response.statusCode >= 500) {
        return {'status': 'server_error', 'message': 'HTTP ${response.statusCode}'};
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      debugPrint('[CREATE_PROFILE] $data');

      if (data['status'] == 'success' && data['data'] != null) {
        await saveUserData(data['data'] as Map<String, dynamic>);
      }

      return data;
    } catch (e) {
      debugPrint('[CREATE_PROFILE] error: $e');
      return {'status': 'error', 'message': 'Network error. Please try again.'};
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  // LOGIN FLOW (existing user — status must be "verified" OR "pending")
  // ══════════════════════════════════════════════════════════════════════════

  /// STEP 1 — Send login OTP.
  /// Endpoint: login_send_otp.php
  /// SUCCESS: account exists (verified or pending — backend handles both).
  /// ERROR "Account not found": phone not registered at all.
  static Future<Map<String, dynamic>> sendLoginOtp(String phoneNumber) =>
      _post('login_send_otp.php', {'phone_number': phoneNumber}, debugTag: 'LOGIN_OTP');

  /// STEP 2 — Verify login OTP and receive auth_token.
  /// Endpoint: login_verify_otp.php
  /// On success: saves auth_token + user data locally.
  static Future<Map<String, dynamic>> verifyLoginOtp(
    String phoneNumber,
    String otpCode,
  ) async {
    final data = await _post(
      'login_verify_otp.php',
      {'phone_number': phoneNumber, 'otp_code': otpCode},
      debugTag: 'LOGIN_VERIFY',
    );

    if (data['status'] == 'success') {
      if (data['auth_token'] != null) {
        await saveToken(data['auth_token'] as String);
      }
      if (data['data'] != null) {
        await saveUserData(data['data'] as Map<String, dynamic>);
      }
    }

    return data;
  }

  // ══════════════════════════════════════════════════════════════════════════
  // AUTHENTICATED CALLS
  // ══════════════════════════════════════════════════════════════════════════

  /// GET /my_content.php — requires auth_token.
  static Future<Map<String, dynamic>> getMyContent() async {
    try {
      final token = await getToken();
      debugPrint('[getMyContent] token: $token');
      if (token == null) return {'status': 'error', 'message': 'Not logged in.'};
      final response = await http.get(
        Uri.parse('$baseUrl/my_content.php'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 15));
      debugPrint('[getMyContent] status: ${response.statusCode}');
      debugPrint('[getMyContent] body: ${response.body}');
      if (response.body.trim().isEmpty) return {'status': 'error', 'message': 'Empty response'};
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[getMyContent] error: $e');
      return {'status': 'error', 'message': 'Network error. Please try again.'};
    }
  }

  /// POST /check_account_status.php — polls whether current account is still active.
  /// Used by the dashboard every 30 seconds to detect admin block/delete in real time.
  static Future<Map<String, dynamic>> checkAccountStatus() async {
    try {
      final token    = await getToken();
      final userData = await getUserData();
      final phone    = userData?['phone_number'] as String? ?? userData?['phone'] as String? ?? '';
      if (token == null && phone.isEmpty) return {'status': 'error', 'message': 'Not logged in.'};

      // Prefer Bearer token if available, otherwise fall back to phone_number
      final Map<String, String> headers = token != null
          ? {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'}
          : {'Content-Type': 'application/json'};

      final response = await http.post(
        Uri.parse('$baseUrl/check_account_status.php'),
        headers: headers,
        body: jsonEncode({'phone_number': phone}),
      ).timeout(const Duration(seconds: 10));

      if (response.body.trim().isEmpty) return {'status': 'error'};
      if (response.statusCode >= 400 && response.body.contains('<html')) return {'status': 'error'};
      try {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } on FormatException {
        return {'status': 'error'};
      }
    } catch (e) {
      debugPrint('[checkAccountStatus] error: $e');
      return {'status': 'error'};
    }
  }


  /// GET /get_author_content.php — public endpoint, fallback for my content.
  static Future<Map<String, dynamic>> getAuthorContent(String authorId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/get_author_content.php?api_key=$apiKey&author_id=$authorId'),
      ).timeout(const Duration(seconds: 15));
      debugPrint('[getAuthorContent] body: ${response.body}');
      if (response.body.trim().isEmpty) return {'status': 'error'};
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[getAuthorContent] error: $e');
      return {'status': 'error'};
    }
  }

  /// POST /update_profile.php (multipart) — requires auth_token.
  static Future<Map<String, dynamic>> updateProfile({
    required String name,
    String? email,
    List<int>? profileImageBytes,
    String? profileImageName,
  }) async {
    try {
      final token = await getToken();
      if (token == null) return {'status': 'error', 'message': 'Not logged in.'};

      final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/update_profile.php'));
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['name'] = name;
      if (email != null && email.isNotEmpty) request.fields['email'] = email;
      if (profileImageBytes != null && profileImageName != null) {
        request.files.add(
          http.MultipartFile.fromBytes('profile_image', profileImageBytes, filename: profileImageName),
        );
      }

      final resp = await http.Response.fromStream(await request.send());
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      debugPrint('updateProfile: $data');

      // Persist the new profile_image URL into local storage so dashboard reflects it immediately
      if (data['status'] == 'success' && data['data'] != null) {
        final existing = await getUserData() ?? {};
        final updated  = Map<String, dynamic>.from(existing);
        final newData  = data['data'] as Map<String, dynamic>;
        if (newData['profile_image'] != null) {
          updated['profile_image'] = _fixUrl(newData['profile_image'] as String);
        }
        if (newData['name'] != null) updated['name'] = newData['name'];
        await saveUserData(updated);
      }

      return data;
    } catch (e) {
      debugPrint('updateProfile error: $e');
      return {'status': 'error', 'message': 'Network error. Please try again.'};
    }
  }

  /// POST /upload_content.php (multipart) — requires auth_token.
  static Future<Map<String, dynamic>> uploadContent({
    required String type,
    required String title,
    required List<int> fileBytes,
    required String fileName,
    String? duration,
  }) async {
    try {
      final token = await getToken();
      if (token == null) return {'status': 'error', 'message': 'Not logged in.'};

      final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/upload_content.php'));
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['type']  = type;
      request.fields['title'] = title;
      if (duration != null) request.fields['duration'] = duration;
      request.files.add(http.MultipartFile.fromBytes('file', fileBytes, filename: fileName));

      final resp = await http.Response.fromStream(await request.send());
      return jsonDecode(resp.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('uploadContent error: $e');
      return {'status': 'error', 'message': 'Network error. Please try again.'};
    }
  }

  /// POST /delete_content.php — requires auth_token.
  static Future<Map<String, dynamic>> deleteContent({
    required int contentId,
    required String type,
  }) async {
    try {
      final token = await getToken();
      if (token == null) return {'status': 'error', 'message': 'Not logged in.'};
      final resp = await http.post(
        Uri.parse('$baseUrl/delete_content.php'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: jsonEncode({'content_id': contentId, 'type': type}),
      );
      return jsonDecode(resp.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('deleteContent error: $e');
      return {'status': 'error', 'message': 'Network error. Please try again.'};
    }
  }

  // ─── Backward compat aliases ──────────────────────────────────────────────
  /// Alias: verifyOtp → verifyLoginOtp (used in artist_dashboard and pending screen)
  static Future<Map<String, dynamic>> verifyOtp(String phone, String otp) =>
      verifyLoginOtp(phone, otp);

  /// POST /delete_profile.php — permanently deletes the account.
  static Future<Map<String, dynamic>> deleteProfile() async {
    try {
      final token = await getToken();
      final userData = await getUserData();
      final phone = userData?['phone_number'] as String? ?? userData?['phone'] as String? ?? '';
      
      if (token == null) return {'status': 'error', 'message': 'Not logged in.'};
      if (phone.isEmpty) return {'status': 'error', 'message': 'User phone number missing.'};

      final resp = await http.post(
        Uri.parse('$baseUrl/delete_profile.php'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: jsonEncode({'phone_number': phone}),
      ).timeout(const Duration(seconds: 15));
      
      debugPrint('[deleteProfile] Status: ${resp.statusCode}');
      debugPrint('[deleteProfile] ${resp.body.length > 200 ? resp.body.substring(0, 200) + "..." : resp.body}');

      if (resp.statusCode == 404) {
        return {'status': 'error', 'message': 'Server endpoint does not exist yet.'};
      }
      if (resp.statusCode >= 500) {
         return {'status': 'error', 'message': 'Server returned error ${resp.statusCode}'};
      }

      final result = jsonDecode(resp.body) as Map<String, dynamic>;
      if (result['status'] == 'success') {
        await _storage.deleteAll();
      }
      return result;
    } catch (e) {
      debugPrint('deleteProfile error: $e');
      return {'status': 'error', 'message': 'Network error. Please try again.'};
    }
  }
}

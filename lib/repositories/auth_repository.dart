import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthRepository {
  static const String _baseUrl = 'https://marsiyaapp.site/api';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<Map<String, dynamic>> _post(String endpoint, Map<String, dynamic> body, {String? token}) async {
    final headers = {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/$endpoint'),
        headers: headers,
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.isEmpty) return {'status': 'server_error'};
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {'status': 'server_error', 'message': 'Status code ${response.statusCode}'};
    } catch (e) {
      return {'status': 'error', 'message': e.toString()};
    }
  }



  Future<void> saveToken(String token) async => await _storage.write(key: 'auth_token', value: token);
  Future<String?> getToken() async => await _storage.read(key: 'auth_token');
  Future<void> deleteToken() async => await _storage.delete(key: 'auth_token');

  String _fixUrl(String url) {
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

  Map<String, dynamic> _sanitize(Map<String, dynamic> data) {
    final r = Map<String, dynamic>.from(data);
    if (r['profile_image'] is String) {
      r['profile_image'] = _fixUrl(r['profile_image'] as String);
    }
    return r;
  }

  Future<void> saveUserData(Map<String, dynamic> data) async => await _storage.write(key: 'user_data', value: jsonEncode(_sanitize(data)));
  Future<Map<String, dynamic>?> getUserData() async {
    final str = await _storage.read(key: 'user_data');
    if (str != null) return jsonDecode(str) as Map<String, dynamic>;
    return null;
  }
  Future<void> deleteUserData() async => await _storage.delete(key: 'user_data');

  Future<Map<String, dynamic>> sendLoginOtp(String phone) {
    return _post('login_send_otp.php', {'phone_number': phone});
  }

  Future<Map<String, dynamic>> verifyLoginOtp(String phone, String otp) async {
    final res = await _post('login_verify_otp.php', {'phone_number': phone, 'otp_code': otp});
    if (res['status'] == 'success') {
      if (res['auth_token'] != null) await saveToken(res['auth_token']);
      if (res['data'] != null) await saveUserData(res['data'] as Map<String, dynamic>);
    }
    return res;
  }

  Future<Map<String, dynamic>> sendRegistrationOtp(String phone) {
    return _post('send_whatsapp_otp.php', {'phone_number': phone});
  }


  Future<Map<String, dynamic>> createProfile({
    required String phone,
    required String otp,
    required String name,
    required String category,
    List<int>? profileImageBytes,
    String?    profileImageName,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$_baseUrl/verify_otp_and_create_profile.php'),
      );
      request.fields['phone_number'] = phone;
      request.fields['otp_code']     = otp;
      request.fields['name']         = name;
      request.fields['category']     = category;

      if (profileImageBytes != null && profileImageBytes.isNotEmpty) {
        request.files.add(http.MultipartFile.fromBytes(
          'profile_image', profileImageBytes, filename: profileImageName ?? 'profile.jpg',
        ));
      }

      final streamed = await request.send().timeout(const Duration(seconds: 20));
      final body     = await streamed.stream.bytesToString();
      if (body.isEmpty) return {'status': 'server_error'};
      final res = jsonDecode(body) as Map<String, dynamic>;

      if (res['status'] == 'success') {
        final dataToSave = res['data'] != null
            ? Map<String, dynamic>.from(res['data'] as Map)
            : <String, dynamic>{'status': 'pending'};
        dataToSave['phone_number'] = phone;
        await saveUserData(dataToSave);
      }
      return res;
    } catch (e) {
      return {'status': 'error', 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> checkStatus() async {
    final userData = await getUserData();
    final phone = userData?['phone_number'] as String? ?? userData?['phone'] as String?;

    if (phone == null) {
      return {'status': 'error', 'message': 'Phone number not found locally. Please login again.'};
    }

    final res = await _post('check_account_status.php', {'phone_number': phone});

    if (res['status'] == 'success') {
      // Admin approved — save token and user data
      if (res['auth_token'] != null) await saveToken(res['auth_token'] as String);
      if (res['data'] != null) {
        final dataToSave = Map<String, dynamic>.from(res['data'] as Map);
        dataToSave['phone_number'] = phone;
        await saveUserData(dataToSave);
      }

      return {'status': 'success', 'user_status': 'verified'};
    } else if (res['status'] == 'pending') {
      return {'status': 'success', 'user_status': 'pending'};
    } else if (res['status'] == 'blocked') {
      return {'status': 'success', 'user_status': 'blocked', 'message': res['message']};
    } else {
      return {'status': 'error', 'message': res['message'] ?? 'Could not reach server.'};
    }
  }
}

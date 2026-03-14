import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl = 'https://marsiyaapp.site/api';
  static const String apiKey = 'MOHAMMADASKERYMALIKFROMNOWLARI';

  // Generic GET request with automatic error handling
  static Future<Map<String, dynamic>> get(
    String endpoint, {
    Map<String, String>? queryParams,
  }) async {
    try {
      // Build URL with API key
      final Map<String, String> params = {
        'api_key': apiKey,
        ...?queryParams,
      };

      final uri = Uri.parse('$baseUrl/$endpoint').replace(
        queryParameters: params,
      );

      print('🌐 API Request: $uri');

      // Add Headers to trick Hostinger's Firewall/Cloudflare
      final response = await http.get(uri, headers: {
        'User-Agent':
            'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Mobile/15E148 Safari/604.1',
        'Accept': 'application/json, text/plain, */*',
        'Accept-Language': 'en-US,en;q=0.9',
        'Referer': 'https://marsiyaapp.site/',
      });

      print('📥 Response Status: ${response.statusCode}');
      print('📦 Response Length: ${response.body.length} bytes');

      // Check status code
      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body);

        if (jsonData['status'] == 'success') {
          return jsonData;
        } else {
          throw Exception(jsonData['message'] ?? 'API returned error status');
        }
      } else if (response.statusCode == 401) {
        throw Exception('Invalid API key');
      } else if (response.statusCode == 403) {
        throw Exception('Access forbidden - Check Hostinger WAF settings');
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ API Error: $e');
      rethrow;
    }
  }

  // Generic POST request
  static Future<Map<String, dynamic>> post(
    String endpoint, {
    required Map<String, dynamic> body,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/$endpoint');

      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'User-Agent':
              'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Mobile/15E148 Safari/604.1',
          'Accept': 'application/json, text/plain, */*',
          'Accept-Language': 'en-US,en;q=0.9',
          'Referer': 'https://marsiyaapp.site/',
        },
        body: jsonEncode({
          'api_key': apiKey,
          ...body,
        }),
      );

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body);
        return jsonData;
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ API Error: $e');
      rethrow;
    }
  }
}

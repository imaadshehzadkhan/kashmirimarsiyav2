import 'dart:convert';
import 'package:http/http.dart' as http;

Future<void> main() async {
  // 1. Ask for WhatsApp OTP
  final phone = '+917889704442';
  final sendWaUrl = Uri.parse('https://marsiyaapp.site/api/send_whatsapp_otp.php');
  final res1 = await http.post(sendWaUrl, headers: {'Content-Type': 'application/json'}, body: jsonEncode({'phone_number': phone}));
  print('WA OTP Response: ${res1.body}');
  
  final data1 = jsonDecode(res1.body);
  final otp = data1['test_otp_code_do_not_use_in_prod'];
  
  if (otp != null) {
      // 2. Verify with login_verify_otp
      final verDUrl = Uri.parse('https://marsiyaapp.site/api/login_verify_otp.php');
      final res2 = await http.post(verDUrl, headers: {'Content-Type': 'application/json'}, body: jsonEncode({'phone_number': phone, 'otp_code': otp.toString()}));
      print('Login Verify Response: ${res2.body}');
  }
}

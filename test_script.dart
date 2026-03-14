import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final res = await http.post(
    Uri.parse('https://marsiyaapp.site/api/login_send_otp.php'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'phone_number': '+918899199442'})
  );
  print('Status code: ${res.statusCode}');
  print('Body: ${res.body}');
}

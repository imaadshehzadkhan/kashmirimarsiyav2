import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final url = Uri.parse('https://marsiyaapp.site/api/get_posters.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI');
  print('--- FLUTTER APP NETWORK SIMULATION ---');
  print('Calling: $url');
  final response = await http.get(url);
  
  print('\n=== EXACT SERVER RESPONSE RECEIVED BY FLUTTER ===');
  print('HTTP Status Code: ${response.statusCode}');
  print('\n=== RESPONSE HEADERS (From Server) ===');
  response.headers.forEach((key, value) {
    print('$key: $value');
  });
  
  print('\n=== RAW RESPONSE BODY (Error Page HTML) ===');
  print(response.body);
}

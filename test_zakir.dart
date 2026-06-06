import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final res = await http.get(Uri.parse('https://marsiyaapp.site/api/get_recommended_zakir.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&limit=15'));
  print(res.body);
  final data = jsonDecode(res.body)['data'];
  print(data[0]);
}

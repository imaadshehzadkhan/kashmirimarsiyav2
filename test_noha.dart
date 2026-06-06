import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final res = await http.get(Uri.parse('https://marsiyaapp.site/api/get_recommended_noha_khan.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&limit=15'));
  print(res.body);
}

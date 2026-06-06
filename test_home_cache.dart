import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final grouped = <String, List<Map<String, dynamic>>>{
    'Zakir': [],
    'Noha Khan': [],
    'Both': [],
  };

  try {
      final zakirRes = await http
          .get(Uri.parse(
              'https://marsiyaapp.site/api/get_recommended_zakir.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&limit=15'))
          .timeout(const Duration(seconds: 10));

      final nohaRes = await http
          .get(Uri.parse(
              'https://marsiyaapp.site/api/get_recommended_noha_khan.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&limit=15'))
          .timeout(const Duration(seconds: 10));

      if (zakirRes.statusCode == 200) {
        final j = jsonDecode(zakirRes.body);
        if (j['status'] == 'success' && j['data'] != null) {
          grouped['Zakir'] =
              List<Map<String, dynamic>>.from(j['data'] as List);
        }
      }

      if (nohaRes.statusCode == 200) {
        final j = jsonDecode(nohaRes.body);
        if (j['status'] == 'success' && j['data'] != null) {
          grouped['Noha Khan'] =
              List<Map<String, dynamic>>.from(j['data'] as List);
        }
      }

      grouped['Both'] = [...grouped['Zakir']!, ...grouped['Noha Khan']!];
      print(grouped['Zakir']?.length);
      print(grouped['Noha Khan']?.length);
  } catch (e) {
      print("Error: ");
      print(e);
  }
}

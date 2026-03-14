import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:http/http.dart' as http;

void main() async {
  final List<String> apiUrls = [
    'https://marsiyaapp.site/api/get_full_marsiya_pdf.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI',
    'https://marsiyaapp.site/api/get_short_marsiya_pdf.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI',
    'https://marsiyaapp.site/api/get_profiles_by_category.php?category=Zakir&api_key=MOHAMMADASKERYMALIKFROMNOWLARI',
    'https://marsiyaapp.site/api/get_profiles_by_category.php?category=Noha+Khan&api_key=MOHAMMADASKERYMALIKFROMNOWLARI',
    'https://marsiyaapp.site/api/get_popup_message.php', // Notice: no API key
    'https://marsiyaapp.site/api/get_posters.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI',
    'https://marsiyaapp.site/api/get_marsiya.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&page=1&limit=20',
    'https://marsiyaapp.site/api/get_noha.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&page=1&limit=20',
    'https://marsiyaapp.site/api/get_recommended_noha_khan.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&limit=10',
    'https://marsiyaapp.site/api/get_recommended_zakir.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&limit=10',
  ];

  Map<String, String> browserHeaders = {
    'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Mobile/15E148 Safari/604.1',
    'Accept': 'application/json, text/plain, */*',
    'Accept-Language': 'en-US,en;q=0.9',
    'Referer': 'https://marsiyaapp.site/',
  };

  print("==== STARTING API TESTS WITHOUT CUSTOM HEADERS ====");
  for (var url in apiUrls) {
    await testApi(url, headers: null, tryHeadersFallback: true);
  }

  // Testing Image URLs and PDF URLs that might fail due to "Cache" or "Old Domain"
  print("\n\n==== VERIFYING DATA INTEGRITY (Images & PDFs) ====");
  await verifyDataIntegrity(apiUrls.first);
}

Future<void> testApi(String urlStr, {Map<String, String>? headers, bool tryHeadersFallback = false}) async {
  final url = Uri.parse(urlStr);
  try {
    print('\n═══════════════════════════════════════');
    print('API URL: ${url}');
    print('Using custom headers? ${headers != null}');
    
    final response = headers != null ? await http.get(url, headers: headers) : await http.get(url);
    
    print('Status Code: ${response.statusCode}');
    print('Headers: ${response.headers}');
    print('Body Length: ${response.bodyBytes.length}');
    
    String bodyStr = response.body;
    print('First 500 chars: ${bodyStr.substring(0, min(500, bodyStr.length))}');
    print('═══════════════════════════════════════');

    if (response.statusCode == 200) {
      try {
        final jsonData = jsonDecode(bodyStr);
        print('✅ JSON Parsed Successfully!');
        print('Decoded JSON Status: ${jsonData["status"]}');
        
        var data = jsonData['data'];
        if (data is List) {
          print('Data count: ${data.length}');
        } else if (data is Map) {
          print('Data structure is Map (Object). Format seems okay.');
        } else {
          print('Data is null or unknown type.');
        }

      } catch (e) {
        print('❌ JSON PARSING ERROR: ${e}');
      }
    } else if ((response.statusCode == 403 || response.statusCode == 406) && tryHeadersFallback) {
      print('⚠️ Failed without headers. Retrying WITH browser headers...');
      Map<String, String> fallbackHeaders = {
        'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Mobile/15E148 Safari/604.1',
        'Accept': 'application/json, text/plain, */*',
      };
      await testApi(urlStr, headers: fallbackHeaders, tryHeadersFallback: false);
    } else {
      print('❌ ERROR Response: statusCode ${response.statusCode}');
    }
  } catch (e, stackTrace) {
    print('❌ NETWORK ERROR: ${e}');
  }
}

Future<void> verifyDataIntegrity(String fullMarsiyaUrl) async {
  try {
    final response = await http.get(Uri.parse(fullMarsiyaUrl));
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      if (json['data'] != null && json['data'].isNotEmpty) {
        int bound = min(3, (json['data'] as List).length);
        print('Analyzing first ${bound} PDFs from ${fullMarsiyaUrl}...');
        for(int i = 0; i < bound; i++) {
          final item = json['data'][i];
          final titleStr = item['title'];
          final pdfStr = item['pdf_url'];
          final imgStr = item['image_url'];

          print('\ntitle: ${titleStr}');
          print('pdf_url: ${pdfStr}');
          print('image_url: ${imgStr}');
          
          if (pdfStr != null && pdfStr.toString().isNotEmpty) {
            String pdfUrl = pdfStr.toString();
            if (pdfUrl.contains('algodream.in')) {
               print('❌ WARNING: Still contains algodream.in !');
            } else {
               print('✅ PDF domain is fine. -> ${pdfUrl}');
               // Try heads
               try {
                  final head = await http.head(Uri.parse(pdfUrl));
                  print('   -> HEAD response: ${head.statusCode}');
                  if (head.statusCode != 200) {
                    print('   -> Try GET for 1 byte...');
                    final req = http.Request('GET', Uri.parse(pdfUrl));
                    req.headers['Range'] = 'bytes=0-1';
                    final sr = await req.send();
                    print('   -> GET range response: ${sr.statusCode}');
                  }
               } catch(ex) {
                  print('   -> Error checking PDF accessibility: ${ex}');
               }
            }
          }
        }
      }
    }
  } catch (e) {
    print("Failed to run data integrity check: ${e}");
  }
}

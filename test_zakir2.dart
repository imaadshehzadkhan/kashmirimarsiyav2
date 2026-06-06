import 'dart:convert';
import 'package:http/http.dart' as http;

class ArtistItem {
  final String id;
  final String name;
  final String imageUrl;
  final String category;
  final String? description;
  final String profileImage;
  final int totalViews;

  ArtistItem({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.category,
    this.description,
    required this.profileImage,
    required this.totalViews,
  });

  factory ArtistItem.fromJson(Map<String, dynamic> json) {
    String imageUrl = json['imageUrl'] ?? json['profile_image'] ?? '';
    return ArtistItem(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      imageUrl: imageUrl,
      category: json['category'] ?? '',
      description: json['description'],
      profileImage: imageUrl,
      totalViews: int.tryParse(json['total_views']?.toString() ?? '0') ?? 0,
    );
  }
}

void main() async {
  final res = await http.get(Uri.parse('https://marsiyaapp.site/api/get_recommended_zakir.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&limit=15'));
  print(res.body);
  final data = jsonDecode(res.body)['data'] as List;
  try {
    final List<ArtistItem> items = data.map((e) => ArtistItem.fromJson(e)).toList();
    print("Parsed ${items.length} items successfully");
    print(items[0].name);
  } catch(e) {
    print("Error parsing: $e");
  }
}

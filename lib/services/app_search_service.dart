import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// Result types for search
enum SearchResultType { marsiya, noha, audio, profile }

// Model for search results
class SearchResult {
  final String id;
  final String title;
  final String? subtitle;
  final SearchResultType type;
  final String? imageUrl;
  final Map<String, dynamic> data;

  SearchResult({
    required this.id,
    required this.title,
    this.subtitle,
    required this.type,
    this.imageUrl,
    required this.data,
  });
}

class AppSearchService {
  static const _baseUrl = 'https://marsiyaapp.site/api';
  static const _apiKey = 'MOHAMMADASKERYMALIKFROMNOWLARI';

  // ─── Main entry ────────────────────────────────────────────────────────────
  /// Searches across marsiya texts, noha texts, audio tracks and artist profiles.
  /// [query] is matched as a case-insensitive substring so "ya" finds "marsiya".
  static Future<List<SearchResult>> searchAll(String query) async {
    if (query.trim().isEmpty) return [];

    final q = query.toLowerCase().trim();

    final results = await Future.wait([
      _searchMarsiya(q),
      _searchNoha(q),
      _searchProfiles(q),
    ]);

    return results.expand((x) => x).toList();
  }

  // ─── Marsiya search ────────────────────────────────────────────────────────
  static Future<List<SearchResult>> _searchMarsiya(String q) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/get_marsiya.php?api_key=$_apiKey',
      );
      final res = await http.get(url).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return [];

      final json = jsonDecode(res.body);
      final items = (json['data'] as List? ?? []);

      return items
          .where((item) {
            final title   = (item['title']   ?? '').toString().toLowerCase();
            final author  = (item['author']  ?? '').toString().toLowerCase();
            final content = (item['content'] ?? '').toString().toLowerCase();
            return title.contains(q) || author.contains(q) || content.contains(q);
          })
          .map((item) => SearchResult(
                id: item['id']?.toString() ?? '',
                title: item['title'] ?? 'Unknown Marsiya',
                subtitle: item['author'] != null ? 'By ${item['author']}' : null,
                type: SearchResultType.marsiya,
                imageUrl: item['image_url'],
                data: Map<String, dynamic>.from(item),
              ))
          .take(20)
          .toList();
    } catch (e) {
      debugPrint('Marsiya search error: $e');
      return [];
    }
  }

  // ─── Noha search ──────────────────────────────────────────────────────────
  static Future<List<SearchResult>> _searchNoha(String q) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/get_noha.php?api_key=$_apiKey',
      );
      final res = await http.get(url).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return [];

      final json = jsonDecode(res.body);
      final items = (json['data'] as List? ?? []);

      return items
          .where((item) {
            final title  = (item['title']  ?? '').toString().toLowerCase();
            final artist = (item['artist'] ?? '').toString().toLowerCase();
            return title.contains(q) || artist.contains(q);
          })
          .map((item) => SearchResult(
                id: item['id']?.toString() ?? '',
                title: item['title'] ?? 'Unknown Noha',
                subtitle: item['artist'] != null ? 'By ${item['artist']}' : null,
                type: SearchResultType.noha,
                imageUrl: item['image_url'],
                data: Map<String, dynamic>.from(item),
              ))
          .take(20)
          .toList();
    } catch (e) {
      debugPrint('Noha search error: $e');
      return [];
    }
  }

  // ─── Profile search ────────────────────────────────────────────────────────
  static Future<List<SearchResult>> _searchProfiles(String q) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/get_profiles.php?api_key=$_apiKey',
      );
      final res = await http.get(url).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return [];

      final json = jsonDecode(res.body);
      final items = (json['data'] as List? ?? []);

      return items
          .where((item) {
            final name     = (item['name']     ?? '').toString().toLowerCase();
            final category = (item['category'] ?? '').toString().toLowerCase();
            final location = (item['location'] ?? '').toString().toLowerCase();
            return name.contains(q) || category.contains(q) || location.contains(q);
          })
          .map((item) => SearchResult(
                id: item['id']?.toString() ?? '',
                title: item['name'] ?? 'Unknown Artist',
                subtitle: item['category'],
                type: SearchResultType.profile,
                imageUrl: item['profile_image_url'],
                data: Map<String, dynamic>.from(item),
              ))
          .take(15)
          .toList();
    } catch (e) {
      debugPrint('Profile search error: $e');
      return [];
    }
  }

  // ─── Navigation helper ────────────────────────────────────────────────────
  static void navigateToResult(BuildContext context, SearchResult result) {
    switch (result.type) {
      case SearchResultType.marsiya:
        Navigator.pushNamed(
          context,
          '/full_marsiya_screen',
          arguments: {'id': result.id, 'title': result.title},
        );
        break;
      case SearchResultType.noha:
        Navigator.pushNamed(
          context,
          '/full_noha_screen',
          arguments: {'id': result.id, 'title': result.title},
        );
        break;
      case SearchResultType.audio:
        final contentType = result.data['contentType'] ?? 'noha';
        Navigator.pushNamed(
          context,
          contentType == 'marsiya'
              ? '/marsiya_audio_screen'
              : '/noha_audio_screen',
          arguments: {'id': result.id, 'title': result.title},
        );
        break;
      case SearchResultType.profile:
        Navigator.pushNamed(
          context,
          '/view_profile_screen',
          arguments: {'id': result.id},
        );
        break;
    }
  }
}

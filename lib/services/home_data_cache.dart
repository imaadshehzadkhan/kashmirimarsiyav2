import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Singleton cache — filled by the splash screen, read by HomeScreen on init.
/// Stores raw JSON maps so each screen can deserialise into its own model types.
class HomeDataCache {
  HomeDataCache._();
  static final HomeDataCache instance = HomeDataCache._();

  bool isReady = false;

  /// Raw poster objects: [{poster_name, poster_url}, ...]
  List<Map<String, dynamic>> postersRaw = [];

  /// Raw paid-promotion objects: [{image_url, link_url, ...}, ...]
  List<Map<String, dynamic>> adsRaw = [];

  /// Raw profile objects grouped by category key
  Map<String, List<Map<String, dynamic>>> profilesByCategory = {
    'Zakir': [],
    'Noha Khan': [],
    'Both': [],
  };

  /// Raw marsiya objects
  List<Map<String, dynamic>> marsiyaRecommendationsRaw = [];

  static const _base   = 'https://marsiyaapp.site/api';
  static const _apiKey = 'MOHAMMADASKERYMALIKFROMNOWLARI';

  /// Called from the splash screen — runs all fetches in parallel.
  Future<void> preload() async {
    if (isReady) return;
    try {
      await Future.wait([
        _fetchPosters(),
        _fetchAds(),
        _fetchProfiles(),
        _fetchMarsiya(),
      ]);
    } catch (e) {
      debugPrint('[HomeDataCache] preload error: $e');
    }
    isReady = true;
  }

  /// Force-refresh (called from pull-to-refresh in HomeScreen).
  Future<void> refresh() async {
    isReady = false;
    await preload();
  }

  // ── Fetchers ──────────────────────────────────────────────────────────────

  Future<void> _fetchPosters() async {
    try {
      final res = await http
          .get(Uri.parse('$_base/get_posters.php?api_key=$_apiKey'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body);
        if (j['status'] == 'success') {
          postersRaw = List<Map<String, dynamic>>.from(j['data'] as List);
        }
      }
    } catch (e) {
      debugPrint('[HomeDataCache] posters: $e');
    }
  }

  Future<void> _fetchAds() async {
    try {
      final res = await http
          .get(Uri.parse('$_base/get_paid_promotions.php?api_key=$_apiKey'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body);
        if (j['status'] == 'success') {
          adsRaw = List<Map<String, dynamic>>.from(j['data'] as List);
        }
      }
    } catch (e) {
      debugPrint('[HomeDataCache] ads: $e');
    }
  }

  Future<void> _fetchProfiles() async {
    try {
      // Use the working dedicated endpoints, NOT get_profiles.php (returns HTML)
      final zakirRes = await http
          .get(Uri.parse(
              '$_base/get_recommended_zakir.php?api_key=$_apiKey&limit=15'))
          .timeout(const Duration(seconds: 10));

      final nohaRes = await http
          .get(Uri.parse(
              '$_base/get_recommended_noha_khan.php?api_key=$_apiKey&limit=15'))
          .timeout(const Duration(seconds: 10));

      final grouped = <String, List<Map<String, dynamic>>>{
        'Zakir': [],
        'Noha Khan': [],
        'Both': [],
      };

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
      profilesByCategory = grouped;
    } catch (e) {
      debugPrint('[HomeDataCache] profiles: $e');
    }
  }

  Future<void> _fetchMarsiya() async {
    try {
      final res = await http
          .get(Uri.parse('$_base/get_marsiya.php?api_key=$_apiKey'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body);
        if (j['status'] == 'success') {
          marsiyaRecommendationsRaw =
              List<Map<String, dynamic>>.from((j['data'] as List).take(20));
        }
      }
    } catch (e) {
      debugPrint('[HomeDataCache] marsiya: $e');
    }
  }
}

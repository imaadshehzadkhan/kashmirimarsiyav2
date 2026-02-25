import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'dart:ui' as ui;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconly/iconly.dart';
import 'full_noha_audio_play.dart';
import 'dart:typed_data';
import '../widgets/persistent_mini_player.dart';
import '../utilities/safe_scroll_controller.dart';

// Import your bottom navigation targets (if not already imported)
import 'home_screen.dart';
import 'marsiya_screen.dart';

const Color accentTeal = Color(0xFF0B3D2E);
const Color backgroundColor = Color(0xFFF2F7F7);

class NohaAudioScreen extends StatefulWidget {
  const NohaAudioScreen({super.key});

  @override
  State<NohaAudioScreen> createState() => _NohaAudioScreenState();
}

class _NohaAudioScreenState extends State<NohaAudioScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late ScrollController _scrollController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isSearchFocused = false;

  // Animation controller for search bar
  late AnimationController _searchAnimationController;
  late Animation<double> _searchBarWidthAnimation;
  final FocusNode _searchFocusNode = FocusNode();

  // List to hold the noha audio data from the API.
  List<Map<String, dynamic>> _nohaList = [];

  // Filtered list cache to avoid recalculating on every build
  List<Map<String, dynamic>>? _cachedFilteredList;

  // Cache for fetched author names.
  final Map<String, String> _authorCache = {};

  // Pagination variables.
  final int _itemsPerPage = 20;
  int _currentPage = 1;
  bool _hasMoreData = true;

  // Global playlist and current track index.
  List<Map<String, dynamic>> _globalPlaylist = [];
  int _globalCurrentIndex = -1;

  // Custom cache manager for audio meta data
  final _cacheManager = DefaultCacheManager();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this)..addListener(() {
      _refreshDataForTab();
    });
    _scrollController = ScrollController();
    _scrollController.addListener(_scrollListener);

    // Initialize search animation controller
    _searchAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _searchBarWidthAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(
        parent: _searchAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    _searchFocusNode.addListener(() {
      if (_searchFocusNode.hasFocus) {
        _searchAnimationController.forward();
        setState(() {
          _isSearchFocused = true;
        });
      } else {
        if (_searchQuery.isEmpty) {
          _searchAnimationController.reverse();
          setState(() {
            _isSearchFocused = false;
          });
        }
      }
    });

    fetchNoha();
  }

  void _refreshDataForTab() {
    setState(() {
      _cachedFilteredList = null;
      _sortByCurrentTab();
    });
  }

  void _scrollListener() {
    // Use the safe scroll controller to check if we need to load more content
    if (SafeScrollController.isAtEnd(_scrollController) &&
        !_isLoadingMore &&
        _hasMoreData) {
      _loadMoreData();
    }
  }

  Future<void> _loadMoreData() async {
    if (_isLoadingMore || !_hasMoreData) return;

    setState(() {
      _isLoadingMore = true;
    });

    _currentPage++;
    await fetchNoha(page: _currentPage, isLoadMore: true);

    setState(() {
      _isLoadingMore = false;
    });
  }

  void _sortByCurrentTab() {
    if (_nohaList.isEmpty) return;

    switch (_tabController.index) {
      case 0: // All - no specific sorting
        break;
      case 1: // Recent
        _nohaList.sort((a, b) {
          final dateA =
              DateTime.tryParse(a['uploaded_date'] ?? '') ?? DateTime(1970);
          final dateB =
              DateTime.tryParse(b['uploaded_date'] ?? '') ?? DateTime(1970);
          return dateB.compareTo(dateA);
        });
        break;
      case 2: // Popular
        _nohaList.sort((a, b) {
          final viewsA = int.tryParse(a['views']?.toString() ?? '0') ?? 0;
          final viewsB = int.tryParse(b['views']?.toString() ?? '0') ?? 0;
          return viewsB.compareTo(viewsA);
        });
        break;
    }
  }

  Future<void> fetchNoha({int page = 1, bool isLoadMore = false}) async {
    if (!isLoadMore) {
      setState(() {
        _isLoading = true;
        _cachedFilteredList = null;
      });
    }

    // Using the Noha API endpoint
    final url =
        "https://algodream.in/admin/api/get_noha.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&page=${page.toString()}&limit=${_itemsPerPage.toString()}";

    try {
      // Try to get from cache first
      final cacheKey = 'noha_page_$page';
      final cachedData = await _cacheManager.getSingleFile(url);

      String responseBody;

      if (cachedData.existsSync() && !isLoadMore) {
        responseBody = await cachedData.readAsString();
      } else {
        final response = await http.get(Uri.parse(url));
        if (response.statusCode != 200) {
          throw Exception('Failed to load data');
        }
        responseBody = response.body;

        // Save to cache
        await _cacheManager.putFile(
          url,
          Uint8List.fromList(responseBody.codeUnits),
          key: cacheKey,
          maxAge: const Duration(hours: 2),
        );
      }

      final jsonData = json.decode(responseBody);

      if (jsonData['status'] == 'success') {
        final newData = List<Map<String, dynamic>>.from(jsonData['data']);

        setState(() {
          if (isLoadMore) {
            _nohaList.addAll(newData);
          } else {
            _nohaList = newData;
          }

          _hasMoreData = newData.length == _itemsPerPage;
          _isLoading = false;
          _cachedFilteredList = null;

          // Sort according to current tab
          _sortByCurrentTab();
        });

        // Batch fetch author details
        _prefetchAuthorDetails(newData);
      } else {
        setState(() {
          _isLoading = false;
          _hasMoreData = false;
        });
      }
    } catch (e) {
      print('Error fetching noha: $e');
      setState(() {
        _isLoading = false;
        _hasMoreData = false;
      });
    }
  }

  // Batch fetch author details for performance
  Future<void> _prefetchAuthorDetails(List<Map<String, dynamic>> items) async {
    // Collect unique author IDs that need to be fetched
    final Set<String> authorIdsToFetch = {};

    for (var item in items) {
      if (item['author_id'].toString() == "1" &&
          (item['manual_author'] == null ||
              item['manual_author'].toString().isEmpty)) {
        if (!_authorCache.containsKey("1")) {
          authorIdsToFetch.add("1");
        }
      }
    }

    // Batch fetch authors
    if (authorIdsToFetch.isNotEmpty) {
      for (final authorId in authorIdsToFetch) {
        await fetchAuthor(authorId);
      }
    }
  }

  Future<void> fetchAuthor(String authorId) async {
    final url =
        "https://algodream.in/admin/api/get_author.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&author_id=$authorId";

    try {
      // Check cache first
      final cacheKey = 'author_$authorId';
      final fileInfo = await _cacheManager.getFileFromCache(cacheKey);

      if (fileInfo != null) {
        final cachedData = await fileInfo.file.readAsString();
        final jsonData = json.decode(cachedData);
        if (jsonData['status'] == 'success') {
          setState(() {
            _authorCache[authorId] = jsonData['data']['name'];
          });
          return;
        }
      }

      // If not in cache, fetch from network
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        if (jsonData['status'] == 'success') {
          // Cache the result
          await _cacheManager.putFile(
            url,
            Uint8List.fromList(response.body.codeUnits),
            key: cacheKey,
            maxAge: const Duration(days: 7), // Authors change rarely
          );

          setState(() {
            _authorCache[authorId] = jsonData['data']['name'];
          });
        }
      }
    } catch (e) {
      print('Error fetching author: $e');
    }
  }

  List<Map<String, dynamic>> get filteredNohaList {
    // Return cached result if available and search query hasn't changed
    if (_cachedFilteredList != null) return _cachedFilteredList!;

    List<Map<String, dynamic>> list = _nohaList;
    if (_searchQuery.isNotEmpty) {
      list =
          list.where((item) {
            final title = item['title']?.toString().toLowerCase() ?? "";
            final manualAuthor =
                item['manual_author']?.toString().toLowerCase() ?? "";
            final authorName =
                item['author_name']?.toString().toLowerCase() ?? "";
            return title.contains(_searchQuery.toLowerCase()) ||
                manualAuthor.contains(_searchQuery.toLowerCase()) ||
                authorName.contains(_searchQuery.toLowerCase());
          }).toList();
    }

    // Cache the result
    _cachedFilteredList = list;
    return list;
  }

  String formatUploadedDate(String dateStr) {
    try {
      DateTime dt = DateTime.parse(dateStr);
      return DateFormat("MMM d, yyyy 'at' hh:mm a", 'en_US').format(dt);
    } catch (e) {
      return dateStr;
    }
  }

  // When an item is tapped, set the global playlist and current index,
  // then navigate to the full player with autoPlay enabled.
  void _onItemTap(Map<String, dynamic> item) {
    // Stop any playing marsiya before playing noha
    coordPlayerPlayback(true);

    _globalPlaylist = filteredNohaList;
    _globalCurrentIndex = _globalPlaylist.indexOf(item);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (context) => FullNohaAudioPlay(
              nohaId: item['id'].toString(),
              autoPlay: true,
            ),
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _searchAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> displayedList = filteredNohaList;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(context),
            _buildSearchBar(),
            _buildTabs(),
            Expanded(
              child:
                  _isLoading
                      ? _buildShimmerLoading()
                      : RefreshIndicator(
                        onRefresh: () async {
                          _currentPage = 1;
                          _hasMoreData = true;
                          await fetchNoha();
                        },
                        color: accentTeal,
                        backgroundColor: Colors.white,
                        strokeWidth: 3,
                        child:
                            displayedList.isEmpty
                                ? _buildEmptyState()
                                : _buildNohaList(displayedList),
                      ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return AnimationLimiter(
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 6,
        itemBuilder: (context, index) {
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 500),
            child: SlideAnimation(
              verticalOffset: 50.0,
              child: FadeInAnimation(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  height: 100,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.teal.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(IconlyBold.voice, size: 80, color: Colors.teal.shade300),
          const SizedBox(height: 16),
          Text(
            _searchQuery.isEmpty
                ? "No noha audio available"
                : "No results found for \"$_searchQuery\"",
            style: GoogleFonts.nunitoSans(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.teal.shade700,
            ),
          ),
          const SizedBox(height: 8),
          if (_searchQuery.isNotEmpty)
            TextButton.icon(
              icon: Icon(IconlyBold.close_square, color: Colors.teal.shade600),
              label: Text(
                "Clear search",
                style: GoogleFonts.nunitoSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.teal.shade600,
                ),
              ),
              onPressed: () {
                setState(() {
                  _searchController.clear();
                  _searchQuery = '';
                  _cachedFilteredList = null;
                });
              },
              style: TextButton.styleFrom(
                backgroundColor: Colors.teal.withOpacity(0.1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNohaList(List<Map<String, dynamic>> displayedList) {
    return AnimationLimiter(
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        itemCount:
            displayedList.length +
            (_hasMoreData && _searchQuery.isEmpty ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == displayedList.length && _searchQuery.isEmpty) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: CircularProgressIndicator(color: accentTeal),
              ),
            );
          }

          final item = displayedList[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 500),
            child: SlideAnimation(
              verticalOffset: 50.0,
              child: FadeInAnimation(child: _buildNohaItem(item)),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              icon: const Icon(
                IconlyLight.arrow_left_2,
                color: accentTeal,
                size: 18,
              ),
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'نوحہ آڈیو',
                  style: GoogleFonts.notoNastaliqUrdu(
                    color: accentTeal,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    height: 1.8,
                  ),
                  textDirection: ui.TextDirection.rtl,
                ),
                Text(
                  'Noha Audio Collection',
                  style: GoogleFonts.poppins(
                    color: accentTeal.withOpacity(0.7),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          _buildFavoriteButton(),
        ],
      ),
    );
  }

  Widget _buildFavoriteButton() {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: const Icon(IconlyLight.heart, color: accentTeal, size: 16),
    );
  }

  Widget _buildSearchBar() {
    return AnimatedBuilder(
      animation: _searchAnimationController,
      builder: (context, child) {
        return Container(
          height: 40,
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
                _cachedFilteredList = null;
              });
            },
            style: GoogleFonts.poppins(
              color: Colors.grey.shade800,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: 'Search noha, author...',
              hintStyle: GoogleFonts.poppins(
                color: Colors.grey.shade400,
                fontSize: 12,
              ),
              prefixIcon: Icon(
                IconlyLight.search,
                color: accentTeal.withOpacity(0.6),
                size: 18,
              ),
              suffixIcon:
                  _searchQuery.isNotEmpty
                      ? IconButton(
                        icon: Icon(
                          Icons.clear,
                          color: Colors.grey.shade400,
                          size: 16,
                        ),
                        onPressed: () {
                          setState(() {
                            _searchController.clear();
                            _searchQuery = '';
                            _cachedFilteredList = null;
                            _searchFocusNode.unfocus();
                          });
                        },
                      )
                      : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: accentTeal.withOpacity(0.3), width: 1.5),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTabs() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      height: 34,
      child: Row(
        children: [
          _buildPillTab(0, 'All', IconlyLight.document),
          const SizedBox(width: 6),
          _buildPillTab(1, 'Recent', IconlyLight.time_circle),
          const SizedBox(width: 6),
          _buildPillTab(2, 'Popular', IconlyLight.star),
        ],
      ),
    );
  }

  Widget _buildPillTab(int index, String title, IconData icon) {
    final isActive = _tabController.index == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          _tabController.animateTo(index);
          setState(() {});
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 34,
          decoration: BoxDecoration(
            color: isActive ? accentTeal : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive ? accentTeal : Colors.grey.shade300,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 13, color: isActive ? Colors.white : Colors.grey.shade600),
              const SizedBox(width: 4),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  color: isActive ? Colors.white : Colors.grey.shade600,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNohaItem(Map<String, dynamic> item) {
    String displayAuthor = "";
    if (item['manual_author'] != null && item['manual_author'].toString().isNotEmpty) {
      displayAuthor = item['manual_author'];
    } else if (item['author_id'] != null && item['author_id'].toString() == "1") {
      displayAuthor = _authorCache["1"] ?? "Loading...";
    } else {
      displayAuthor = item['author_name'] ?? "Unknown";
    }

    String uploadedDate = item['uploaded_date'] ?? "";
    String formattedDate = formatUploadedDate(uploadedDate);
    String duration = item['duration'] ?? "";
    String views = item['views']?.toString() ?? "";

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () => _onItemTap(item),
            borderRadius: BorderRadius.circular(14),
            splashColor: accentTeal.withOpacity(0.08),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Hero(
                    tag: 'play_${item['id'].toString()}',
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0B3D2E), Color(0xFF0A5C3C)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: Icon(IconlyLight.play, color: Colors.white, size: 18),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['title'] ?? '',
                          style: GoogleFonts.notoNastaliqUrdu(
                            color: const Color(0xFF2D3A3A),
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            height: 1.7,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          textDirection: ui.TextDirection.rtl,
                          textAlign: TextAlign.right,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(IconlyLight.profile, size: 10, color: accentTeal.withOpacity(0.7)),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                displayAuthor,
                                style: GoogleFonts.poppins(
                                  color: accentTeal.withOpacity(0.8),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            _buildDetailChip(IconlyLight.time_circle, duration.isEmpty ? "--:--" : duration, accentTeal),
                            const SizedBox(width: 6),
                            _buildDetailChip(IconlyLight.show, "$views", accentTeal),
                            const SizedBox(width: 6),
                            _buildDetailChip(IconlyLight.calendar, formattedDate.split(" at")[0], accentTeal),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailChip(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 10, color: color.withOpacity(0.5)),
        const SizedBox(width: 2),
        Text(
          text,
          style: GoogleFonts.poppins(
            color: color.withOpacity(0.6),
            fontSize: 9,
            fontWeight: FontWeight.w500,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

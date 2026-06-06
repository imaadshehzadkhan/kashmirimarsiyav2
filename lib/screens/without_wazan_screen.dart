import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'dart:ui' as ui;
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconly/iconly.dart';
import 'full_marsiya_audio_play.dart';

const Color _accentGreen = Color(0xFF1A7A4A);
const Color _bgColor = Color(0xFFF2F7F7);

class WithoutWazanScreen extends StatefulWidget {
  const WithoutWazanScreen({super.key});

  @override
  State<WithoutWazanScreen> createState() => _WithoutWazanScreenState();
}

class _WithoutWazanScreenState extends State<WithoutWazanScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late ScrollController _scrollController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  final FocusNode _searchFocusNode = FocusNode();

  List<Map<String, dynamic>> _audioList = [];
  List<Map<String, dynamic>>? _cachedFilteredList;

  static const String _apiUrl =
      'https://marsiyaapp.site/api/get_without_wazan_audio.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(() {
        setState(() {
          _cachedFilteredList = null;
        });
      });
    _scrollController = ScrollController();
    fetchAudio();
  }

  Future<void> fetchAudio() async {
    setState(() {
      _isLoading = true;
      _cachedFilteredList = null;
    });
    try {
      final response = await http.get(Uri.parse(_apiUrl));
      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        if (jsonData['status'] == 'success') {
          setState(() {
            _audioList = List<Map<String, dynamic>>.from(jsonData['data']);
            _isLoading = false;
          });
        } else {
          setState(() => _isLoading = false);
        }
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint('Error fetching without_wazan audio: $e');
      setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get filteredList {
    if (_cachedFilteredList != null) return _cachedFilteredList!;
    List<Map<String, dynamic>> list = _audioList;
    if (_searchQuery.isNotEmpty) {
      list = list.where((item) {
        final title = item['title']?.toString().toLowerCase() ?? '';
        final author = item['manual_author']?.toString().toLowerCase() ?? '';
        final authorName = item['author_name']?.toString().toLowerCase() ?? '';
        return title.contains(_searchQuery.toLowerCase()) ||
            author.contains(_searchQuery.toLowerCase()) ||
            authorName.contains(_searchQuery.toLowerCase());
      }).toList();
    }
    _cachedFilteredList = list;
    return list;
  }

  List<Map<String, dynamic>> get recentList {
    final list = List<Map<String, dynamic>>.from(filteredList);
    list.sort((a, b) {
      final dateA = DateTime.tryParse(a['uploaded_date'] ?? '') ?? DateTime(1970);
      final dateB = DateTime.tryParse(b['uploaded_date'] ?? '') ?? DateTime(1970);
      return dateB.compareTo(dateA);
    });
    return list;
  }

  String _formatDate(String dateStr) {
    try {
      final dt = DateTime.parse(dateStr);
      return DateFormat("MMM d, yyyy", 'en_US').format(dt);
    } catch (_) {
      return dateStr;
    }
  }

  String _getAuthor(Map<String, dynamic> item) {
    final manual = item['manual_author']?.toString() ?? '';
    if (manual.isNotEmpty) return manual;
    final name = item['author_name']?.toString() ?? '';
    if (name.isNotEmpty) return name;
    return 'Unknown';
  }

  void _onItemTap(Map<String, dynamic> item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FullMarsiyaAudioPlay(
          audioId: item['id'].toString(),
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(),
            _buildSearchBar(),
            _buildTabs(),
            Expanded(
              child: _isLoading
                  ? _buildShimmer()
                  : RefreshIndicator(
                      onRefresh: fetchAudio,
                      color: _accentGreen,
                      backgroundColor: Colors.white,
                      strokeWidth: 3,
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildList(filteredList),
                          _buildList(recentList),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  Widget _buildAppBar() {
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
              icon: const Icon(IconlyLight.arrow_left_2, color: _accentGreen, size: 18),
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
                  'رَوانی',
                  style: GoogleFonts.notoNastaliqUrdu(
                    color: _accentGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    height: 1.8,
                  ),
                  textDirection: ui.TextDirection.rtl,
                ),
                Text(
                  'Without Wazan Audio',
                  style: GoogleFonts.poppins(
                    color: _accentGreen.withOpacity(0.7),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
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
        style: GoogleFonts.poppins(color: Colors.grey.shade800, fontSize: 12),
        decoration: InputDecoration(
          hintText: 'Search title, author...',
          hintStyle: GoogleFonts.poppins(color: Colors.grey.shade400, fontSize: 12),
          prefixIcon: Icon(IconlyLight.search, color: _accentGreen.withOpacity(0.6), size: 18),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.clear, color: Colors.grey.shade400, size: 16),
                  onPressed: () {
                    setState(() {
                      _searchController.clear();
                      _searchQuery = '';
                      _cachedFilteredList = null;
                    });
                  },
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: _accentGreen.withOpacity(0.3), width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildTabs() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      height: 34,
      child: Row(
        children: [
          _buildPillTab(0, 'All', Icons.music_note_rounded),
          const SizedBox(width: 6),
          _buildPillTab(1, 'Recent', IconlyLight.time_circle),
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
            color: isActive ? _accentGreen : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive ? _accentGreen : Colors.grey.shade300,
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

  Widget _buildList(List<Map<String, dynamic>> list) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(IconlyBold.voice, size: 80, color: _accentGreen.withOpacity(0.3)),
            const SizedBox(height: 16),
            Text(
              _searchQuery.isEmpty ? 'No audio available' : 'No results for "$_searchQuery"',
              style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }
    return AnimationLimiter(
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        itemCount: list.length,
        itemBuilder: (context, index) {
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 500),
            child: SlideAnimation(
              verticalOffset: 50.0,
              child: FadeInAnimation(child: _buildAudioItem(list[index])),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAudioItem(Map<String, dynamic> item) {
    final title = item['title']?.toString() ?? 'Untitled';
    final author = _getAuthor(item);
    final duration = item['duration']?.toString() ?? '';
    final views = item['views']?.toString() ?? '0';
    final date = _formatDate(item['uploaded_date'] ?? '');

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
            splashColor: _accentGreen.withOpacity(0.08),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  // Play icon
                  Hero(
                    tag: 'ww_play_${item['id'].toString()}',
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF1A7A4A), Color(0xFF0B3D2E)],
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
                  // Content
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title
                        Text(
                          title,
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
                        // Author
                        Row(
                          children: [
                            Icon(IconlyLight.profile, size: 10, color: _accentGreen.withOpacity(0.7)),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                author,
                                style: GoogleFonts.poppins(
                                  color: _accentGreen.withOpacity(0.8),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        // Details row
                        Row(
                          children: [
                            _buildChip(IconlyLight.time_circle, duration.isEmpty ? '--:--' : duration),
                            const SizedBox(width: 6),
                            _buildChip(IconlyLight.show, views),
                            const SizedBox(width: 6),
                            _buildChip(IconlyLight.calendar, date),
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

  Widget _buildChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 10, color: _accentGreen.withOpacity(0.5)),
        const SizedBox(width: 2),
        Text(
          text,
          style: GoogleFonts.poppins(
            color: _accentGreen.withOpacity(0.6),
            fontSize: 9,
            fontWeight: FontWeight.w500,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildShimmer() {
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
                  margin: const EdgeInsets.only(bottom: 8),
                  height: 80,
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
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

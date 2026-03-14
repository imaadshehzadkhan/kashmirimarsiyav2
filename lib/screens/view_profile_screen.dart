import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/artist_item.dart';
import 'full_marsiya_audio_play.dart';
import 'full_noha_audio_play.dart';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:iconly/iconly.dart';
import '../services/view_tracking_service.dart';

class ViewProfileScreen extends StatefulWidget {
  final String profileId;

  const ViewProfileScreen({super.key, required this.profileId});

  @override
  State<ViewProfileScreen> createState() => _ViewProfileScreenState();
}

class _ViewProfileScreenState extends State<ViewProfileScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  ArtistItem? _profile;
  List<dynamic> _marsiya = [];
  List<dynamic> _noha = [];
  int _totalContentCount = 0;

  TabController? _tabController;

  // Dynamic tab configuration
  List<String> _availableTabs = [];
  bool _showMarsiyaTab = false;
  bool _showNohaTab = false;

  // Flag to track if profile view has been counted
  bool _viewCounted = false;

  // Colors
  static const Color _primary = Color(0xFF0B3D2E);
  static const Color _primaryLight = Color(0xFF15A06B);
  static const Color _bg = Color(0xFFF6F8F7);

  @override
  void initState() {
    super.initState();
    _fetchAuthorContent();
  }

  void _configureTabs() {
    final category = _profile?.category?.toLowerCase() ?? '';

    _availableTabs.clear();
    _showMarsiyaTab = false;
    _showNohaTab = false;

    if (category.contains('both')) {
      _availableTabs = ['Marsiya', 'Noha'];
      _showMarsiyaTab = true;
      _showNohaTab = true;
    } else if (category.contains('zakir')) {
      _availableTabs = ['Marsiya'];
      _showMarsiyaTab = true;
    } else if (category.contains('noha')) {
      _availableTabs = ['Noha'];
      _showNohaTab = true;
    } else {
      _availableTabs = ['Marsiya', 'Noha'];
      _showMarsiyaTab = true;
      _showNohaTab = true;
    }

    _tabController?.dispose();
    _tabController = TabController(length: _availableTabs.length, vsync: this);
    _tabController?.addListener(() {
      if (!(_tabController?.indexIsChanging ?? true)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Future<void> _fetchAuthorContent() async {
    try {
      setState(() => _isLoading = true);

      final url = Uri.parse(
        'https://marsiyaapp.site/api/get_author_content.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&author_id=${widget.profileId}',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body);

        if (jsonData['status'] == 'success') {
          final profileData = jsonData['data']['profile'];
          final marsiyaData = jsonData['data']['marsiya'] ?? [];
          final nohaData = jsonData['data']['noha'] ?? [];

          setState(() {
            _profile = ArtistItem.fromJson(profileData);
            _marsiya = marsiyaData;
            _noha = nohaData;
            _totalContentCount = marsiyaData.length + nohaData.length;
            _isLoading = false;
          });

          _configureTabs();

          if (_profile?.category?.toLowerCase().contains('noha') == true &&
              _noha.isNotEmpty) {
            _tabController?.animateTo(_showMarsiyaTab ? 1 : 0);
          }

          if (!_viewCounted) {
            _viewCounted = true;
            _trackProfileView();
          }
        } else {
          setState(() => _isLoading = false);
        }
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _trackProfileView() async {
    try {
      final result = await ViewTrackingService.incrementProfileView(
        widget.profileId,
      );
      if (result['success'] && mounted && _profile != null) {
        setState(() {
          _profile = ArtistItem(
            id: _profile!.id,
            name: _profile!.name,
            imageUrl: _profile!.imageUrl,
            profileImage: _profile!.profileImage,
            category: _profile!.category,
            description: _profile!.description,
            totalViews: result['views'],
          );
        });
      }
    } catch (e) {
      print('Error tracking profile view: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body:
          _isLoading
              ? _buildLoading()
              : _profile == null
              ? _buildError()
              : _buildProfile(),
    );
  }

  Widget _buildLoading() => const Center(
    child: CircularProgressIndicator(
      color: _primary,
      strokeWidth: 2.5,
    ),
  );

  Widget _buildError() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(IconlyLight.danger, size: 48, color: Colors.grey.shade400),
        const SizedBox(height: 16),
        Text(
          'Failed to load profile',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: _fetchAuthorContent,
          child: Text(
            'Try Again',
            style: GoogleFonts.poppins(
              color: _primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildProfile() {
    return Column(
      children: [
        // Top hero section
        _buildHeroSection(),
        // Tabs
        if (_tabController != null) _buildTabs(),
        // Content list
        Expanded(
          child: _tabController == null
              ? const SizedBox.shrink()
              : TabBarView(
                  controller: _tabController,
                  children: _buildTabViews(),
                ),
        ),
      ],
    );
  }

  Widget _buildHeroSection() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Back button
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    IconlyLight.arrow_left_2,
                    color: _primary,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Profile image & name
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Large Profile Image
                  Hero(
                    tag: 'profile_${_profile?.id}',
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _primary.withOpacity(0.15),
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _primary.withOpacity(0.12),
                            blurRadius: 16,
                            spreadRadius: 2,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: CachedNetworkImage(
                          imageUrl: _profile?.profileImage ?? '',
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: _bg,
                            child: const Center(
                              child: CircularProgressIndicator(
                                color: _primary,
                                strokeWidth: 2,
                              ),
                            ),
                          ),
                          errorWidget: (context, url, error) => Container(
                            color: _bg,
                            child: Icon(
                              IconlyLight.profile,
                              size: 40,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  // Name & category
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _profile?.name ?? '',
                          style: GoogleFonts.poppins(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1A1A2E),
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        // Category pill
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _primary.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _profile?.category ?? '',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // Stats row
              Row(
                children: _buildStatChips(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildStatChips() {
    List<Widget> chips = [];

    if (_showMarsiyaTab && _marsiya.isNotEmpty) {
      chips.add(_statChip(Icons.menu_book_rounded, '${_marsiya.length}', 'Marsiya'));
      chips.add(const SizedBox(width: 12));
    }
    if (_showNohaTab && _noha.isNotEmpty) {
      chips.add(_statChip(IconlyBold.voice, '${_noha.length}', 'Noha'));
      chips.add(const SizedBox(width: 12));
    }
    chips.add(
      _statChip(
        IconlyBold.show,
        '${_profile?.totalViews ?? 0}',
        'Views',
      ),
    );

    return chips;
  }

  Widget _statChip(IconData icon, String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: _bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: _primary),
                const SizedBox(width: 5),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1A1A2E),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabs() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: _bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: TabBar(
          controller: _tabController,
          indicator: BoxDecoration(
            color: _primary,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: _primary.withOpacity(0.2),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.grey.shade600,
          labelStyle: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
          tabs: _availableTabs.map((t) => Tab(text: t)).toList(),
        ),
      ),
    );
  }

  List<Widget> _buildTabViews() {
    List<Widget> views = [];
    for (String tabName in _availableTabs) {
      if (tabName == 'Marsiya') {
        views.add(_buildTrackList(_marsiya, true));
      } else {
        views.add(_buildTrackList(_noha, false));
      }
    }
    return views;
  }

  Widget _buildTrackList(List<dynamic> content, bool isMarsiya) {
    if (content.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isMarsiya ? Icons.menu_book_rounded : IconlyLight.voice,
              size: 48,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 12),
            Text(
              'No ${isMarsiya ? 'Marsiya' : 'Noha'} Available',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
      itemCount: content.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14, left: 4),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    color: _primary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  isMarsiya ? 'Marsiya Collection' : 'Noha Collection',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1A1A2E),
                  ),
                ),
              ],
            ),
          );
        }
        final item = content[index - 1];
        return _buildTrackItem(item, isMarsiya, index);
      },
    );
  }

  Widget _buildTrackItem(Map<String, dynamic> item, bool isMarsiya, int number) {
    final viewCount = item['views'] ?? 0;
    final formattedViews = _formatCount(viewCount);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: _primary.withOpacity(0.07),
          highlightColor: _primary.withOpacity(0.04),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => isMarsiya
                    ? FullMarsiyaAudioPlay(audioId: item['id'].toString())
                    : FullNohaAudioPlay(nohaId: item['id'].toString()),
              ),
            );
          },
          child: Container(
            height: 72,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFE8F0EC),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
              color: Colors.white,
            ),
            child: Row(
              children: [
                // Left green accent bar
                Container(
                  width: 4,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_primary, _primaryLight],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      bottomLeft: Radius.circular(16),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Track number
                SizedBox(
                  width: 22,
                  child: Text(
                    number.toString().padLeft(2, '0'),
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _primary.withOpacity(0.35),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(width: 10),
                // Artwork thumbnail
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: _primary.withOpacity(0.15),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: CachedNetworkImage(
                      imageUrl: item['image_url'] ??
                          item['imageUrl'] ??
                          _profile?.profileImage ??
                          'https://marsiyaapp.site/uploads/default_art.png',
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        color: _primary.withOpacity(0.06),
                        child: const Center(
                          child: CircularProgressIndicator(
                            color: _primary,
                            strokeWidth: 1.5,
                          ),
                        ),
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: _primary.withOpacity(0.08),
                        child: Icon(
                          isMarsiya ? Icons.menu_book_rounded : IconlyLight.voice,
                          size: 20,
                          color: _primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Title & views row
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        item['title'] ?? 'Untitled',
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1A1A2E),
                          height: 1.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _primary.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  IconlyBold.show,
                                  size: 10,
                                  color: _primary.withOpacity(0.7),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  formattedViews,
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: _primary.withOpacity(0.7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Play button
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => isMarsiya
                              ? FullMarsiyaAudioPlay(
                                  audioId: item['id'].toString(),
                                  autoPlay: true,
                                )
                              : FullNohaAudioPlay(
                                  nohaId: item['id'].toString(),
                                  autoPlay: true,
                                ),
                        ),
                      );
                    },
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_primary, _primaryLight],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: _primary.withOpacity(0.30),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatCount(dynamic count) {
    int n = 0;
    if (count is int) {
      n = count;
    } else if (count is String) {
      n = int.tryParse(count) ?? 0;
    }

    if (n >= 1000000) {
      return '${(n / 1000000).toStringAsFixed(1)}M';
    } else if (n >= 1000) {
      return '${(n / 1000).toStringAsFixed(1)}K';
    }
    return n.toString();
  }
}

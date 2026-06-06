import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/universal_image.dart';
import '../widgets/wavy_header_clipper.dart';
import '../widgets/ultra_beautiful_loading_animation.dart';
import '../models/poster_item.dart';
import '../models/artist_item.dart';
import '../models/popup_message.dart';
import '../models/paid_promotion.dart';
import '../widgets/beautiful_popup.dart';
import '../services/profile_service.dart';
import 'view_profile_screen.dart';
import 'marsiya_screen.dart';
import 'noha_screen.dart';
import 'zakir_screen.dart';
import 'noha_khan_screen.dart';
import 'events_screen.dart';
import 'about_us_screen.dart';
import 'contact_us_screen.dart';
import 'education_screen.dart';
import 'favourites_screen.dart';
import 'community_screen.dart';
import 'history_screen.dart';
import '../widgets/quick_actions_bar.dart';
import '../widgets/sponsored_ad_banner.dart';
import '../widgets/skeleton_loader.dart';
import '../services/home_data_cache.dart';
import 'all_profiles_screen.dart';
import 'all_zakirs_screen.dart';
import 'all_noha_khans_screen.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:iconly/iconly.dart';
import 'package:shimmer/shimmer.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'full_marsiya_audio_play.dart';
import 'full_noha_audio_play.dart';
import '../services/view_tracking_service.dart';
import 'search_screen.dart';
import 'auth/create_profile_screen.dart';
import 'auth/phone_input_screen.dart';
import 'auth/heritage_landing_screen.dart';
import 'artist_dashboard_screen.dart';
import 'main_navigation_screen.dart';
import '../widgets/video_banner_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  // Color scheme - dark green & white theme
  static const Color primaryColor = Color(0xFF0B3D2E); // Dark green (user's image color)
  static const Color secondaryColor = Color(0xFF0A5C3C); // Medium dark green
  static const Color accentColor = Color(0xFF1A7A4A); // Lighter green accent
  static const Color backgroundColor = Color(0xFFF8F9FA); // Lighter background
  static const Color textPrimaryColor = Color(0xFF212529); // Darker text
  static const Color textSecondaryColor = Color(0xFF6C757D); // Medium gray text
  static const Color cardColor = Colors.white;

  final PageController _pageController = PageController(viewportFraction: 0.92);
  int _currentPage = 0;
  Timer? _autoScrollTimer;

  final ScrollController _artistScrollController = ScrollController();
  Timer? _artistAutoScrollTimer;
  final int _currentArtistIndex = 0;

  // Prayer time variables removed — header now uses Spotify-style branding

  bool _isLoading = true;
  bool _isLoadingAds = true;
  bool _isLoadingProfiles = true;
  bool _isAdDismissed = false;
  bool _isRefreshing = false;

  // Updated poster and ad items
  final List<PosterItem> _posters = [];
  late List<AdBannerItem> _adItems = [];

  // Updated profile categories with proper capitalization
  Map<String, List<ArtistItem>> _profilesByCategory = {
    'Zakir': [],
    'Noha Khan': [],
    'Both': [],
  };

  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  final List<Map<String, dynamic>> features = [
    {'label': 'About Us', 'icon': Icons.info_outline},
    {'label': 'Education', 'icon': Icons.school},
    {'label': 'Community', 'icon': Icons.people},
  ];

  // Real data for Recommended Marsiya from API
  List<dynamic> _recommendedMarsiya = [];
  bool _isLoadingRecommendations = true;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // Header chip selection (0=All, 1=Marsiya, 2=Noha, 3=Zakirs, 4=Artists)
  int _selectedChipIndex = 0;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutQuint),
    );

    // Initialize data before the widget is displayed
    _preloadData();
  }

  // Preload data before the animation starts
  Future<void> _preloadData() async {
    // If splash screen already fetched everything, use it immediately — no skeleton!
    if (HomeDataCache.instance.isReady) {
      final cache = HomeDataCache.instance;
      setState(() {
        _posters
          ..clear()
          ..addAll(cache.postersRaw.map((p) => PosterItem(
                title: p['poster_name'] ?? '',
                imageUrl: p['poster_url'] ?? '',
              )))
          ..addAll(_dummyVideoBanners());
        _adItems = cache.adsRaw.map((a) => AdBannerItem(
              imageUrl: a['image_url'] ?? '',
              title: a['title'] ?? '',
              description: a['description'],
              onTap: () {
                final url = a['link_url'] ?? '';
                if (url.isNotEmpty) launchUrl(Uri.parse(url));
              },
            )).toList();
        _profilesByCategory = {
          for (final key in ['Zakir', 'Noha Khan', 'Both'])
            key: (cache.profilesByCategory[key] ?? [])
                .map((p) => ArtistItem.fromJson(p))
                .toList(),
        };
        _recommendedMarsiya      = cache.marsiyaRecommendationsRaw;
        _isLoading               = false;
        _isLoadingAds            = false;
        _isLoadingProfiles       = false;
        _isLoadingRecommendations = false;
      });
      _animController.forward();
      _startAutoScroll();
      _fetchPopupMessage(); // server popup only — no fallback
      return;
    }

    // Fallback: fetch on our own (e.g. cache miss on hot-restart in debug mode)
    _isLoading = true;
    _isLoadingAds = true;
    _isLoadingProfiles = true;

    try {
      await Future.wait([
        _fetchPosters(),
        _fetchPaidPromotions(),
        _fetchProfilesByCategory(),
        _fetchMarsiyaRecommendations(),
      ]);
    } catch (e) {
      debugPrint('Error preloading data: $e');
    }

    if (mounted) {
      _animController.forward();
      _startAutoScroll();
      _fetchPopupMessage();
      setState(() => _isLoading = false);
    }
  }

  void _startAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_posters.isEmpty || !mounted) return;
      _currentPage = (_currentPage + 1) % _posters.length;
      if (_pageController.hasClients && mounted) {
        _pageController.animateToPage(
          _currentPage,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  Future<void> _refreshData() async {
    setState(() => _isRefreshing = true);
    try {
      await HomeDataCache.instance.refresh();
      final cache = HomeDataCache.instance;
      if (mounted) {
        setState(() {
          _posters
            ..clear()
            ..addAll(cache.postersRaw.map((p) => PosterItem(
                  title: p['poster_name'] ?? '',
                  imageUrl: p['poster_url'] ?? '',
                )))
            ..addAll(_dummyVideoBanners());
          _adItems = cache.adsRaw.map((a) => AdBannerItem(
                imageUrl: a['image_url'] ?? '',
                title: a['title'] ?? '',
                description: a['description'],
                onTap: () {
                  final url = a['link_url'] ?? '';
                  if (url.isNotEmpty) launchUrl(Uri.parse(url));
                },
              )).toList();
          _profilesByCategory = {
            for (final key in ['Zakir', 'Noha Khan', 'Both'])
              key: (cache.profilesByCategory[key] ?? [])
                  .map((p) => ArtistItem.fromJson(p))
                  .toList(),
          };
          _recommendedMarsiya = cache.marsiyaRecommendationsRaw;
          _isRefreshing       = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isRefreshing = false);
    }
    return;
  }

  Future<void> _fetchPosters() async {
    try {
      final url = Uri.parse(
        'https://marsiyaapp.site/api/get_posters.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI',
      );
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body);
        if (jsonData['status'] == 'success') {
          final List<dynamic> postersData = jsonData['data'];
          final List<PosterItem> loadedPosters =
              postersData.map((p) {
                return PosterItem(
                  title: p['poster_name'] ?? '',
                  imageUrl: p['poster_url'] ?? '',
                );
              }).toList();
          setState(() {
            _posters.clear();
            _posters.addAll(loadedPosters);
            _posters.addAll(_dummyVideoBanners());
          });
          await _precachePosterImages();
        }
      } else {
        debugPrint('Failed to load posters: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching posters: $e');
    }
  }

  Future<void> _precachePosterImages() async {
    // Images are loaded lazily by CachedNetworkImage — no blocking precache
  }

  /// Dummy video banners shown in the Featured Content carousel.
  /// Replace videoUrl values with real API data once the API key is available.
  List<PosterItem> _dummyVideoBanners() {
    return [
      PosterItem(
        title: 'Kashmiri Marsiya Podcast — Ep. 1',
        imageUrl: '',
        isVideo: true,
        videoUrl:
            'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
      ),
      PosterItem(
        title: 'The Tradition of Marsiya — Ep. 2',
        imageUrl: '',
        isVideo: true,
        videoUrl:
            'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
      ),
    ];
  }

  // Fetch Marsiya Recommendations using ViewTrackingService
  Future<void> _fetchMarsiyaRecommendations() async {
    try {
      setState(() => _isLoadingRecommendations = true);

      final recommendations =
          await ViewTrackingService.getMarsiyaRecommendations();

      if (mounted) {
        setState(() {
          _recommendedMarsiya = recommendations;
          _isLoadingRecommendations = false;
        });

        print('✅ Fetched ${recommendations.length} marsiya recommendations');
      }
    } catch (e) {
      print('❌ Error fetching marsiya recommendations: $e');
      if (mounted) {
        setState(() => _isLoadingRecommendations = false);
      }
    }
  }

  // ── Popup helpers (server popup only — no fallback) ──────────────────────
  bool _popupShown = false;
  static const String _popupMessageKey = 'last_seen_popup_message';

  Future<bool> _hasPopupBeenShown(String message) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_popupMessageKey) == message;
  }

  Future<void> _markPopupAsShown(String message) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_popupMessageKey, message);
  }

  Future<void> _fetchPopupMessage() async {
    try {
      final url = Uri.parse(
        'https://marsiyaapp.site/api/get_popup_message.php',
      );

      // Mark that we're attempting to fetch the popup
      debugPrint('Attempting to fetch popup message from API');

      final response = await http.get(url);
      debugPrint('Popup message API response status: ${response.statusCode}');
      debugPrint('Popup message API response body: ${response.body}');

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body);
        debugPrint('Popup message parsed JSON: $jsonData');

        if (jsonData['status'] == 'success') {
          final messageData = jsonData['data'];
          debugPrint('Popup message data: $messageData');

          final popupMessage = PopupMessage.fromJson(messageData);
          debugPrint('Popup message should display: ${popupMessage.display}');
          debugPrint('Popup message content: ${popupMessage.message}');

          setState(() {});

          if (popupMessage.display) {
            debugPrint('Should show popup: true');
            // Check if this SPECIFIC popup has been shown before
            final hasBeenShown = await _hasPopupBeenShown(popupMessage.message);
            if (!hasBeenShown) {
              Future.delayed(const Duration(milliseconds: 800), () async {
                if (mounted) {
                  debugPrint('Showing API popup now');
                  _showBeautifulPopup(context, popupMessage.message);
                  _popupShown = true;
                  // Mark as shown permanently
                  await _markPopupAsShown(popupMessage.message);
                }
              });
            } else {
              debugPrint('API popup already shown before, skipping');
            }
          } else {
            debugPrint('Popup display flag is false, not showing popup');
          }
        } else {
          debugPrint(
            'Popup message API status not success: ${jsonData['status']}',
          );
        }
      } else {
        debugPrint('Failed to load popup message: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching popup message: $e');
    }
  }

  void _showBeautifulPopup(BuildContext context, String message) {
    showGeneralDialog(
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      context: context,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (ctx, animation, secondaryAnimation) => Container(),
      transitionBuilder: (ctx, animation, secondaryAnimation, child) {
        final curvedAnimation = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutQuad,
        );

        return ScaleTransition(
          scale: Tween<double>(begin: 0.8, end: 1.0).animate(curvedAnimation),
          child: FadeTransition(
            opacity: curvedAnimation,
            child: BeautifulPopup(
              message: message,
              onClose: () async {
                Navigator.of(ctx).pop();
                // Mark popup as shown when user closes it
                await _markPopupAsShown(message);
                _popupShown = true;
              },
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _pageController.dispose();
    _autoScrollTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    // Set the status bar to transparent with light icons
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light, // for Android
        statusBarBrightness: Brightness.dark, // for iOS
      ),
    );

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: backgroundColor,
      drawer: _buildBeautifulDrawer(),
      body:
          _isRefreshing
              ? Container(
                color: primaryColor,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
                        strokeWidth: 2.5,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Refreshing…',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              )
              : Stack(
                children: [
                  AnimatedBuilder(
                    animation: _animController,
                    builder: (context, child) {
                      return FadeTransition(
                        opacity: _fadeAnimation,
                        child: ScaleTransition(
                          scale: _scaleAnimation,
                          child: RefreshIndicator(
                            color: primaryColor,
                            backgroundColor: Colors.white,
                            onRefresh: _refreshData,
                            child:
                                _isLoading
                                    ? const SkeletonLoader()
                                    : CustomScrollView(
                                      physics: const BouncingScrollPhysics(),
                                      slivers: [
                                        // Header Section with combined prayer times and calendar
                                        SliverToBoxAdapter(
                                          child: _buildCustomHeader(),
                                        ),

                                        // Quick Actions - with enhanced UI
                                        SliverToBoxAdapter(
                                          child: AnimationConfiguration.staggeredList(
                                            position: 1,
                                            duration: const Duration(
                                              milliseconds: 700,
                                            ),
                                            child: SlideAnimation(
                                              verticalOffset: 30,
                                              child: FadeInAnimation(
                                                child:
                                                    _buildQuickAccessSection(),
                                              ),
                                            ),
                                          ),
                                        ),

                                        // Recommended Zakirs section with adjusted spacing
                                        SliverToBoxAdapter(
                                          child:
                                              AnimationConfiguration.staggeredList(
                                                position: 3,
                                                duration: const Duration(
                                                  milliseconds: 900,
                                                ),
                                                child: SlideAnimation(
                                                  verticalOffset: 50,
                                                  child: FadeInAnimation(
                                                    child:
                                                        _buildArtistsSection(),
                                                  ),
                                                ),
                                              ),
                                        ),

                                        // Content section
                                        SliverToBoxAdapter(
                                          child:
                                              AnimationConfiguration.staggeredList(
                                                position: 4,
                                                duration: const Duration(
                                                  milliseconds: 1000,
                                                ),
                                                child: SlideAnimation(
                                                  verticalOffset: 60,
                                                  child: FadeInAnimation(
                                                    child: _buildContentSection(
                                                      screenWidth,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                        ),

                                        // Footer section
                                        SliverToBoxAdapter(
                                          child:
                                              AnimationConfiguration.staggeredList(
                                                position: 5,
                                                duration: const Duration(
                                                  milliseconds: 1100,
                                                ),
                                                child: SlideAnimation(
                                                  verticalOffset: 70,
                                                  child: FadeInAnimation(
                                                    child: _buildFooter(),
                                                  ),
                                                ),
                                              ),
                                        ),
                                      ],
                                    ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
    );
  }

  Widget _buildBeautifulDrawer() {
    return Drawer(
      width: MediaQuery.of(context).size.width * 0.72,
      child: Container(
        decoration: const BoxDecoration(color: Colors.white),
        child: Column(
          children: [
            // Compact dark green header
            Container(
              width: double.infinity,
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 16,
                bottom: 16,
                left: 16,
                right: 16,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0B3D2E), Color(0xFF0A5C3C)],
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: Colors.white,
                    child: Image.asset(
                      'assets/images/logo.png',
                      height: 32,
                      width: 32,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kashmiri Marsiya',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                        Text(
                          'Elegies & Recitations',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            // Menu items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                children: [
                  _buildDrawerItem(
                    icon: IconlyLight.home,
                    title: 'Home',
                    onTap: () => Navigator.pop(context),
                  ),
                  _buildDrawerItem(
                    icon: Icons.menu_book_rounded,
                    title: 'Marsiya',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(
                        builder: (context) => const MarsiyaScreen(),
                      ));
                    },
                  ),
                  _buildDrawerItem(
                    icon: IconlyLight.play,
                    title: 'Noha',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(
                        builder: (context) => const NohaScreen(),
                      ));
                    },
                  ),
                  _buildDrawerItem(
                    icon: IconlyLight.user,
                    title: 'Zakirs',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(
                        builder: (context) => const AllZakirsScreen(),
                      ));
                    },
                  ),
                  _buildDrawerItem(
                    icon: IconlyLight.user_1,
                    title: 'Noha Khans',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(
                        builder: (context) => const AllNohaKhansScreen(),
                      ));
                    },
                  ),
                  Divider(height: 1, color: Colors.grey.shade100, indent: 16, endIndent: 16),
                  _buildDrawerItem(
                    icon: IconlyLight.info_circle,
                    title: 'About Us',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(
                        builder: (context) => const AboutUsScreen(),
                      ));
                    },
                  ),
                  _buildDrawerItem(
                    icon: IconlyLight.message,
                    title: 'Contact Us',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(
                        builder: (context) => const ContactUsScreen(),
                      ));
                    },
                  ),
                  // Auth-aware: Create Profile / My Dashboard
                  Consumer<AuthProvider>(
                    builder: (ctx, auth, _) {
                      final isVerified = auth.status == AuthStatus.verified;
                      if (isVerified) {
                        return _buildDrawerItem(
                          icon: Icons.dashboard_rounded,
                          title: 'My Dashboard',
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(context, MaterialPageRoute(
                              builder: (_) => const ArtistDashboardScreen(),
                            ));
                          },
                        );
                      } else {
                        return _buildDrawerItem(
                          icon: IconlyLight.profile,
                          title: 'Create Profile',
                          onTap: () {
                            Navigator.pop(context);
                            final mainNav = context.findAncestorStateOfType<MainNavigationScreenState>();
                            if (mainNav != null) {
                              mainNav.changeTab(3);
                            }
                          },
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            // Footer
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text(
                '© 2026 ADTS Technologies',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Colors.grey.shade400,
                  fontWeight: FontWeight.w400,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: primaryColor, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[800],
                ),
              ),
            ),
            Icon(Icons.chevron_right, color: Colors.grey.shade300, size: 18),
          ],
        ),
      ),
    );
  }

  // (Nav bar handled by MainNavigationScreen — removed duplicate here)

  // ─── Spotify-style header ────────────────────────────────────────────────
  Widget _buildCustomHeader() {
    const String greeting = 'اَلسَّلَامُ عَلَيْكُمْ';

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF021A0E), // Near-black deep forest green — very top
            Color(0xFF06291A), // Rich dark emerald
            Color(0xFF0B3D2E), // Signature dark green
            Color(0xFF0F5235), // Lighter emerald — bottom
          ],
          stops: [0.0, 0.3, 0.65, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ═══ Layer 1 : mosque skyline — rises from the bottom edge ═══
          Positioned(
            bottom: -35, // bleeds 35px below header so the base is hidden
            left: 0,
            right: 0,
            child: Opacity(
              opacity: 0.17,
              child: CustomPaint(
                size: const Size(double.infinity, 130),
                painter: _MosqueArchPainter(),
              ),
            ),
          ),

          // ═══ Layer 2 : large soft bokeh glow — top right ═══
          Positioned(
            top: -55,
            right: -55,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF2ECC71).withOpacity(0.22),
                    const Color(0xFF27AE60).withOpacity(0.08),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),

          // ═══ Layer 3 : small bokeh glow — bottom left ═══
          Positioned(
            bottom: 30,
            left: -30,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF1ABC9C).withOpacity(0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // ═══ Layer 4 : tiny accent star dots ═══
          Positioned(
            top: 60,
            left: 30,
            child: Opacity(
              opacity: 0.25,
              child: Column(
                children: List.generate(
                  3,
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: List.generate(
                        4,
                        (c) => Container(
                          margin: const EdgeInsets.only(right: 10),
                          width: 2.5,
                          height: 2.5,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ═══ Main content column ═══
          Padding(
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 6,
              bottom: 32,
              left: 4,
              right: 4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Top bar: Menu | Logo + Title | Bell ──
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Builder(
                      builder: (ctx) => IconButton(
                        onPressed: () => Scaffold.of(ctx).openDrawer(),
                        icon: const Icon(
                          Icons.menu_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                        splashRadius: 22,
                      ),
                    ),

                    const Spacer(),

                    // Centred logo + name
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(9),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF2ECC71).withOpacity(0.5),
                                blurRadius: 10,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(3),
                          child: Image.asset(
                            'assets/images/logo.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Text(
                          'Kashmiri Marsiya',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.4,
                            shadows: [
                              Shadow(
                                color: Colors.black.withOpacity(0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const Spacer(),

                    // Bell (no badge)
                    IconButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'No new notifications',
                              style: GoogleFonts.poppins(color: Colors.white),
                            ),
                            backgroundColor: const Color(0xFF0B3D2E),
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(
                        IconlyLight.notification,
                        color: Colors.white,
                        size: 24,
                      ),
                      splashRadius: 22,
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ── Greeting + big gradient title ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Greeting line
                      Text(
                        greeting,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: const Color(0xFF6EE7B7).withOpacity(0.85),
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 3),

                      // Main heading with gradient
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [
                            Color(0xFFA7F3D0), // light mint
                            Colors.white,
                            Color(0xFFD1FAE5), // very light green-white
                          ],
                          stops: [0.0, 0.55, 1.0],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ).createShader(bounds),
                        child: Text(
                          'Elegies & Recitations',
                          style: GoogleFonts.poppins(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 0.15,
                            height: 1.2,
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Gold accent separator
                      Container(
                        height: 2,
                        width: 48,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFD4AF37), // gold
                              Color(0xFFF9E784), // light gold
                              Color(0xFFD4AF37),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ── Category pill chips (tappable, navigate on press) ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildHeaderChip(
                          label: 'All',
                          index: 0,
                          icon: Icons.apps_rounded,
                          onTap: () => setState(() => _selectedChipIndex = 0),
                        ),
                        const SizedBox(width: 8),
                        _buildHeaderChip(
                          label: 'Marsiya',
                          index: 1,
                          icon: Icons.menu_book_rounded,
                          onTap: () async {
                            setState(() => _selectedChipIndex = 1);
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const MarsiyaScreen(),
                              ),
                            );
                            if (mounted) setState(() => _selectedChipIndex = 0);
                          },
                        ),
                        const SizedBox(width: 8),
                        _buildHeaderChip(
                          label: 'Noha',
                          index: 2,
                          icon: Icons.music_note_rounded,
                          onTap: () async {
                            setState(() => _selectedChipIndex = 2);
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const NohaScreen(),
                              ),
                            );
                            if (mounted) setState(() => _selectedChipIndex = 0);
                          },
                        ),
                        const SizedBox(width: 8),
                        _buildHeaderChip(
                          label: 'Zakirs',
                          index: 3,
                          icon: Icons.person_rounded,
                          onTap: () async {
                            setState(() => _selectedChipIndex = 3);
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AllZakirsScreen(),
                              ),
                            );
                            if (mounted) setState(() => _selectedChipIndex = 0);
                          },
                        ),
                        const SizedBox(width: 8),
                        _buildHeaderChip(
                          label: 'Noha Khans',
                          index: 4,
                          icon: Icons.mic_rounded,
                          onTap: () async {
                            setState(() => _selectedChipIndex = 4);
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AllNohaKhansScreen(),
                              ),
                            );
                            if (mounted) setState(() => _selectedChipIndex = 0);
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 18),
              ],
            ),
          ),

          // ── Search bar floating at the bottom ──
          Positioned(
            bottom: -26,
            left: 16,
            right: 16,
            child: GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SearchScreen()),
              ),
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.20),
                      spreadRadius: 0,
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: const Color(0xFF0B3D2E).withOpacity(0.12),
                      spreadRadius: 0,
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(IconlyLight.search,
                        color: Colors.grey.shade500, size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: _buildAnimatedSearchText()),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF0B3D2E),
                            Color(0xFF0F5235),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0B3D2E).withOpacity(0.35),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        'Search',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Polished pill chip — tappable, glows when active
  Widget _buildHeaderChip({
    required String label,
    required int index,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final isActive = _selectedChipIndex == index;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isActive
              ? const Color(0xFF1DB954)
              : Colors.white.withOpacity(0.10),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isActive
                ? const Color(0xFF1DB954)
                : Colors.white.withOpacity(0.25),
            width: isActive ? 0 : 1,
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: const Color(0xFF1DB954).withOpacity(0.50),
                    blurRadius: 14,
                    spreadRadius: 0,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isActive
                  ? Colors.white
                  : Colors.white.withOpacity(0.70),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
                color: isActive
                    ? Colors.white
                    : Colors.white.withOpacity(0.75),
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Animated search text widget
  Widget _buildAnimatedSearchText() {
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(seconds: 3),
      curve: Curves.easeInOut,
      builder: (context, value, child) {
        return ShaderMask(
          shaderCallback: (rect) {
            return LinearGradient(
              colors: const [
                Color(0xFF0B3D2E),
                Color(0xFF1A7A4A),
                Color(0xFF0A5C3C),
                Color(0xFF0B3D2E),
              ],
              stops: [0.0, 0.3, 0.6, 1.0],
              begin: Alignment(-1.0 + 2 * value, 0),
              end: Alignment(1.0 + 2 * value, 0),
            ).createShader(rect);
          },
          child: Text(
            'Search marsiya, noha, artists…',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.white,
            ),
          ),
        );
      },
      onEnd: () {
        if (mounted) setState(() {});
      },
    );
  }

  // Create custom QuickActionsRow widget with only Marsiya and Noha cards
  Widget _buildQuickAccessSection() {
    return Container(
      margin: const EdgeInsets.only(top: 30, bottom: 24),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 20,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B3D2E), // Dark green
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  "Quick Access",
                  style: GoogleFonts.nunitoSans(
                    color: textPrimaryColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Only Marsiya and Noha cards with enhanced design
          Container(
            height: 160,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _buildEnhancedQuickAccessCard(
                    icon: Icons.menu_book_rounded,
                    title: 'Marsiya',
                    description: '',
                    color: const Color(0xFF0B3D2E), // Dark green
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const MarsiyaScreen(),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildEnhancedQuickAccessCard(
                    icon: IconlyBold.voice,
                    title: 'Noha',
                    description: '',
                    color: const Color(0xFF1A7A4A), // Green accent
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const NohaScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Enhanced card design with animations
  Widget _buildEnhancedQuickAccessCard({
    required IconData icon,
    required String title,
    required String description,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder(
        tween: Tween<double>(begin: 0.95, end: 1.0),
        duration: const Duration(milliseconds: 300),
        builder: (context, value, child) {
          return Transform.scale(
            scale: value,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    color,
                    color.withOpacity(0.8),
                    color.withOpacity(0.6),
                  ],
                  stops: const [0.0, 0.6, 1.0],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: color.withOpacity(0.3),
                    blurRadius: 12,
                    spreadRadius: 0,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  children: [
                    // Background decoration
                    Positioned(
                      right: -20,
                      bottom: -20,
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.1),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -30,
                      top: -30,
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.1),
                        ),
                      ),
                    ),

                    // Content
                    Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Icon with glow effect
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.15),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.white.withOpacity(0.1),
                                    blurRadius: 12,
                                    spreadRadius: 0,
                                  ),
                                ],
                              ),
                              child: Icon(icon, color: Colors.white, size: 28),
                            ),
                            const SizedBox(height: 12),

                            // Title
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 12), // Spacer to avoid Explore button
                          ],
                        ),
                      ),
                    ),

                    // Explore button
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Explore',
                              style: GoogleFonts.nunitoSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 3),
                            const Icon(
                              IconlyLight.arrow_right,
                              color: Colors.white,
                              size: 12,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildArtistsSection() {
    return Column(
      children: [
        // Zakirs Section
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 4,
                          height: 20,
                          decoration: BoxDecoration(
                            color: primaryColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "Recommended Zakirs",
                          style: GoogleFonts.nunitoSans(
                            color: textPrimaryColor,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AllZakirsScreen(),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          Text(
                            "View All",
                            style: GoogleFonts.nunitoSans(
                              color: primaryColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.arrow_forward_ios,
                            color: primaryColor,
                            size: 12,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 102,
                child:
                    _isLoadingProfiles
                        ? Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(
                                primaryColor,
                              ),
                              strokeWidth: 2,
                            ),
                          ),
                        )
                        : _profilesByCategory['Zakir']?.isEmpty ?? true
                        ? Center(
                          child: Text(
                            'No Zakirs available',
                            style: GoogleFonts.nunitoSans(
                              color: textSecondaryColor,
                              fontSize: 14,
                            ),
                          ),
                        )
                        : AnimationLimiter(
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.only(left: 16),
                              itemCount: _profilesByCategory['Zakir']?.length ?? 0,
                              itemBuilder: (context, index) {
                                final profile = _profilesByCategory['Zakir']![index];
                                return AnimationConfiguration.staggeredList(
                                  position: index,
                                  duration: const Duration(milliseconds: 400),
                                  delay: Duration(milliseconds: 50 * index),
                                  child: SlideAnimation(
                                    horizontalOffset: 30,
                                    child: FadeInAnimation(
                                      child: _buildEnhancedArtistCard(
                                        profile,
                                        primaryColor,
                                        "Zakir",
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
        ),

        // Noha Khans Section
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 4,
                          height: 20,
                          decoration: BoxDecoration(
                            color: accentColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "Recommended Noha Khans",
                          style: GoogleFonts.nunitoSans(
                            color: textPrimaryColor,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AllNohaKhansScreen(),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          Text(
                            "View All",
                            style: GoogleFonts.nunitoSans(
                              color: accentColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_ios,
                            color: accentColor,
                            size: 12,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 102,
                child:
                    _isLoadingProfiles
                        ? Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(
                                accentColor,
                              ),
                              strokeWidth: 2,
                            ),
                          ),
                        )
                        : _profilesByCategory['Noha Khan']?.isEmpty ?? true
                        ? Center(
                          child: Text(
                            'No Noha Khans available',
                            style: GoogleFonts.poppins(
                              color: textSecondaryColor,
                              fontSize: 14,
                            ),
                          ),
                        )
                        : AnimationLimiter(
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.only(left: 16),
                              itemCount: _profilesByCategory['Noha Khan']?.length ?? 0,
                              itemBuilder: (context, index) {
                                final profile = _profilesByCategory['Noha Khan']![index];
                                return AnimationConfiguration.staggeredList(
                                  position: index,
                                  duration: const Duration(milliseconds: 400),
                                  delay: Duration(milliseconds: 50 * index),
                                  child: SlideAnimation(
                                    horizontalOffset: 30,
                                    child: FadeInAnimation(
                                      child: _buildEnhancedArtistCard(
                                        profile,
                                        accentColor,
                                        "Noha Khan",
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEnhancedArtistCard(
    ArtistItem artist,
    Color themeColor,
    String type,
  ) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ViewProfileScreen(profileId: artist.id),
          ),
        );
      },
      child: Container(
        width: 80,
        margin: const EdgeInsets.only(right: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Profile Image with animation
            TweenAnimationBuilder(
              duration: const Duration(milliseconds: 300),
              tween: Tween<double>(begin: 0.9, end: 1.0),
              builder: (context, double scale, child) {
                return Transform.scale(scale: scale, child: child);
              },
              child: Stack(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          themeColor.withOpacity(0.2),
                          themeColor.withOpacity(0.1),
                        ],
                      ),
                      border: Border.all(
                        color: themeColor.withOpacity(0.8),
                        width: 1.5,
                      ),
                    ),
                    padding: const EdgeInsets.all(3),
                    child: ClipOval(
                      child: UniversalImage(
                        imageUrl: artist.imageUrl,
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        placeholder: Container(
                          color: Colors.grey.shade100,
                          child: Center(
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  themeColor,
                                ),
                                strokeWidth: 2,
                              ),
                            ),
                          ),
                        ),
                        errorWidget: Container(
                          color: Colors.grey.shade100,
                          child: Icon(
                            Icons.person,
                            color: Colors.grey.shade300,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 2,
                            spreadRadius: 0,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Icon(
                          type == "Zakir"
                              ? Icons.record_voice_over
                              : Icons.mic_external_on,
                          color: themeColor,
                          size: 10,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 6),

            // Name
            Text(
              artist.name,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: textPrimaryColor,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),

            // Category badge
            Text(
              type,
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: FontWeight.w400,
                color: themeColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContentSection(double screenWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          margin: const EdgeInsets.only(top: 8), // Added top margin for spacing
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 20,
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  "Featured Content",
                  style: GoogleFonts.nunitoSans(
                    color: textPrimaryColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Added container with fixed height to prevent overflow
        SizedBox(height: 230, child: _buildBannerCarousel()),
        // Rest of content remains the same
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 20,
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                "Explore",
                style: GoogleFonts.nunitoSans(
                  color: textPrimaryColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
        _buildFeatureGrid(),
        const SizedBox(height: 24),
        // Recommended Marsiya Section
        _buildRecommendedMarsiyaSection(),
        const SizedBox(height: 20), // Add extra space at the bottom
      ],
    );
  }

  Widget _buildBannerCarousel() {
    return Column(
      mainAxisSize: MainAxisSize.min, // Use min size to prevent expansion
      children: [
        SizedBox(
          height: 190,
          child: PageView.builder(
            controller: _pageController,
            itemCount: _posters.isNotEmpty ? _posters.length : 1,
            onPageChanged: (index) {
              setState(() => _currentPage = index);
            },
            itemBuilder: (context, index) {
              if (_posters.isEmpty) {
                // Handle empty state
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Center(
                    child: Text(
                      'No content available',
                      style: GoogleFonts.nunitoSans(
                        color: textSecondaryColor,
                        fontSize: 14,
                      ),
                    ),
                  ),
                );
              }

              // Apply scale effect for the side cards
              return AnimatedBuilder(
                animation: _pageController,
                builder: (context, child) {
                  double value = 1.0;
                  if (_pageController.position.haveDimensions) {
                    value = _pageController.page! - index;
                    value = (1 - (value.abs() * 0.2)).clamp(0.0, 1.0);
                  }
                  return Center(
                    child: SizedBox(
                      height: Curves.easeOut.transform(value) * 190,
                      width: Curves.easeOut.transform(value) * 350,
                      child: child,
                    ),
                  );
                },
                child: _buildPosterCard(_posters[index]),
              );
            },
          ),
        ),
        if (_posters.length > 1) // Only show indicators if there are multiple posters
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min, // Use min size to prevent expansion
              children: List.generate(_posters.length, (index) {
                final isActive = index == _currentPage;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: isActive ? 24 : 8,
                  height: 6,
                  decoration: BoxDecoration(
                    color: isActive ? primaryColor : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: isActive
                        ? [
                            BoxShadow(
                              color: primaryColor.withOpacity(0.4),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            )
                          ]
                        : null,
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }

  Widget _buildPosterCard(PosterItem poster) {
    if (poster.isVideo) {
      return VideoBannerCard(poster: poster);
    }
    return GestureDetector(
      onTap: () {
        // Optionally open the image or a link
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 20,
              spreadRadius: 2,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: 'poster_${poster.title}',
                child: UniversalImage(
                  imageUrl: poster.imageUrl,
                  fit: BoxFit.cover,
                  placeholder: Container(
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                    ),
                    child: Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(primaryColor.withOpacity(0.5)),
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                  errorWidget: Container(
                    color: Colors.grey.shade100,
                    child: Center(
                      child: Icon(
                        Icons.image_not_supported,
                        color: Colors.grey.shade400,
                        size: 40,
                      ),
                    ),
                  ),
                ),
              ),
              // Inner premium gradient shadow from bottom
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.0),
                        Colors.black.withOpacity(0.7),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              ),
              // Title text at the bottom
              if (poster.title.isNotEmpty)
                Positioned(
                  bottom: 16,
                  left: 16,
                  right: 16,
                  child: Text(
                    poster.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      shadows: [
                        Shadow(
                          color: Colors.black.withOpacity(0.5),
                          offset: const Offset(0, 2),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
              // Glassmorphism subtle reflect layer
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withOpacity(0.2),
                        Colors.white.withOpacity(0.0),
                        Colors.white.withOpacity(0.0),
                        Colors.white.withOpacity(0.1),
                      ],
                      stops: const [0.0, 0.3, 0.8, 1.0],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureGrid() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: AnimationLimiter(
        child: GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.95,
          children: List.generate(
            features.length,
            (index) => AnimationConfiguration.staggeredGrid(
              position: index,
              duration: const Duration(milliseconds: 500),
              columnCount: 3,
              child: ScaleAnimation(
                scale: 0.8,
                child: FadeInAnimation(
                  child: _buildFeatureCard(
                    features[index]['icon'],
                    features[index]['label'],
                    _getColorForIndex(index),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Build Recommended Marsiya Section
  Widget _buildRecommendedMarsiyaSection() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 20,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B3D2E), // Dark green accent
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "Recommended Marsiya",
                      style: GoogleFonts.nunitoSans(
                        color: textPrimaryColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () {
                    // Navigate to Marsiya screen
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const MarsiyaScreen(),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      Text(
                        "View All",
                        style: GoogleFonts.nunitoSans(
                          color: const Color(0xFF0B3D2E),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.arrow_forward_ios,
                        color: Color(0xFF0B3D2E),
                        size: 12,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Horizontal Scrollable Cards
          SizedBox(
            height: 240, // Adjusted height for clean card design
            child:
                _isLoadingRecommendations
                    ? _buildRecommendationLoadingState()
                    : _recommendedMarsiya.isEmpty
                    ? _buildEmptyRecommendationsState()
                    : AnimationLimiter(
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          itemCount: _recommendedMarsiya.length,
                          itemBuilder: (context, index) {
                            final marsiya = _recommendedMarsiya[index];
                            return AnimationConfiguration.staggeredList(
                              position: index,
                              duration: const Duration(milliseconds: 600),
                              delay: Duration(milliseconds: 100 * index),
                              child: SlideAnimation(
                                horizontalOffset: 50,
                                child: FadeInAnimation(
                                  child: _buildMarsiyaCard(marsiya, index),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  // Build individual Marsiya Card - Clean & Beautiful Design
  Widget _buildMarsiyaCard(Map<String, dynamic> marsiya, int index) {
    // Green-themed color palette
    final List<List<Color>> cleanGradients = [
      [const Color(0xFF0B3D2E), const Color(0xFF0A5C3C)], // Dark green
      [const Color(0xFF0A5C3C), const Color(0xFF1A7A4A)], // Medium green
      [const Color(0xFF1A7A4A), const Color(0xFF2E9E64)], // Light green
      [const Color(0xFF0D4F36), const Color(0xFF1A7A4A)], // Forest green
      [const Color(0xFF083D28), const Color(0xFF0A5C3C)], // Deep green
    ];

    final gradientColors = cleanGradients[index % cleanGradients.length];

    // Get default poster image from assets if no image_url provided
    String imageUrl = '';
    if (marsiya['image_url'] != null &&
        marsiya['image_url'].toString().isNotEmpty) {
      imageUrl = marsiya['image_url'].toString();
    }

    return GestureDetector(
      onTap: () {
        final audioId = marsiya['id']?.toString() ?? '';
        if (audioId.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => FullMarsiyaAudioPlay(audioId: audioId),
            ),
          );
        }
      },
      child: Container(
        width: 180, // Slightly wider for better content
        margin: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: gradientColors[0].withOpacity(0.15),
              blurRadius: 20,
              spreadRadius: 0,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 6,
              spreadRadius: 0,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image Section with better design
              Container(
                height: 120,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradientColors,
                  ),
                ),
                child: Stack(
                  children: [
                    // Background pattern
                    Positioned(
                      right: -15,
                      top: -15,
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.1),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -10,
                      bottom: -10,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.1),
                        ),
                      ),
                    ),

                    // Main image or default poster
                    if (imageUrl.isNotEmpty)
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(20),
                            topRight: Radius.circular(20),
                          ),
                          child: CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            placeholder:
                                (context, url) => Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: gradientColors,
                                    ),
                                  ),
                                  child: const Center(
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                            errorWidget:
                                (context, url, error) => Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: gradientColors,
                                    ),
                                  ),
                                  child: const Center(
                                    child: Icon(
                                      Icons.menu_book_rounded,
                                      color: Colors.white,
                                      size: 40,
                                    ),
                                  ),
                                ),
                          ),
                        ),
                      )
                    else
                      // Default beautiful poster with Islamic/Marsiya theme
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: gradientColors,
                            ),
                          ),
                          child: Stack(
                            children: [
                              // Islamic pattern background
                              Center(
                                child: Icon(
                                  Icons.menu_book_rounded,
                                  color: Colors.white.withOpacity(0.3),
                                  size: 50,
                                ),
                              ),
                              // Beautiful overlay text
                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.mosque_outlined,
                                      color: Colors.white.withOpacity(0.8),
                                      size: 32,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'مرثیہ',
                                      style: GoogleFonts.inter(
                                        color: Colors.white.withOpacity(0.9),
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Play button overlay
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 8,
                              spreadRadius: 0,
                            ),
                          ],
                        ),
                        child: Icon(
                          IconlyBold.play,
                          color: gradientColors[0],
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Content Section - Clean and minimalist
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      Text(
                        marsiya['title'] ?? 'Unknown Title',
                        style: GoogleFonts.inter(
                          color: const Color(0xFF1F2937),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 4),

                      // Author
                      Text(
                        marsiya['manual_author']?.toString().isNotEmpty == true
                            ? marsiya['manual_author']
                            : marsiya['author_name'] ?? 'Unknown Artist',
                        style: GoogleFonts.inter(
                          color: const Color(0xFF6B7280),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const Spacer(),

                      // Bottom info - Clean design
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Duration
                          Row(
                            children: [
                              Icon(
                                IconlyLight.time_circle,
                                color: const Color(0xFF9CA3AF),
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                marsiya['duration'] ?? '--:--',
                                style: GoogleFonts.inter(
                                  color: const Color(0xFF6B7280),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),

                          // Views
                          Row(
                            children: [
                              Icon(
                                IconlyLight.show,
                                color: const Color(0xFF9CA3AF),
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                ViewTrackingService.formatViewCount(
                                  int.tryParse(
                                        marsiya['views']?.toString() ?? '0',
                                      ) ??
                                      0,
                                ),
                                style: GoogleFonts.inter(
                                  color: const Color(0xFF6B7280),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Build recommendation loading state - Updated for clean design
  Widget _buildRecommendationLoadingState() {
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: 3, // Show 3 skeleton loaders
      itemBuilder: (context, index) {
        return Container(
          width: 180,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                spreadRadius: 0,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image placeholder - matches new height
              Container(
                height: 120,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
              ),

              // Content section
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title placeholder
                      Container(
                        height: 16,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Second line of title
                      Container(
                        height: 16,
                        width: 120,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Author placeholder
                      Container(
                        height: 14,
                        width: 100,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),

                      const Spacer(),

                      // Bottom info placeholder
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            height: 12,
                            width: 60,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          Container(
                            height: 12,
                            width: 40,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Build empty recommendations state
  Widget _buildEmptyRecommendationsState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.menu_book_rounded, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'No recommendations available',
            style: GoogleFonts.nunitoSans(
              color: Colors.grey.shade600,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Check back later for personalized content',
            style: GoogleFonts.nunitoSans(
              color: Colors.grey.shade500,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Color _getColorForIndex(int index) {
    final List<Color> colors = [
      const Color(0xFF0B3D2E), // Dark green
      const Color(0xFF0A5C3C), // Medium green
      const Color(0xFF1A7A4A), // Light green
      const Color(0xFF0D4F36), // Forest green
      const Color(0xFF083D28), // Deep green
      const Color(0xFF0B3D2E), // Dark green again
    ];
    return colors[index % colors.length];
  }

  Widget _buildFeatureCard(IconData icon, String label, Color themeColor) {
    return GestureDetector(
      onTap: () {
        switch (label) {
          case 'Marsiya':
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder:
                    (context, animation, secondaryAnimation) =>
                        const MarsiyaScreen(),
                transitionsBuilder: (
                  context,
                  animation,
                  secondaryAnimation,
                  child,
                ) {
                  return FadeTransition(opacity: animation, child: child);
                },
                transitionDuration: const Duration(milliseconds: 500),
              ),
            );
            break;
          case 'Noha':
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder:
                    (context, animation, secondaryAnimation) =>
                        const NohaScreen(),
                transitionsBuilder: (
                  context,
                  animation,
                  secondaryAnimation,
                  child,
                ) {
                  return FadeTransition(opacity: animation, child: child);
                },
                transitionDuration: const Duration(milliseconds: 500),
              ),
            );
            break;
          case 'Zakir':
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ZakirScreen()),
            );
            break;
          case 'Noha Khans': // Changed from 'Noha KhansR' to 'Noha Khans'
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const NohaKhanScreen()),
            );
            break;
          case 'Events':
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const EventsScreen()),
            );
            break;
          case 'About Us':
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AboutUsScreen()),
            );
            break;
          case 'Education':
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const EducationScreen()),
            );
            break;
          case 'Contact Us':
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ContactUsScreen()),
            );
            break;
          case 'Community':
            showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Text('Community', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: const Color(0xFF0B3D2E))),
                content: Text('Coming Soon! The Community feature is currently under development.', style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text('OK', style: GoogleFonts.poppins(color: const Color(0xFF0B3D2E), fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            );
            break;
          case 'History':
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const HistoryScreen()),
            );
            break;
          default:
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('$label tapped!')));
        }
      },
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              themeColor,
              themeColor.withOpacity(0.8),
              themeColor.withOpacity(0.6),
            ],
            stops: const [0.0, 0.6, 1.0],
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: themeColor.withOpacity(0.3),
              blurRadius: 8,
              spreadRadius: 0,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            children: [
              // Background decoration pattern
              Positioned(
                right: -20,
                bottom: -20,
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.1),
                  ),
                ),
              ),
              Positioned(
                left: -15,
                top: -15,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.1),
                  ),
                ),
              ),
              // Content
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withOpacity(0.35),
                            Colors.white.withOpacity(0.1),
                          ],
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withOpacity(0.4),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 8,
                            spreadRadius: 0,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: _getIconlyIcon(label, Colors.white),
                    ),
                    const Spacer(),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
              // Small arrow at bottom
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(
                      IconlyLight.arrow_right,
                      color: Colors.white,
                      size: 10,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _getIconlyIcon(String label, Color color) {
    switch (label) {
      case 'About Us':
        return FaIcon(FontAwesomeIcons.buildingUser, color: color, size: 22);
      case 'Education':
        return FaIcon(FontAwesomeIcons.userGraduate, color: color, size: 20);
      case 'Community':
        return FaIcon(FontAwesomeIcons.peopleGroup, color: color, size: 20);
      default:
        return FaIcon(FontAwesomeIcons.star, color: color, size: 20);
    }
  }

  // Build footer section
  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Divider(color: Colors.grey.shade200, thickness: 1)),
              const SizedBox(width: 12),
              Text(
                '✦',
                style: TextStyle(color: Colors.grey.shade300, fontSize: 10),
              ),
              const SizedBox(width: 12),
              Expanded(child: Divider(color: Colors.grey.shade200, thickness: 1)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Designed, Developed & Maintained by ADTS Technologies',
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w400,
              letterSpacing: 0.2,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            '© 2026 All Rights Reserved',
            style: GoogleFonts.poppins(
              fontSize: 10,
              color: Colors.grey.shade400,
              fontWeight: FontWeight.w300,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }



  Future<void> _launchUrl(String url) async {
    if (await canLaunch(url)) {
      await launch(url);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not launch $url')));
    }
  }

  // Build Prayer Times Loading widget
  Widget _buildPrayerTimesLoading() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 12,
          height: 12,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'Loading prayer times...',
          style: GoogleFonts.poppins(
            color: textSecondaryColor,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // Add method to fetch paid promotions
  Future<void> _fetchPaidPromotions() async {
    try {
      final promotions = await PaidPromotion.fetchPaidPromotions();

      final List<AdBannerItem> adItems =
          promotions.map((promo) => promo.toAdBannerItem()).toList();

      setState(() {
        _adItems = adItems;
        _isLoadingAds = false;
      });
    } catch (e) {
      debugPrint('Error fetching paid promotions: $e');
      setState(() => _isLoadingAds = false);
    }
  }

  Future<void> _fetchProfilesByCategory() async {
    try {
      // Create Map to store profiles by category
      final Map<String, List<ArtistItem>> profiles = {
        'Zakir': [],
        'Noha Khan': [],
        'Both': [],
      };

      // Fetch recommended Zakirs
      final recommendedZakirsUrl = Uri.parse(
        'https://marsiyaapp.site/api/get_recommended_zakir.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&limit=10',
      );

      // Fetch recommended Noha Khans
      final recommendedNohaKhansUrl = Uri.parse(
        'https://marsiyaapp.site/api/get_recommended_noha_khan.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&limit=10',
      );

      // Make parallel API calls for better performance
      final zakirResponse = await http.get(recommendedZakirsUrl);
      final nohaKhanResponse = await http.get(recommendedNohaKhansUrl);

      // Process Zakirs response
      if (zakirResponse.statusCode == 200) {
        final jsonData = jsonDecode(zakirResponse.body);
        if (jsonData['status'] == 'success' && jsonData['data'] != null) {
          final List<dynamic> zakirData = jsonData['data'];
          final List<ArtistItem> zakirs =
              zakirData.map((data) => ArtistItem.fromJson(data)).toList();
          profiles['Zakir'] = zakirs;
          print('Fetched ${zakirs.length} recommended Zakirs');
        } else {
          print('No recommended Zakirs found or invalid response format');
        }
      } else {
        print(
          'Failed to fetch recommended Zakirs: ${zakirResponse.statusCode}',
        );
      }

      // Process Noha Khans response
      if (nohaKhanResponse.statusCode == 200) {
        final jsonData = jsonDecode(nohaKhanResponse.body);
        if (jsonData['status'] == 'success' && jsonData['data'] != null) {
          final List<dynamic> nohaKhanData = jsonData['data'];
          final List<ArtistItem> nohaKhans =
              nohaKhanData.map((data) => ArtistItem.fromJson(data)).toList();
          profiles['Noha Khan'] = nohaKhans;
          print('Fetched ${nohaKhans.length} recommended Noha Khans');
        } else {
          print('No recommended Noha Khans found or invalid response format');
        }
      } else {
        print(
          'Failed to fetch recommended Noha Khans: ${nohaKhanResponse.statusCode}',
        );
      }

      // ✅ FIXED: Remove problematic fallback logic to maintain proper categorization
      // Each artist should only appear in their correct category
      // Empty categories will show "No content available" message instead of wrong data

      // Categories remain strictly separated - no cross-mixing
      print(
        'Final counts: ${profiles['Zakir']!.length} Zakirs, ${profiles['Noha Khan']!.length} Noha Khans',
      );

      // Combined profiles for "Both" category if needed elsewhere
      profiles['Both'] = [...profiles['Zakir']!, ...profiles['Noha Khan']!];

      setState(() {
        _profilesByCategory = profiles;
        _isLoadingProfiles = false;
      });
    } catch (e) {
      debugPrint('Error fetching profiles: $e');
      setState(() => _isLoadingProfiles = false);
    }
  }
}

// Add a custom painter for the header pattern
class HeaderPatternPainter extends CustomPainter {
  final Color primaryColor;
  final Color secondaryColor;

  HeaderPatternPainter(this.primaryColor, this.secondaryColor);

  @override
  void paint(Canvas canvas, Size size) {
    // Draw background gradient overlay
    final Rect rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final Paint gradientPaint =
        Paint()
          ..shader = LinearGradient(
            colors: [
              secondaryColor.withOpacity(0.6),
              primaryColor.withOpacity(0.3),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(rect);

    canvas.drawRect(rect, gradientPaint);

    // Draw main wavy pattern
    Paint wavePaint =
        Paint()
          ..color = secondaryColor.withOpacity(0.4)
          ..style = PaintingStyle.fill;

    Path wavePath = Path();
    wavePath.moveTo(0, size.height * 0.7);

    // Create a smoother wavy path
    double amplitude = 15.0;
    double waveWidth = 35.0;
    for (int i = 0; i <= size.width.toInt(); i += 5) {
      double x = i.toDouble();
      double y = size.height * 0.7 + amplitude * sin(x / waveWidth * 3.14159);
      wavePath.lineTo(x, y);
    }

    wavePath.lineTo(size.width, size.height);
    wavePath.lineTo(0, size.height);
    wavePath.close();

    canvas.drawPath(wavePath, wavePaint);

    // Draw decorative circles
    _drawDecorativeCircles(canvas, size);
  }

  void _drawDecorativeCircles(Canvas canvas, Size size) {
    // Large translucent circles
    Paint largeBubblePaint =
        Paint()
          ..color = Colors.white.withOpacity(0.12)
          ..style = PaintingStyle.fill;

    // Small brighter circles
    Paint smallBubblePaint =
        Paint()
          ..color = Colors.white.withOpacity(0.18)
          ..style = PaintingStyle.fill;

    // Circle positions
    canvas.drawCircle(
      Offset(size.width * 0.15, size.height * 0.3),
      25,
      largeBubblePaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.25),
      20,
      largeBubblePaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.8),
      30,
      largeBubblePaint,
    );

    canvas.drawCircle(
      Offset(size.width * 0.25, size.height * 0.5),
      10,
      smallBubblePaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.7, size.height * 0.55),
      12,
      smallBubblePaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.9, size.height * 0.7),
      8,
      smallBubblePaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.3, size.height * 0.8),
      15,
      smallBubblePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Light theme header pattern painter for white background
class LightHeaderPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Draw subtle light pattern
    final Paint dotPaint =
        Paint()
          ..color = const Color(0xFF00875A).withOpacity(0.05)
          ..style = PaintingStyle.fill;

    // Draw subtle dots pattern
    double dotSpacing = 25;
    double dotRadius = 4;
    for (double x = dotSpacing; x < size.width; x += dotSpacing) {
      for (double y = dotSpacing; y < size.height; y += dotSpacing) {
        // Add some randomness to dot size and opacity
        double randomFactor = 0.5 + (x * y) % 1.0;
        canvas.drawCircle(
          Offset(x, y),
          dotRadius * randomFactor,
          Paint()
            ..color = const Color(0xFF00875A).withOpacity(0.04 * randomFactor),
        );
      }
    }

    // Add a few larger decorative circles
    canvas.drawCircle(
      Offset(size.width * 0.15, size.height * 0.5),
      20,
      Paint()..color = const Color(0xFF00875A).withOpacity(0.05),
    );

    canvas.drawCircle(
      Offset(size.width * 0.78, size.height * 0.2),
      15,
      Paint()..color = const Color(0xFF00875A).withOpacity(0.07),
    );

    canvas.drawCircle(
      Offset(size.width * 0.65, size.height * 0.7),
      25,
      Paint()..color = const Color(0xFF00875A).withOpacity(0.04),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
// ─── Mosque / Islamic arch silhouette painter ─────────────────────────────
/// Draws a varied Islamic skyline that rises from the bottom of the canvas.
/// Every shape is rooted at [size.height] so its base is hidden below the
/// clipping boundary — only the tops "splash" up into view.
class _MosqueArchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // All shapes start at the very bottom of the canvas (base hidden below)
    final ground = h; // shapes root at the bottom edge

    final paintWhite = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    // ── helper: tall pointed minaret rising from ground ──
    // cx = centre x, mw = total width, height above ground
    Path minaret(double cx, double mw, double rise) {
      final l = cx - mw / 2;
      final r = cx + mw / 2;
      final tip = ground - rise;
      final shoulder = ground - rise * 0.82;
      final p = Path();
      p.moveTo(l, ground);           // bottom-left (below canvas — hidden)
      p.lineTo(l, shoulder);
      p.lineTo(cx, tip);             // sharp point at the top
      p.lineTo(r, shoulder);
      p.lineTo(r, ground);
      p.close();
      return p;
    }

    // ── helper: onion dome — bulging top, straight stem ──
    Path onionDome(double cx, double stemW, double totalH) {
      final stemL = cx - stemW / 2;
      final stemR = cx + stemW / 2;
      final domeBase = ground - totalH * 0.28;  // where dome meets stem
      final domePeak = ground - totalH;          // very top of dome
      final bulgeCx = cx;
      final bulgeW = stemW * 2.6;               // dome wider than stem
      final p = Path();
      // stem
      p.moveTo(stemL, ground);
      p.lineTo(stemL, domeBase);
      // left side of dome
      p.cubicTo(
        stemL, domeBase - totalH * 0.1,
        cx - bulgeW / 2, domeBase - totalH * 0.3,
        cx - bulgeW / 2, domePeak + totalH * 0.35,
      );
      // top curve
      p.cubicTo(
        cx - bulgeW / 2, domePeak + totalH * 0.05,
        bulgeCx, domePeak,
        bulgeCx, domePeak,
      );
      p.cubicTo(
        bulgeCx, domePeak,
        cx + bulgeW / 2, domePeak + totalH * 0.05,
        cx + bulgeW / 2, domePeak + totalH * 0.35,
      );
      // right side of dome
      p.cubicTo(
        cx + bulgeW / 2, domeBase - totalH * 0.3,
        stemR, domeBase - totalH * 0.1,
        stemR, domeBase,
      );
      // right stem
      p.lineTo(stemR, ground);
      p.close();
      return p;
    }

    // ── helper: wide pointed arch (gate-like, no visible base) ──
    Path pointedArch(double cx, double aw, double rise) {
      final l = cx - aw / 2;
      final r = cx + aw / 2;
      final tipY = ground - rise;         // pointed tip
      final shoulderY = ground - rise * 0.52;
      final p = Path();
      p.moveTo(l, ground);
      p.lineTo(l, shoulderY);
      // left bezier to tip
      p.quadraticBezierTo(l, tipY, cx, tipY);
      // right bezier from tip
      p.quadraticBezierTo(r, tipY, r, shoulderY);
      p.lineTo(r, ground);
      p.close();
      return p;
    }

    // ── helper: flat dome (like a drum + hemisphere) ──
    Path flatDome(double cx, double dw, double rise) {
      final drumH = rise * 0.25;
      final domeH = rise * 0.75;
      final l = cx - dw / 2;
      final r = cx + dw / 2;
      final drumTop = ground - drumH;
      final domeTop = ground - rise;
      final p = Path();
      // drum (rectangle)
      p.moveTo(l, ground);
      p.lineTo(l, drumTop);
      // semi-circle on top
      p.cubicTo(l, domeTop, r, domeTop, r, drumTop);
      p.lineTo(r, ground);
      p.close();
      return p;
    }

    // ──────────────────────────────────────────────────────────────
    // LAYOUT — irregular skyline, varied heights left → right
    // Each element deliberately different in kind and height
    // ──────────────────────────────────────────────────────────────

    // Far-left thin minaret (tallest, echoes out of frame)
    canvas.drawPath(minaret(w * 0.04, w * 0.028, h * 1.05), paintWhite);

    // Smaller pointed arch beside it
    canvas.drawPath(pointedArch(w * 0.13, w * 0.10, h * 0.52), paintWhite);

    // Short flat dome (squat and wide)
    canvas.drawPath(flatDome(w * 0.24, w * 0.13, h * 0.38), paintWhite);

    // Medium onion dome (central-left)
    canvas.drawPath(onionDome(w * 0.37, w * 0.048, h * 0.70), paintWhite);

    // CENTRAL — tall wide pointed arch (dominant centrepiece)
    canvas.drawPath(pointedArch(w * 0.50, w * 0.18, h * 0.88), paintWhite);

    // Right-of-centre medium flat dome
    canvas.drawPath(flatDome(w * 0.62, w * 0.11, h * 0.50), paintWhite);

    // Slightly taller onion dome to the right
    canvas.drawPath(onionDome(w * 0.74, w * 0.042, h * 0.62), paintWhite);

    // Small pointed arch
    canvas.drawPath(pointedArch(w * 0.84, w * 0.09, h * 0.44), paintWhite);

    // Far-right thin minaret (a bit shorter than the left one)
    canvas.drawPath(minaret(w * 0.96, w * 0.026, h * 0.90), paintWhite);

    // ── CRESCENTS on top of each major dome/arch ──
    // Central arch crescent
    _crescent(canvas, w * 0.50, ground - h * 0.88, h * 0.06, paintWhite);
    // Left onion dome crescent
    _crescent(canvas, w * 0.37, ground - h * 0.70, h * 0.042, paintWhite);
    // Right onion dome crescent
    _crescent(canvas, w * 0.74, ground - h * 0.62, h * 0.040, paintWhite);
  }

  /// Draws a crescent at position (cx, tipY) with given radius.
  void _crescent(Canvas canvas, double cx, double tipY, double r, Paint paint) {
    // Outer circle
    canvas.drawCircle(Offset(cx, tipY - r), r, paint);
    // Inner circle offset → creates crescent shape
    canvas.drawCircle(
      Offset(cx + r * 0.42, tipY - r),
      r * 0.78,
      Paint()
        ..color = const Color(0xFF0B3D2E) // matches header background
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

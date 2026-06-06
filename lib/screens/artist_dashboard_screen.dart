import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../providers/auth_provider.dart';
import 'upload_content_screen.dart';
import 'full_marsiya_audio_play.dart';
import 'full_noha_audio_play.dart';

class ArtistDashboardScreen extends StatefulWidget {
  final bool showWelcomeBanner;
  const ArtistDashboardScreen({super.key, this.showWelcomeBanner = false});

  @override
  State<ArtistDashboardScreen> createState() => _ArtistDashboardScreenState();
}

class _ArtistDashboardScreenState extends State<ArtistDashboardScreen>
    with TickerProviderStateMixin {
  static const Color _green    = Color(0xFF0B3D2E);
  static const Color _greenMid = Color(0xFF0A5C3C);

  Map<String, dynamic>? _userData;
  Map<String, dynamic>? _contentData;
  String? _loadError;
  bool _isLoading    = true;
  bool _uploadingPic = false;

  late TabController _tabController;
  List<String> _tabLabels = [];
  List<String> _tabKeys   = [];
  Timer? _statusTimer;             // Polls account status every 30s
  bool   _dismissDialogShown = false; // Guard to show dialog only once

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 1, vsync: this);
    _loadData();
    // Poll status every 30 seconds to detect admin block/delete in real time
    _statusTimer = Timer.periodic(const Duration(seconds: 30), (_) => _pollStatus());
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  /// Silently polls check_account_status.php and reacts if blocked/deleted
  Future<void> _pollStatus() async {
    if (!mounted || _dismissDialogShown) return;
    try {
      final result = await AuthService.checkAccountStatus();
      if (!mounted) return;
      final status = result['user_status'] as String? ?? result['status'] as String? ?? '';
      if (status == 'blocked') {
        _dismissDialogShown = true;
        _showDismissDialog(
          title: 'Account Blocked',
          icon: Icons.block_rounded,
          iconColor: Colors.orange.shade700,
          message: 'Your account has been blocked by the administrator. You have been logged out.',
          deleted: false,
        );
      } else if (status == 'deleted' || status == 'unauthenticated' || status == 'not_found') {
        _dismissDialogShown = true;
        _showDismissDialog(
          title: 'Profile Deleted',
          icon: Icons.delete_forever_rounded,
          iconColor: Colors.red.shade700,
          message: 'Your profile has been deleted by the administrator. You have been logged out.',
          deleted: true,
        );
      }
    } catch (_) {
      // Network error — ignore silently
    }
  }

  void _showDismissDialog({
    required String title,
    required IconData icon,
    required Color iconColor,
    required String message,
    required bool deleted,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 36),
          ),
          const SizedBox(height: 16),
          Text(title,
              style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.black87),
              textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Text(message,
              style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600, height: 1.5),
              textAlign: TextAlign.center),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.read<AuthProvider>().logoutWithReason(message, deleted: deleted);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: deleted ? Colors.red.shade600 : Colors.orange.shade700,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: Text('OK', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final statusResult = await AuthService.checkAccountStatus();
      if (!mounted) return;
      
      final currentStatus = statusResult['user_status'] as String? ?? statusResult['status'] as String? ?? '';
      
      if (currentStatus == 'blocked') {
        _dismissDialogShown = true;
        _showDismissDialog(
          title: 'Account Blocked',
          icon: Icons.block_rounded,
          iconColor: Colors.orange.shade700,
          message: 'Your account has been blocked by the administrator. You have been logged out.',
          deleted: false,
        );
        return;
      } else if (currentStatus == 'deleted' || currentStatus == 'unauthenticated' || currentStatus == 'not_found' || currentStatus == 'error') {
        _dismissDialogShown = true;
        _showDismissDialog(
          title: 'Profile Deleted',
          icon: Icons.delete_forever_rounded,
          iconColor: Colors.red.shade700,
          message: 'Your profile has been deleted by the administrator. You have been logged out.',
          deleted: true,
        );
        return;
      }

      var userData    = await AuthService.getUserData();
      final token       = await AuthService.getToken();

      debugPrint('[Dashboard] token=$token');
      debugPrint('[Dashboard] userData=$userData');
      
      // Fetch up-to-date views from public profile endpoint
      final authorIdForViews = userData?['id'] ?? userData?['user_id'] ?? userData?['author_id'];
      if (authorIdForViews != null) {
        try {
          int parsedViews = 0;
          final apiKey = 'MOHAMMADASKERYMALIKFROMNOWLARI';
          
          // Try fetching from all zakirs
          final zakirUrl = Uri.parse('https://marsiyaapp.site/api/get_all_zakirs.php?api_key=$apiKey');
          var resp = await http.get(zakirUrl);
          if (resp.statusCode == 200) {
            final json = jsonDecode(resp.body);
            if (json['status'] == 'success') {
              final list = json['data'] as List;
              final match = list.firstWhere((item) => item['id'].toString() == authorIdForViews.toString(), orElse: () => null);
              if (match != null) {
                parsedViews = int.tryParse(match['total_views']?.toString() ?? '0') ?? 0;
              }
            }
          }
          
          // If not found or zero, try fetching from all noha khans
          if (parsedViews == 0) {
             final nohaUrl = Uri.parse('https://marsiyaapp.site/api/get_all_noha_khans.php?api_key=$apiKey');
             resp = await http.get(nohaUrl);
             if (resp.statusCode == 200) {
               final json = jsonDecode(resp.body);
               if (json['status'] == 'success') {
                  final list = json['data'] as List;
                  final match = list.firstWhere((item) => item['id'].toString() == authorIdForViews.toString(), orElse: () => null);
                  if (match != null) {
                    parsedViews = int.tryParse(match['total_views']?.toString() ?? '0') ?? 0;
                  }
               }
             }
          }
          
          final updatedUserData = Map<String, dynamic>.from(userData ?? {});
          updatedUserData['total_views'] = parsedViews;
          await AuthService.saveUserData(updatedUserData);
          userData = updatedUserData;
        } catch (e) {
          debugPrint('[Dashboard] Failed to fetch up-to-date views: $e');
        }
      }

      if (!mounted) return;

      final category = (userData?['category'] as String? ?? '').toLowerCase();
      final isBoth   = category.contains('both') || (category.contains('zakir') && category.contains('noha'));
      final isZakir  = isBoth || category.contains('zakir');
      final isNoha   = isBoth || category.contains('noha');

      final labels = <String>[];
      final keys   = <String>[];
      if (isZakir) { labels.add('Marsiya'); keys.add('marsiya_audios'); }
      if (isNoha)  { labels.add('Noha');    keys.add('noha_audios'); }

      Map<String, dynamic>? normalizedContent;
      String? loadError;

      // ── Primary: GET /my_content.php with Bearer token ──────────────
      final raw = await AuthService.getMyContent();
      debugPrint('[Dashboard] my_content.php → $raw');

      if (raw['status'] == 'success') {
        final d = raw['data'];
        if (d is Map<String, dynamic>) {
          // Confirmed structure from API docs:
          // { marsiya_audios: [...], noha_audios: [...], short_marsiya_audios: [...] }
          normalizedContent = {
            'marsiya_audios': d['marsiya_audios'] ?? d['marsiya'] ?? [],
            'noha_audios'   : d['noha_audios']    ?? d['noha']    ?? [],
          };
        } else {
          // status=success but data isn't a map — treat as empty
          normalizedContent = {'marsiya_audios': [], 'noha_audios': []};
        }
      } else {
        loadError = raw['message'] as String? ?? 'Could not load content.';
        debugPrint('[Dashboard] Primary fetch failed: $loadError');

        // ── Fallback: try the public profile endpoint with own author_id ──
        final authorId = userData?['id'] ?? userData?['user_id'] ?? userData?['author_id'];
        if (authorId != null) {
          debugPrint('[Dashboard] Trying fallback with authorId=$authorId');
          final fb = await AuthService.getAuthorContent(authorId.toString());
          debugPrint('[Dashboard] Fallback → $fb');
          if (fb['status'] == 'success') {
            final d = fb['data'];
            if (d is Map<String, dynamic>) {
              normalizedContent = {
                'marsiya_audios': d['marsiya_audios'] ?? d['marsiya'] ?? [],
                'noha_audios'   : d['noha_audios']    ?? d['noha']    ?? [],
              };
              loadError = null; // fallback succeeded
            }
          }
        }
      }

      if (normalizedContent != null) {
        debugPrint('[Dashboard] marsiya=${(normalizedContent['marsiya_audios'] as List).length} noha=${(normalizedContent['noha_audios'] as List).length}');
      }

      _tabController.dispose();

      setState(() {
        _userData      = userData;
        _contentData   = normalizedContent;
        _loadError     = loadError;
        _tabLabels     = labels;
        _tabKeys       = keys;
        _tabController = TabController(length: labels.isEmpty ? 1 : labels.length, vsync: this);
        _isLoading     = false;
      });

      if (_userData?['status'] == 'blocked' && mounted && !_dismissDialogShown) {
        _dismissDialogShown = true;
        _showDismissDialog(
          title: 'Account Blocked',
          icon: Icons.block_rounded,
          iconColor: Colors.orange.shade700,
          message: 'Your account has been blocked by the administrator. You have been logged out.',
          deleted: false,
        );
      }
    } catch (e, st) {
      debugPrint('[Dashboard] _loadData error: $e\n$st');
      if (mounted) setState(() { _isLoading = false; _loadError = e.toString(); });
    }
  }

  // ── Photo upload from dashboard ────────────────────────────────────────────
  Future<void> _changePhoto() async {
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 18),
            Text('Update Profile Photo', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 18),
            _srcTile(ctx, Icons.camera_alt_rounded, 'Take a Photo', ImageSource.camera),
            const SizedBox(height: 10),
            _srcTile(ctx, Icons.photo_library_rounded, 'Choose from Gallery', ImageSource.gallery),
          ],
        ),
      ),
    );
    if (src == null || !mounted) return;

    final xfile = await ImagePicker().pickImage(source: src, imageQuality: 80, maxWidth: 600);
    if (xfile == null || !mounted) return;

    setState(() => _uploadingPic = true);
    final bytes = await File(xfile.path).readAsBytes();
    final result = await AuthService.updateProfile(
      name: _userData?['name'] ?? '',
      profileImageBytes: bytes.toList(),
      profileImageName: xfile.name,
    );
    if (!mounted) return;
    setState(() => _uploadingPic = false);

    if (result['status'] == 'success') {
      // Refresh data to get new profile_image URL
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Profile photo updated!', style: GoogleFonts.poppins()),
          backgroundColor: _green, behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(result['message'] ?? 'Upload failed', style: GoogleFonts.poppins()),
          backgroundColor: Colors.red.shade600, behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Widget _srcTile(BuildContext ctx, IconData icon, String label, ImageSource value) {
    return InkWell(
      onTap: () => Navigator.pop(ctx, value),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: _green, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 14),
          Text(
            label,
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 15, color: Colors.black87),
          ),
        ]),
      ),
    );
  }

  void _showBlockedDialog() {
    _showDismissDialog(
      title: 'Account Suspended',
      icon: Icons.block_rounded,
      iconColor: Colors.orange.shade700,
      message: 'Your account has been suspended by the administrator.',
      deleted: false,
    );
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Logout', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to logout?', style: GoogleFonts.poppins()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel', style: GoogleFonts.poppins(color: Colors.grey))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: Text('Logout', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) context.read<AuthProvider>().logout();
  }

  Future<void> _deleteProfile() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          Icon(Icons.warning_amber_rounded, color: Colors.red.shade600, size: 22),
          const SizedBox(width: 8),
          Text('Delete Profile', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.red.shade700)),
        ]),
        content: Text(
          'This will permanently delete your profile, uploaded content, and account. This cannot be undone.\n\nAre you absolutely sure?',
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.poppins(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: Text('Delete My Profile', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    // Show loading
    showDialog(
      context: context, barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(_green))),
    );

    try {
      final result = await AuthService.deleteProfile();
      if (!mounted) return;
      Navigator.pop(context); // close loading
      if (result['status'] == 'success') {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Text('Profile deleted successfully.', style: GoogleFonts.poppins(color: Colors.white)),
        ));
        context.read<AuthProvider>().logout();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Text(result['message'] ?? 'Failed to delete profile.', style: GoogleFonts.poppins(color: Colors.white)),
        ));
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
    }
  }

  bool get _isVerified => _userData?['status'] == 'verified';
  bool get _isPending  => _userData?['status'] == 'pending';

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(_green)),
          const SizedBox(height: 16),
          Text('Loading your profile…', style: GoogleFonts.poppins(color: Colors.grey.shade600)),
        ])),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      body: RefreshIndicator(
        color: _green,
        onRefresh: _loadData,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeroHeader()),
            if (_isPending) SliverToBoxAdapter(child: _buildPendingBanner()),
            SliverToBoxAdapter(child: _buildStatsRow()),
            SliverToBoxAdapter(child: _buildTabSection()),
          ],
        ),
      ),
      floatingActionButton: _isVerified ? FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(
            builder: (_) => UploadContentScreen(allowedCategory: _userData?['category'] ?? ''),
          ));
          _loadData();
        },
        backgroundColor: _green,
        icon: const Icon(Icons.upload_rounded, color: Colors.white),
        label: Text('Upload', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)),
      ) : null,
    );
  }

  Widget _buildHeroHeader() {
    final name     = _userData?['name']     ?? 'Artist';
    final category = _userData?['category'] ?? '';
    final phone    = _userData?['phone']    ?? _userData?['phone_number'] ?? '';
    final imageUrl = _userData?['profile_image'] as String?;
    final status   = _userData?['status']   ?? 'pending';

    return SizedBox(
      height: 300,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Background image
          Image.asset(
            'assets/images/imamhussain.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(color: _green),
          ),

          // ── Cinematic gradient: subtle top darkening + strong bottom vignette
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.30, 0.65, 1.0],
                colors: [
                  Colors.black.withOpacity(0.55),
                  Colors.black.withOpacity(0.15),
                  Colors.black.withOpacity(0.45),
                  Colors.black.withOpacity(0.90),
                ],
              ),
            ),
          ),

          // ── Rounded bottom edge clip
          Positioned(
            bottom: 0, left: 0, right: 0,
            child: Container(
              height: 28,
              decoration: const BoxDecoration(
                color: Color(0xFFF4F6F8),
                borderRadius: BorderRadius.only(
                  topLeft:  Radius.circular(32),
                  topRight: Radius.circular(32),
                ),
              ),
            ),
          ),

          // ── UI content
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 68),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // ── Top bar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (Navigator.canPop(context))
                        _glassButton(
                          icon: Icons.arrow_back_ios_new,
                          onTap: () => Navigator.pop(context),
                        )
                      else
                        const SizedBox(width: 44),

                      // Title pill
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withOpacity(0.25), width: 1),
                        ),
                        child: Text(
                          'My Dashboard',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),

                      // Menu button
                      PopupMenuButton<String>(
                        icon: _glassButton(
                          icon: Icons.more_horiz_rounded,
                          size: 22,
                          onTap: null,
                          asWidget: true,
                        ),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        color: Colors.white,
                        elevation: 8,
                        offset: const Offset(0, 48),
                        onSelected: (v) => v == 'logout' ? _logout() : _deleteProfile(),
                        itemBuilder: (_) => [
                          PopupMenuItem(value: 'logout', child: Row(children: [
                            Icon(Icons.logout_rounded, size: 18, color: Colors.grey.shade700),
                            const SizedBox(width: 12),
                            Text('Logout', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black87)),
                          ])),
                          PopupMenuItem(value: 'delete', child: Row(children: [
                            Icon(Icons.delete_forever_rounded, size: 18, color: Colors.red.shade600),
                            const SizedBox(width: 12),
                            Text('Delete Profile', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.red.shade600)),
                          ])),
                        ],
                      ),
                    ],
                  ),

                  // ── Avatar + Info row at bottom
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Tappable avatar with glow ring
                      GestureDetector(
                        onTap: _changePhoto,
                        child: Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            Container(
                              width: 88,
                              height: 88,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF4CAF90), Color(0xFF0B3D2E)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(color: const Color(0xFF0B3D2E).withOpacity(0.5), blurRadius: 16, offset: const Offset(0, 6)),
                                  BoxShadow(color: Colors.white.withOpacity(0.3), blurRadius: 2, spreadRadius: 2),
                                ],
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(3),
                                child: ClipOval(
                                  child: _uploadingPic
                                      ? const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                                      : (imageUrl != null && imageUrl.isNotEmpty
                                          ? Image.network(imageUrl, fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) => const Icon(Icons.person_rounded, color: Colors.white, size: 42))
                                          : Container(
                                              color: const Color(0xFF0B3D2E),
                                              child: const Icon(Icons.person_rounded, color: Colors.white, size: 42),
                                            )),
                                ),
                              ),
                            ),
                            // Camera badge
                            Container(
                              padding: const EdgeInsets.all(5),
                              margin: const EdgeInsets.only(bottom: 2, right: 2),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 4)],
                              ),
                              child: const Icon(Icons.camera_alt_rounded, color: _green, size: 14),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 16),

                      // Name + badges
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              name,
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                                shadows: [Shadow(color: Colors.black.withOpacity(0.5), blurRadius: 8)],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                if (category.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                    margin: const EdgeInsets.only(right: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0B3D2E).withOpacity(0.75),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
                                    ),
                                    child: Text(
                                      category.toUpperCase(),
                                      style: GoogleFonts.inter(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                                    ),
                                  ),
                                _statusBadge(status),
                              ],
                            ),
                            if (phone.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(Icons.phone_rounded, size: 12, color: Colors.white.withOpacity(0.75)),
                                  const SizedBox(width: 5),
                                  Text(
                                    phone,
                                    style: GoogleFonts.inter(
                                      color: Colors.white.withOpacity(0.85),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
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
  }

  /// A frosted-glass icon button used in the header bar.
  Widget _glassButton({
    required IconData icon,
    double size = 16,
    VoidCallback? onTap,
    bool asWidget = false,
  }) {
    final child = GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.18),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.25), width: 1),
        ),
        child: Icon(icon, color: Colors.white, size: size),
      ),
    );
    return child;
  }




  Widget _statusBadge(String status) {
    if (status == 'verified') {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified, color: Colors.blue, size: 16),
        ],
      );
    }

    final Map<String, dynamic> conf = status == 'blocked'
        ? {'color': Colors.redAccent, 'icon': Icons.block_rounded, 'label': 'Blocked'}
        : {'color': Colors.orangeAccent, 'icon': Icons.hourglass_empty_rounded, 'label': 'Pending'};
    final color = conf['color'] as Color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withOpacity(0.5), width: 1)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(conf['icon'] as IconData, color: color, size: 10),
        const SizedBox(width: 4),
        Text(conf['label'] as String, style: GoogleFonts.inter(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
      ]),
    );
  }

  // ── Pending banner ────────────────────────────────────────────────────────
  Widget _buildPendingBanner() => Container(
    margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFFFEBA0))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.hourglass_top_rounded, color: Color(0xFFF59E0B), size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text('Your account is under review. Upload will unlock once the admin approves your profile.',
          style: GoogleFonts.poppins(fontSize: 12, color: const Color(0xFF856404), height: 1.5))),
    ]),
  );

  // ── Stats row ─────────────────────────────────────────────────────────────
  Widget _buildStatsRow() {
    final marsiyaCount = (_contentData?['marsiya_audios'] as List?)?.length ?? 0;
    final nohaCount    = (_contentData?['noha_audios']    as List?)?.length ?? 0;
    final totalViews   = _userData?['total_views'] ?? 0;

    final category = (_userData?['category'] as String? ?? '').toLowerCase();
    final isBoth   = category.contains('both') || (category.contains('zakir') && category.contains('noha'));
    final isZakir  = isBoth || category.contains('zakir');
    final isNoha   = isBoth || category.contains('noha');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 4),
      child: Row(
        children: [
          if (isZakir) ...[
            _statCard('Marsiyas', marsiyaCount.toString(), Icons.library_music_rounded, const Color(0xFFE0F2FE), const Color(0xFF0369A1)),
            const SizedBox(width: 12),
          ],
          if (isNoha) ...[
            _statCard('Nohas', nohaCount.toString(), Icons.mic_rounded, const Color(0xFFF3E8FF), const Color(0xFF7C3AED)),
            const SizedBox(width: 12),
          ],
          _statCard('Views', _formatCount(totalViews), Icons.visibility_rounded, const Color(0xFFE8F5E9), _green),
        ],
      ),
    );
  }

  String _formatCount(int count) {
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    } else if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return count.toString();
  }

  Widget _statCard(String label, String val, IconData icon, Color bgColor, Color iconColor) => Expanded(
    child: Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: iconColor, size: 24),
        ),
        const SizedBox(height: 12),
        Text(val, style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87, height: 1)),
        const SizedBox(height: 4),
        Text(label, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey.shade600)),
      ]),
    ),
  );

  // ── Tabs + content ────────────────────────────────────────────────────────
  Widget _buildTabSection() {
    if (_tabLabels.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(40),
        child: Center(child: Text('No content categories available.', style: GoogleFonts.inter(color: Colors.grey.shade500))),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 100),
      child: Column(
        children: [
          // Elegant Pill-style TabBar
          Container(
            height: 50,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(100),
            ),
            child: TabBar(
              controller: _tabController,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.black54,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              indicator: BoxDecoration(
                color: _green,
                borderRadius: BorderRadius.circular(100),
                boxShadow: [BoxShadow(color: _green.withOpacity(0.3), blurRadius: 4, offset: const Offset(0, 2))],
              ),
              labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14),
              unselectedLabelStyle: GoogleFonts.inter(fontWeight: FontWeight.w500, fontSize: 14),
              tabs: _tabLabels.map((l) => Tab(text: l)).toList(),
            ),
          ),
          const SizedBox(height: 16),
          // Content
          SizedBox(
            height: 480, // slightly taller
            child: TabBarView(
              controller: _tabController,
              children: _tabKeys.map(_buildContentList).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContentList(String key) {
    if (_contentData == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.cloud_off_rounded, size: 48, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(_loadError ?? 'Could not load content.', textAlign: TextAlign.center, style: GoogleFonts.inter(color: Colors.grey.shade500, fontSize: 14)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _loadData,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text('Retry', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
            style: OutlinedButton.styleFrom(
              foregroundColor: _green,
              side: BorderSide(color: _green.withOpacity(0.5)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ]),
      );
    }

    final items = (_contentData![key] as List?) ?? [];

    if (items.isEmpty) {
      return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Colors.grey.shade100, shape: BoxShape.circle),
            child: Icon(Icons.music_note_rounded, size: 48, color: Colors.grey.shade300),
          ),
          const SizedBox(height: 16),
          Text('No ${key == 'marsiya_audios' ? 'Marsiya' : 'Noha'} uploaded yet.',
              style: GoogleFonts.inter(color: Colors.grey.shade500, fontSize: 14, fontWeight: FontWeight.w500)),
          if (_isVerified) ...[
            const SizedBox(height: 8),
            Text('Tap "Upload" below to add your first one!',
                style: GoogleFonts.inter(color: _green.withOpacity(0.8), fontSize: 13, fontWeight: FontWeight.w500)),
          ],
        ]),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(top: 4, bottom: 20),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) => _contentCard(items[i] as Map<String, dynamic>, key),
    );
  }

  Widget _contentCard(Map<String, dynamic> item, String key) {
    final title      = item['title'] as String? ?? 'Untitled';
    final duration   = item['duration'] as String? ?? '';
    final views      = item['views']?.toString() ?? '0';
    final audioUrl   = item['audio_url'] as String? ?? '';
    final id         = item['id']?.toString() ?? '';
    final deleteType = key == 'marsiya_audios' ? 'marsiya_audio' : 'noha_audio';
    final isMarsiya  = key == 'marsiya_audios';
    final color      = isMarsiya ? const Color(0xFF0369A1) : const Color(0xFF7C3AED);
    final bgColor    = isMarsiya ? const Color(0xFFE0F2FE) : const Color(0xFFF3E8FF);

    return GestureDetector(
      onTap: () {
        if (id.isNotEmpty) {
          Navigator.push(context, MaterialPageRoute(
            builder: (_) => isMarsiya ? FullMarsiyaAudioPlay(audioId: id) : FullNohaAudioPlay(nohaId: id),
          ));
        }
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            // Album art placeholder
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(isMarsiya ? Icons.library_music_rounded : Icons.mic_rounded, color: color, size: 26),
            ),
            const SizedBox(width: 14),
            // Title + meta
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 15, color: Colors.black87),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(children: [
                    if (duration.isNotEmpty && duration != '0') ...[
                      Icon(Icons.timer_outlined, size: 12, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      Text(duration, style: GoogleFonts.inter(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
                      const SizedBox(width: 12),
                    ],
                    Icon(Icons.visibility_outlined, size: 12, color: Colors.grey.shade500),
                    const SizedBox(width: 4),
                    Text('$views views', style: GoogleFonts.inter(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
                  ]),
                ],
              ),
            ),
            // Play icon
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
              child: Icon(Icons.play_arrow_rounded, color: color, size: 20),
            ),
            if (_isVerified) ...[
              const SizedBox(width: 6),
              // Delete button
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                icon: Icon(Icons.delete_outline_rounded, color: Colors.red.shade400, size: 22),
                onPressed: () => _confirmDelete(int.tryParse(id) ?? 0, deleteType),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _fmtDate(String raw) {
    if (raw.isEmpty) return '';
    try { final dt = DateTime.parse(raw); return '${dt.day}/${dt.month}/${dt.year}'; }
    catch (_) { return raw; }
  }

  Future<void> _confirmDelete(int id, String type) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete Content', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: Text('Permanently delete this item?', style: GoogleFonts.poppins()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel', style: GoogleFonts.poppins(color: Colors.grey))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: Text('Delete', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final result = await AuthService.deleteContent(contentId: id, type: type);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(result['status'] == 'success' ? 'Deleted successfully.' : result['message'] ?? 'Delete failed.', style: GoogleFonts.poppins()),
      backgroundColor: result['status'] == 'success' ? _green : Colors.red.shade600,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
    if (result['status'] == 'success') _loadData();
  }
}

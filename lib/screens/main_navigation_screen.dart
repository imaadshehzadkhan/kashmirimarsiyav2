import 'package:flutter/material.dart';
import 'package:iconly/iconly.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'home_screen.dart';
import 'marsiya_screen.dart';
import 'noha_screen.dart';
import 'profile_tab_screen.dart';
import 'recorder_screen.dart';
import 'artist_dashboard_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => MainNavigationScreenState();
}

class MainNavigationScreenState extends State<MainNavigationScreen>
    with TickerProviderStateMixin {
  int _currentIndex = 0;

  late final List<AnimationController> _tabCtrl;
  late final AnimationController _rippleCtrl;
  late final AnimationController _fabCtrl;
  bool _fabOpen = false;

  static const Color _green      = Color(0xFF0B3D2E);
  static const Color _greenMid   = Color(0xFF0A5C3C);
  static const double _navH      = 64.0;

  @override
  void initState() {
    super.initState();
    _tabCtrl = List.generate(4, (_) => AnimationController(vsync: this, duration: const Duration(milliseconds: 500)));
    _rippleCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _fabCtrl    = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
    _tabCtrl[_currentIndex].forward();
  }

  @override
  void dispose() {
    for (final c in _tabCtrl) c.dispose();
    _rippleCtrl.dispose();
    _fabCtrl.dispose();
    super.dispose();
  }

  void changeTab(int i) { if (i >= 0 && i < 4) _switchTab(i); }

  void _switchTab(int i) {
    if (i == _currentIndex) return;
    _tabCtrl[_currentIndex].reverse();
    setState(() => _currentIndex = i);
    _rippleCtrl.reset(); _rippleCtrl.forward();
    _tabCtrl[i].reset(); _tabCtrl[i].forward();
  }

  late final List<Widget> _screens = [
    const HomeScreen(),
    const MarsiyaScreen(),
    const NohaScreen(),
    const ProfileTabScreen(),
  ];

  // ── FAB ──────────────────────────────────────────────────────────────────────
  void _toggleFab() {
    setState(() => _fabOpen = !_fabOpen);
    if (_fabOpen) _fabCtrl.forward(); else _fabCtrl.reverse();
  }

  void _openRecorder(String type) {
    setState(() => _fabOpen = false);
    _fabCtrl.reverse();
    Navigator.push(context, MaterialPageRoute(builder: (_) => RecorderScreen(type: type)));
  }

  // Returns the record options based on user category
  List<Map<String, dynamic>> _recordOptions(String category) {
    final isBoth   = category.contains('both')  || (category.contains('zakir') && category.contains('noha'));
    final isZakir  = category.contains('zakir');
    final isNoha   = category.contains('noha');

    if (isBoth) {
      return [
        {'label': 'Record Marsiya', 'type': 'marsiya_audio', 'icon': Icons.mic_rounded,       'color': const Color(0xFF0369A1)},
        {'label': 'Record Noha',    'type': 'noha_audio',    'icon': Icons.equalizer_rounded,  'color': const Color(0xFF7C3AED)},
      ];
    } else if (isZakir) {
      return [{'label': 'Record Marsiya', 'type': 'marsiya_audio', 'icon': Icons.mic_rounded, 'color': const Color(0xFF0369A1)}];
    } else if (isNoha) {
      return [{'label': 'Record Noha', 'type': 'noha_audio', 'icon': Icons.equalizer_rounded, 'color': const Color(0xFF7C3AED)}];
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final auth        = context.watch<AuthProvider>();
    final isVerified  = auth.status == AuthStatus.verified;
    final category    = auth.userCategory;
    final options     = _recordOptions(category);

    return Scaffold(
      drawer: _buildDrawer(isVerified),
      drawerEnableOpenDragGesture: false,
      body: Stack(
        children: [
          IndexedStack(index: _currentIndex, children: _screens),

          // Backdrop when FAB open
          if (_fabOpen && isVerified)
            Positioned.fill(
              child: GestureDetector(
                onTap: _toggleFab,
                child: Container(color: Colors.black.withOpacity(0.4)),
              ),
            ),

          // FAB option pills
          if (isVerified && options.isNotEmpty)
            AnimatedBuilder(
              animation: _fabCtrl,
              builder: (_, __) => _buildFabOptions(options, _fabCtrl.value),
            ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, -2))],
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: _navH,
            child: Row(
              children: [
                _navItem(0, IconlyBold.home,    IconlyLight.home,    'Home'),
                _navItem(1, Icons.menu_book_rounded, Icons.menu_book_rounded, 'Marsiya'),

                // ── + FAB slot (centre of nav bar, only for verified users) ──
                if (isVerified && options.isNotEmpty)
                  Expanded(
                    child: Center(
                      child: GestureDetector(
                        onTap: _toggleFab,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 52, height: 52,
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _fabOpen ? Colors.red.shade600 : _green,
                            boxShadow: [
                              BoxShadow(
                                color: (_fabOpen ? Colors.red : _green).withOpacity(0.4),
                                blurRadius: 12, offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: AnimatedRotation(
                            turns: _fabOpen ? 0.125 : 0,
                            duration: const Duration(milliseconds: 220),
                            child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
                          ),
                        ),
                      ),
                    ),
                  ),

                _navItem(2, IconlyBold.play,    IconlyLight.play,    'Noha'),
                _navItem(3, IconlyBold.profile, IconlyLight.profile, 'Profile'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // FAB pill options
  Widget _buildFabOptions(List<Map<String, dynamic>> options, double t) {
    final bottom = MediaQuery.of(context).padding.bottom + _navH + 14;
    return Positioned(
      bottom: bottom, left: 0, right: 0,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: options.asMap().entries.map((e) {
            final delay = e.key * 0.12;
            final tv = ((t - delay) / (1 - delay)).clamp(0.0, 1.0);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Transform.translate(
                offset: Offset(0, 20 * (1 - tv)),
                child: Opacity(
                  opacity: tv,
                  child: GestureDetector(
                    onTap: () => _openRecorder(e.value['type'] as String),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                      decoration: BoxDecoration(
                        color: e.value['color'] as Color,
                        borderRadius: BorderRadius.circular(50),
                        boxShadow: [BoxShadow(
                          color: (e.value['color'] as Color).withOpacity(0.5),
                          blurRadius: 16, offset: const Offset(0, 6),
                        )],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(e.value['icon'] as IconData, color: Colors.white, size: 20),
                          const SizedBox(width: 10),
                          Text(
                            e.value['label'] as String,
                            style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _navItem(int idx, IconData active, IconData inactive, String label) {
    final sel = _currentIndex == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => _switchTab(idx),
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: sel ? _green.withOpacity(0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(sel ? active : inactive, color: sel ? _green : Colors.grey.shade400, size: 24),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                color: sel ? _green : Colors.grey.shade500,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }

  // ── Auth-aware side drawer ────────────────────────────────────────────────────
  Widget _buildDrawer(bool isVerified) {
    return Drawer(
      child: Container(
        color: Colors.white,
        child: Column(
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_green, _greenMid]),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: const CircleAvatar(
                      radius: 34,
                      backgroundColor: Colors.white,
                      child: Icon(Icons.menu_book_rounded, color: _green, size: 32),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('Kashmiri Marsiya', style: GoogleFonts.poppins(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
            ),

            _drawerItem(IconlyBold.home, 'Home', 0),
            _drawerItem(Icons.menu_book_rounded, 'Marsiya', 1),
            _drawerItem(IconlyBold.voice, 'Noha', 2),

            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Divider()),

            // ── Auth-aware card ──────────────────────────────────────────
            if (!isVerified)
              _authCard(
                icon: Icons.person_add_rounded,
                label: 'Create / Login Profile',
                sub: 'Join as a Zakir or Noha Khan',
                color: _green,
                onTap: () { Navigator.pop(context); _switchTab(3); },
              )
            else
              _authCard(
                icon: Icons.dashboard_rounded,
                label: 'My Dashboard',
                sub: 'Manage & upload your content',
                color: const Color(0xFF0369A1),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ArtistDashboardScreen()));
                },
              ),

            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Divider()),

            _drawerItem(IconlyLight.info_circle, 'About Us', -1),
            _drawerItem(IconlyLight.message, 'Contact Us', -2),
            _drawerItem(IconlyLight.heart, 'Favorites', -3),
            _drawerItem(IconlyLight.user_1, 'Community', -4),
            _drawerItem(IconlyLight.time_circle, 'History', -5),

            const Spacer(),

            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [_green, _greenMid]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(IconlyBold.star, color: Colors.white, size: 18),
                  const SizedBox(width: 12),
                  Text('Rate our app', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 14)),
                  const Spacer(),
                  const Icon(IconlyLight.arrow_right, color: Colors.white, size: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _authCard({required IconData icon, required String label, required String sub, required Color color, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: color.withOpacity(0.07),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withOpacity(0.18)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 13, color: color)),
                    Text(sub, style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade500)),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _drawerItem(IconData icon, String title, int index) {
    final sel = index == _currentIndex && index >= 0;
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          gradient: sel ? const LinearGradient(colors: [_green, _greenMid]) : null,
          color: sel ? null : const Color(0xFFE8F5EE),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: sel ? Colors.white : _green, size: 16),
      ),
      title: Text(title, style: GoogleFonts.poppins(color: sel ? _green : Colors.grey[800], fontWeight: sel ? FontWeight.w600 : FontWeight.w500, fontSize: 12)),
      trailing: Icon(Icons.arrow_forward_ios, color: sel ? _green : Colors.grey.shade400, size: 14),
      onTap: () {
        Navigator.pop(context);
        if (index >= 0) {
          _switchTab(index);
        } else {
          switch (index) {
            case -1: Navigator.pushNamed(context, '/about'); break;
            case -2: Navigator.pushNamed(context, '/contact'); break;
            case -3: Navigator.pushNamed(context, '/favorites'); break;
            case -4: Navigator.pushNamed(context, '/community'); break;
            case -5: Navigator.pushNamed(context, '/history'); break;
          }
        }
      },
    );
  }
}

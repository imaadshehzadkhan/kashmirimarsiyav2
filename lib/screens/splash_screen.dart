import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/home_data_cache.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double>  _fadeAnim;
  late Animation<double>  _scaleAnim;
  late Animation<double>  _rotateAnim;

  // Progress label shown below the spinner
  String _statusText = 'Loading…';

  static const _green1 = Color(0xFF0B3D2E);
  static const _green2 = Color(0xFF083D28);

  @override
  void initState() {
    super.initState();

    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl,
          curve: const Interval(0.15, 0.7, curve: Curves.easeInOut)),
    );

    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.6, end: 1.08), weight: 60),
      TweenSequenceItem(tween: Tween(begin: 1.08, end: 1.0),  weight: 40),
    ]).animate(CurvedAnimation(parent: _ctrl,
        curve: const Interval(0.15, 0.75, curve: Curves.easeOut)));

    _rotateAnim = Tween<double>(begin: -0.04, end: 0.0).animate(
      CurvedAnimation(parent: _ctrl,
          curve: const Interval(0.0, 0.55, curve: Curves.easeOut)),
    );

    _ctrl.forward();
    _loadAndNavigate();
  }

  Future<void> _loadAndNavigate() async {
    // Let the logo finish its entrance animation (~1.2 s) while we
    // simultaneously pre-fetch all home-screen data in the background.
    final fetchFuture = _fetchWithStatus();

    // Minimum splash duration so the logo doesn't just flash
    final minDuration = Future.delayed(const Duration(milliseconds: 2200));

    // Wait for both — whichever takes longer
    await Future.wait([fetchFuture, minDuration]);

    if (mounted) {
      Navigator.pushReplacementNamed(context, '/mainNav');
    }
  }

  Future<void> _fetchWithStatus() async {
    _setStatus('Fetching content…');
    await HomeDataCache.instance.preload();
    _setStatus('Almost there…');
  }

  void _setStatus(String s) {
    if (mounted) setState(() => _statusText = s);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        return Scaffold(
          backgroundColor: _green1,
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_green1, _green2],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: RotationTransition(
                    turns: _rotateAnim,
                    child: ScaleTransition(
                      scale: _scaleAnim,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // ── Logo ──
                          Container(
                            width: 150,
                            height: 150,
                            decoration: BoxDecoration(
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.18),
                                  blurRadius: 24,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                            child: Image.asset('assets/images/logo.png'),
                          ),
                          const SizedBox(height: 30),

                          // ── App name ──
                          Text(
                            'Kashmiri Marsiya',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 8),

                          // ── Tagline ──
                          FadeTransition(
                            opacity: Tween<double>(begin: 0, end: 1).animate(
                              CurvedAnimation(parent: _ctrl,
                                  curve: const Interval(0.55, 1.0,
                                      curve: Curves.easeIn)),
                            ),
                            child: Text(
                              'Elegance in Poetry',
                              style: GoogleFonts.poppins(
                                color: Colors.white60,
                                fontSize: 13,
                                fontWeight: FontWeight.w300,
                                letterSpacing: 2.5,
                              ),
                            ),
                          ),

                          const SizedBox(height: 56),

                          // ── Spinner + status ──
                          SizedBox(
                            width: 36,
                            height: 36,
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white.withOpacity(0.75)),
                              strokeWidth: 2.2,
                            ),
                          ),
                          const SizedBox(height: 16),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            child: Text(
                              _statusText,
                              key: ValueKey(_statusText),
                              style: GoogleFonts.poppins(
                                color: Colors.white38,
                                fontSize: 12,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Skeleton loading screen shown while the home screen fetches its data.
/// Background is dark green so there is no white flash between the splash
/// screen and the real content.
class SkeletonLoader extends StatelessWidget {
  const SkeletonLoader({super.key});

  // ── colour tokens matching home_screen.dart ──────────────────────────────
  static const _green1 = Color(0xFF021A0E);
  static const _green2 = Color(0xFF0B3D2E);
  static const _green3 = Color(0xFF0F5235);
  static const _shimBase = Color(0xFF0D4A30);
  static const _shimHigh = Color(0xFF1A7A50);
  static const _lightBg  = Color(0xFFF8F9FA);

  @override
  Widget build(BuildContext context) {
    return Container(
      // Dark green background so nothing shows white while loading
      color: _green1,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeaderSkeleton(context),
            // Light section starts right after the header
            Container(
              color: _lightBg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  _buildQuickAccessSkeleton(),
                  const SizedBox(height: 24),
                  _buildArtistRowSkeleton(),
                  const SizedBox(height: 24),
                  _buildFeaturedCardSkeleton(),
                  const SizedBox(height: 24),
                  _buildGridSkeleton(),
                  const SizedBox(height: 60),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Spotify-style header skeleton ─────────────────────────────────────────
  Widget _buildHeaderSkeleton(BuildContext context) {
    final sw = MediaQuery.of(context).size.width;
    final statusH = MediaQuery.of(context).padding.top;

    return Container(
      // Exactly mirrors the gradient of the real header
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_green1, Color(0xFF06291A), _green2, _green3],
          stops: [0.0, 0.3, 0.65, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      padding: EdgeInsets.only(
        top: statusH + 10,
        left: 4,
        right: 4,
        bottom: 44, // space for the floating search bar
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Top bar: menu | logo+name | bell ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                _greenShimmer(26, 26, radius: 6),
                const Spacer(),
                _greenShimmer(140, 18, radius: 9),
                const Spacer(),
                _greenShimmer(26, 26, radius: 13),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── Greeting + title ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _greenShimmer(100, 12, radius: 6),
                const SizedBox(height: 8),
                _greenShimmer(sw * 0.65, 22, radius: 10),
                const SizedBox(height: 10),
                _greenShimmer(48, 2, radius: 2), // gold accent line placeholder
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── Category chips ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                _chipSkeleton(active: true),
                const SizedBox(width: 8),
                _chipSkeleton(),
                const SizedBox(width: 8),
                _chipSkeleton(),
                const SizedBox(width: 8),
                _chipSkeleton(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipSkeleton({bool active = false}) {
    return Shimmer.fromColors(
      baseColor: active ? const Color(0xFF1DB954).withOpacity(0.5) : _shimBase,
      highlightColor: active ? const Color(0xFF1DB954).withOpacity(0.8) : _shimHigh,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF1DB954) : _shimBase,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Container(width: active ? 24 : 52, height: 12, color: Colors.white),
      ),
    );
  }

  // ── Section skeletons (light background) ─────────────────────────────────

  Widget _buildQuickAccessSkeleton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _lightShimmer(110, 14, radius: 7),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _lightShimmer(double.infinity, 64, radius: 14)),
              const SizedBox(width: 12),
              Expanded(child: _lightShimmer(double.infinity, 64, radius: 14)),
              const SizedBox(width: 12),
              Expanded(child: _lightShimmer(double.infinity, 64, radius: 14)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildArtistRowSkeleton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _lightShimmer(140, 14, radius: 7),
              const Spacer(),
              _lightShimmer(50, 12, radius: 6),
            ],
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Row(
              children: List.generate(5, (i) => Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Column(
                  children: [
                    _lightShimmer(70, 70, radius: 35),
                    const SizedBox(height: 6),
                    _lightShimmer(60, 11, radius: 6),
                  ],
                ),
              )),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturedCardSkeleton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _lightShimmer(130, 14, radius: 7),
          const SizedBox(height: 10),
          _lightShimmer(double.infinity, 160, radius: 20),
        ],
      ),
    );
  }

  Widget _buildGridSkeleton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _lightShimmer(80, 14, radius: 7),
          const SizedBox(height: 10),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.05,
            children: List.generate(6, (_) => _lightShimmer(
              double.infinity, double.infinity, radius: 14,
            )),
          ),
        ],
      ),
    );
  }

  // ── Shimmer helpers ───────────────────────────────────────────────────────

  /// For the dark green header area
  Widget _greenShimmer(double w, double h, {double radius = 4}) {
    return Shimmer.fromColors(
      baseColor: _shimBase,
      highlightColor: _shimHigh,
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: _shimBase,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }

  /// For the light background sections
  Widget _lightShimmer(double w, double h, {double radius = 4}) {
    return Shimmer.fromColors(
      baseColor: const Color(0xFFE0E0E0),
      highlightColor: const Color(0xFFF5F5F5),
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

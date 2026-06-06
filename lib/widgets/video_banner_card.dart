import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import '../models/poster_item.dart';

class VideoBannerCard extends StatefulWidget {
  const VideoBannerCard({super.key, required this.poster});

  final PosterItem poster;

  @override
  State<VideoBannerCard> createState() => _VideoBannerCardState();
}

class _VideoBannerCardState extends State<VideoBannerCard> {
  static const Color primaryColor = Color(0xFF0B3D2E);

  VideoPlayerController? _controller;
  bool _isPlaying = false;
  bool _isInitialized = false;
  bool _isLoading = false;

  Future<void> _initAndPlay() async {
    if (_isLoading || widget.poster.videoUrl == null) return;
    setState(() => _isLoading = true);
    try {
      _controller = VideoPlayerController.networkUrl(
        Uri.parse(widget.poster.videoUrl!),
      );
      await _controller!.initialize();
      _controller!.addListener(() {
        if (mounted) setState(() {});
      });
      await _controller!.play();
      if (mounted) {
        setState(() {
          _isInitialized = true;
          _isPlaying = true;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _togglePlay() {
    if (_controller == null) {
      _initAndPlay();
      return;
    }
    if (_controller!.value.isPlaying) {
      _controller!.pause();
      setState(() => _isPlaying = false);
    } else {
      _controller!.play();
      setState(() => _isPlaying = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Colors.black,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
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
            // Video player or gradient thumbnail
            if (_isInitialized && _controller != null)
              FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _controller!.value.size.width,
                  height: _controller!.value.size.height,
                  child: VideoPlayer(_controller!),
                ),
              )
            else
              _buildThumbnail(),

            // Dim overlay when paused / not playing
            if (!_isPlaying)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withOpacity(0.25),
                        Colors.black.withOpacity(0.55),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),

            // Tap layer — play / pause
            GestureDetector(
              onTap: _togglePlay,
              behavior: HitTestBehavior.opaque,
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _isLoading
                      ? Container(
                          key: const ValueKey('loading'),
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(14),
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          ),
                        )
                      : _isPlaying
                          ? const SizedBox.shrink(key: ValueKey('playing'))
                          : Container(
                              key: const ValueKey('paused'),
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.92),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.3),
                                    blurRadius: 14,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: primaryColor,
                                size: 32,
                              ),
                            ),
                ),
              ),
            ),

            // PODCAST badge (top-left)
            if (!_isPlaying)
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.podcasts_rounded,
                          color: Colors.white, size: 11),
                      const SizedBox(width: 4),
                      Text(
                        'PODCAST',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Title (bottom-left) when not playing
            if (!_isPlaying && widget.poster.title.isNotEmpty)
              Positioned(
                bottom: 14,
                left: 14,
                right: 14,
                child: Text(
                  widget.poster.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    shadows: [
                      Shadow(
                        color: Colors.black.withOpacity(0.6),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),

            // Progress bar at the very bottom while playing
            if (_isInitialized && _controller != null)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: VideoProgressIndicator(
                  _controller!,
                  allowScrubbing: true,
                  padding: EdgeInsets.zero,
                  colors: VideoProgressColors(
                    playedColor: Colors.white,
                    backgroundColor: Colors.white.withOpacity(0.25),
                    bufferedColor: Colors.white.withOpacity(0.45),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildThumbnail() {
    if (widget.poster.imageUrl.isNotEmpty) {
      return Image.network(
        widget.poster.imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _gradientThumbnail(),
      );
    }
    return _gradientThumbnail();
  }

  Widget _gradientThumbnail() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B3D2E), Color(0xFF1A7A4A), Color(0xFF0A3D2E)],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.podcasts_rounded,
          color: Colors.white.withOpacity(0.35),
          size: 48,
        ),
      ),
    );
  }
}

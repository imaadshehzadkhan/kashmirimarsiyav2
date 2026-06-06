import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconly/iconly.dart';
import 'package:video_player/video_player.dart';

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

class PodcastItem {
  final String titleEn;
  final String titleUr;
  final String description;
  final String duration;
  final String videoUrl;
  final String thumbnailUrl;

  const PodcastItem({
    required this.titleEn,
    required this.titleUr,
    required this.description,
    required this.duration,
    required this.videoUrl,
    this.thumbnailUrl = '',
  });
}

// ---------------------------------------------------------------------------
// Dummy data  — swap out videoUrl / thumbnailUrl once API key is available
// ---------------------------------------------------------------------------

const List<PodcastItem> _dummyPodcasts = [
  PodcastItem(
    titleEn: 'Kashmiri Marsiya — Episode 1',
    titleUr: 'کشمیری مرثیہ — قسط اول',
    description: 'An introduction to the art and tradition of Kashmiri Marsiya recitation.',
    duration: '24:35',
    videoUrl:
        'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
  ),
  PodcastItem(
    titleEn: 'The Tradition of Marsiya — Episode 2',
    titleUr: 'مرثیہ خوانی کی روایت — قسط دوم',
    description: 'Exploring the rich literary heritage of Kashmiri elegies.',
    duration: '31:12',
    videoUrl:
        'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
  ),
  PodcastItem(
    titleEn: 'Poetry & Literature — Episode 3',
    titleUr: 'شعر و ادب — قسط سوم',
    description: 'A deep dive into the literary dimensions of Kashmiri Marsiya.',
    duration: '18:45',
    videoUrl:
        'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
  ),
  PodcastItem(
    titleEn: 'Renowned Reciters — Episode 4',
    titleUr: 'مشہور مرثیہ خوان — قسط چہارم',
    description: 'Featuring the most celebrated Marsiya reciters of Kashmir.',
    duration: '42:20',
    videoUrl:
        'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/SubaruOutbackOnStreetAndDirt.mp4',
  ),
];

// ---------------------------------------------------------------------------
// Gradient colours per card index
// ---------------------------------------------------------------------------

const List<List<Color>> _cardGradients = [
  [Color(0xFF0B3D2E), Color(0xFF1A7A4A)],
  [Color(0xFF0A3D5C), Color(0xFF1A5A7A)],
  [Color(0xFF3D0B2E), Color(0xFF7A1A5A)],
  [Color(0xFF3D2E0B), Color(0xFF7A5A1A)],
];

// ---------------------------------------------------------------------------
// Marsiya Podcasts Screen
// ---------------------------------------------------------------------------

class MarsiyaPodcastsScreen extends StatelessWidget {
  const MarsiyaPodcastsScreen({super.key});

  static const Color _primary = Color(0xFF0B3D2E);
  static const Color _bg = Color(0xFFF5F5F7);
  static const Color _textDark = Color(0xFF212121);
  static const Color _textMedium = Color(0xFF757575);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(0),
        child: AppBar(backgroundColor: _bg, elevation: 0),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Top bar ──────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.only(top: 10, left: 16, right: 16),
            child: Row(
              children: [
                _backButton(context),
                Expanded(
                  child: Center(
                    child: Text(
                      'Marsiya Podcasts',
                      style: GoogleFonts.poppins(
                        color: _textDark,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 36),
              ],
            ),
          ),

          // ── Section header ───────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.podcasts_rounded,
                      color: _primary, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ویڈیو پوڈکاسٹ',
                        style: GoogleFonts.poppins(
                          color: _primary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Watch & listen to Kashmiri Marsiya discussions',
                        style: GoogleFonts.poppins(
                          color: _textMedium,
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Browse heading ───────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                    color: _primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'All Episodes',
                  style: GoogleFonts.nunitoSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),

          // ── List ─────────────────────────────────────────────────────────
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              physics: const BouncingScrollPhysics(),
              itemCount: _dummyPodcasts.length,
              itemBuilder: (context, index) =>
                  _PodcastCard(podcast: _dummyPodcasts[index], index: index),
            ),
          ),
        ],
      ),
    );
  }

  Widget _backButton(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: _primary.withOpacity(0.1),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IconButton(
        icon: const Icon(IconlyLight.arrow_left_2,
            color: _primary, size: 18),
        padding: EdgeInsets.zero,
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Podcast card widget
// ---------------------------------------------------------------------------

class _PodcastCard extends StatelessWidget {
  const _PodcastCard({required this.podcast, required this.index});

  final PodcastItem podcast;
  final int index;

  static const Color _primary = Color(0xFF0B3D2E);
  static const Color _textDark = Color(0xFF212121);
  static const Color _textMedium = Color(0xFF757575);

  List<Color> get _gradient =>
      _cardGradients[index % _cardGradients.length];

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => _VideoPlayerScreen(
              title: podcast.titleEn,
              videoUrl: podcast.videoUrl,
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail ─────────────────────────────────────────────
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(18)),
              child: SizedBox(
                height: 165,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Background gradient
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: _gradient,
                        ),
                      ),
                    ),
                    // Decorative circles
                    Positioned(
                      right: -30,
                      top: -30,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.07),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -20,
                      bottom: -20,
                      child: Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.05),
                        ),
                      ),
                    ),
                    // Play circle
                    Center(
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.18),
                          border: Border.all(
                              color: Colors.white.withOpacity(0.5),
                              width: 1.5),
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                      ),
                    ),
                    // Duration badge
                    Positioned(
                      bottom: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          podcast.duration,
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    // PODCAST badge
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _primary,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.podcasts_rounded,
                                color: Colors.white, size: 10),
                            const SizedBox(width: 3),
                            Text(
                              'PODCAST',
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Info section ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    podcast.titleEn,
                    style: GoogleFonts.poppins(
                      color: _textDark,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    podcast.titleUr,
                    style: GoogleFonts.notoNastaliqUrdu(
                      color: _primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    textDirection: TextDirection.rtl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    podcast.description,
                    style: GoogleFonts.poppins(
                      color: _textMedium,
                      fontSize: 11,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Full-screen video player screen
// ---------------------------------------------------------------------------

class _VideoPlayerScreen extends StatefulWidget {
  const _VideoPlayerScreen({required this.title, required this.videoUrl});

  final String title;
  final String videoUrl;

  @override
  State<_VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<_VideoPlayerScreen> {
  static const Color _primary = Color(0xFF0B3D2E);

  late final VideoPlayerController _controller;
  bool _isInitialized = false;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    _controller =
        VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
    await _controller.initialize();
    if (mounted) {
      setState(() => _isInitialized = true);
      _controller.play();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleControls() =>
      setState(() => _showControls = !_showControls);

  void _togglePlay() {
    _controller.value.isPlaying
        ? _controller.pause()
        : _controller.play();
    setState(() {});
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar ────────────────────────────────────────────────
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(IconlyLight.arrow_left_2,
                          color: Colors.white, size: 18),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),

            // Video player ────────────────────────────────────────────
            Expanded(
              child: GestureDetector(
                onTap: _toggleControls,
                behavior: HitTestBehavior.opaque,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (_isInitialized)
                      Center(
                        child: AspectRatio(
                          aspectRatio: _controller.value.aspectRatio,
                          child: VideoPlayer(_controller),
                        ),
                      )
                    else
                      const Center(
                        child: CircularProgressIndicator(
                            color: Colors.white),
                      ),
                    if (_showControls && _isInitialized)
                      GestureDetector(
                        onTap: _togglePlay,
                        child: Container(
                          width: 66,
                          height: 66,
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.45),
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.white.withOpacity(0.5),
                                width: 1.5),
                          ),
                          child: Icon(
                            _controller.value.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 36,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Progress + time ─────────────────────────────────────────
            if (_isInitialized)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  children: [
                    VideoProgressIndicator(
                      _controller,
                      allowScrubbing: true,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      colors: VideoProgressColors(
                        playedColor: _primary,
                        backgroundColor: Colors.white.withOpacity(0.2),
                        bufferedColor: Colors.white.withOpacity(0.4),
                      ),
                    ),
                    ValueListenableBuilder<VideoPlayerValue>(
                      valueListenable: _controller,
                      builder: (_, v, __) => Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_fmt(v.position),
                              style: GoogleFonts.poppins(
                                  color: Colors.white60, fontSize: 11)),
                          Text(_fmt(v.duration),
                              style: GoogleFonts.poppins(
                                  color: Colors.white60, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

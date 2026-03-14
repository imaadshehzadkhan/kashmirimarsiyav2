import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_session/audio_session.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:marquee/marquee.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:path_provider/path_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconly/iconly.dart';
import 'dart:io';
import 'dart:math' as math;

// Import the persistent mini player notifier.
import '../widgets/persistent_mini_player.dart';
import '../services/view_tracking_service.dart';

// Import additional screens for bottom navigation.

/// Global audio player instance to persist playback.
final AudioPlayer globalAudioPlayer = AudioPlayer();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  await (await AudioSession.instance).configure(
    const AudioSessionConfiguration.music(),
  );
  runApp(const MarsiyaAudioApp());
}

class MarsiyaAudioApp extends StatelessWidget {
  const MarsiyaAudioApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Marsiya Audio Player',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF0B3D2E),
        secondary: Color(0xFF0A5C3C),
        surface: Colors.white,
        onPrimary: Colors.white,
      ),
      textTheme: GoogleFonts.poppinsTextTheme(),
      sliderTheme: SliderThemeData(
        activeTrackColor: const Color(0xFF0B3D2E),
        inactiveTrackColor: Colors.grey.shade200,
        thumbColor: const Color(0xFF0B3D2E),
        trackHeight: 3.0,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
      ),
    ),
    home: const FullMarsiyaAudioPlay(audioId: "13"),
  );
}

class FullMarsiyaAudioPlay extends StatefulWidget {
  final String audioId;
  final bool autoPlay;
  const FullMarsiyaAudioPlay({
    super.key,
    required this.audioId,
    this.autoPlay = false,
  });
  @override
  State<FullMarsiyaAudioPlay> createState() => _FullMarsiyaAudioPlayState();
}

class _FullMarsiyaAudioPlayState extends State<FullMarsiyaAudioPlay>
    with TickerProviderStateMixin {
  final AudioPlayer _player = globalAudioPlayer;
  late TabController _tabCtrl;
  late AnimationController _animCtrl;
  late AnimationController _rotationCtrl;

  static const Color _accent = Color(0xFF0B3D2E);
  static const Color _accentLight = Color(0xFF0A5C3C);
  static const Color _accentGlow = Color(0xFF15A06B);

  bool isPlaying = false, isLoading = true, isWaiting = false, isLoop = false;
  String title = "Loading...",
      errorMsg = "",
      author = "",
      dateUploaded = "",
      durationStr = "",
      views = "0";
  String imageUrl =
          'https://marsiyaapp.site/uploads/default_art.png', // default image
      audioUrl = '';
  String? pdfUrl;
  Duration _duration = Duration.zero, _position = Duration.zero;
  double? _dragValue;
  late Widget _lyricsTab;

  // Variables for recommendation data.
  List<dynamic> recommendedSongs = [];
  int currentIndex = -1;

  // Flag to indicate if this screen is being replaced (via next/previous navigation)
  bool _isReplaced = false;

  // Flag to track if view has been counted for this audio session
  bool _viewCounted = false;

  @override
  void initState() {
    super.initState();
    print(
      '🚀 Marsiya Player InitState: _viewCounted=$_viewCounted, audioId=${widget.audioId}',
    );
    // Hide persistent mini-player on this full-screen player.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      showPersistentMiniPlayerNotifier.value = false;
    });
    _tabCtrl = TabController(length: 2, vsync: this);
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _rotationCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _lyricsTab = const Center(child: CircularProgressIndicator());
    fetchAudioData().then((_) {
      print("fetchAudioData completed, calling _setupAudio");

      // ✅ Count view immediately when screen opens (only once per session)
      if (!_viewCounted && widget.audioId.isNotEmpty) {
        print(
          '🎯 Counting view immediately for Marsiya audioId: ${widget.audioId}',
        );
        _viewCounted = true;
        _trackMarsiyaView();
      }

      _setupAudio().then((_) {
        print("_setupAudio completed, calling fetchRecommendations");
        fetchRecommendations();
      });
    });
    _player.durationStream.listen((d) {
      print("Duration changed: ${d?.toString() ?? 'null'}");
      if (mounted) setState(() => _duration = d ?? Duration.zero);
    });

    _player.positionStream.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _player.playerStateStream.listen((state) {
      if (!mounted) return;
      setState(() {
        isPlaying = state.playing;
        if (state.processingState != ProcessingState.loading) isWaiting = false;
        isPlaying ? _animCtrl.forward() : _animCtrl.reverse();
        if (isPlaying) {
          _rotationCtrl.repeat();
        } else {
          _rotationCtrl.stop();
        }
        if (state.processingState == ProcessingState.completed && !isLoop) {
          // When the current audio completes, play the next track automatically.
          _playNext();
        }
      });
    });
  }

  @override
  void dispose() {
    // Only re-enable the mini-player if this screen is not being replaced.
    if (!_isReplaced) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Ensure mini-player visibility is set to true and force a check of active player
        showPersistentMiniPlayerNotifier.value = true;

        // Make sure the mini-player knows we have active content
        if (_player.audioSource != null) {
          showMiniPlayer();
          print("Re-enabling mini-player for Marsiya content");
        }
      });
    }
    _tabCtrl.dispose();
    _animCtrl.dispose();
    _rotationCtrl.dispose();

    super.dispose();
  }

  Future<void> _setupAudio() async {
    final state = _player.processingState;

    // If already loading or ready (buffering/ready/completed) for the SAME audio — do nothing
    if (state == ProcessingState.loading ||
        state == ProcessingState.buffering ||
        state == ProcessingState.ready ||
        state == ProcessingState.completed) {
      final currentSource = _player.audioSource;
      if (currentSource is UriAudioSource) {
        final currentTag = currentSource.tag as Map<String, dynamic>?;
        if (currentTag?['audioId'] == widget.audioId) {
          print("Audio already loaded/loading for ID: ${widget.audioId} — skipping");
          return;
        }
      }
    }

    // Player is idle OR it is loading/ready but for a DIFFERENT audio — reload
    print("Setting up audio for ID: ${widget.audioId}");
    print("Audio URL: $audioUrl");

    if (audioUrl.isNotEmpty) {
      try {
        coordPlayerPlayback(false);
        print("Loading audio source: $audioUrl");
        await _player.setAudioSource(
          AudioSource.uri(
            Uri.parse(audioUrl),
            tag: {'audioId': widget.audioId.toString()},
          ),
        );
        print("Audio source loaded successfully");
        await (await AudioSession.instance).setActive(true);
        print("Audio session activated");
        if (widget.autoPlay) {
          print("Auto-playing audio");
          await _player.play();
          if (mounted) setState(() => isWaiting = true);
        }
        print("Audio setup completed");
      } catch (e) {
        print("Audio setup error: $e");
        if (mounted) setState(() => errorMsg = "Audio Setup Error: $e");
      }
    } else {
      print("Audio URL is empty!");
      if (mounted) setState(() => errorMsg = "No audio URL provided");
    }
  }


  Future<void> fetchAudioData() async {
    try {
      final res = await http.get(
        Uri.parse(
          "https://marsiyaapp.site/api/get_marsiya_audio_byId.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&audio_id=${widget.audioId}",
        ),
      );
      if (res.statusCode == 200) {
        final jsonData = json.decode(res.body);
        if (jsonData['status'] == 'success') {
          final data = jsonData['data'];
          String tempAuthor =
              data['manual_author']?.toString().isNotEmpty == true
                  ? data['manual_author']
                  : data['author_name']?.toString().isNotEmpty == true
                  ? data['author_name']
                  : data['author_id'] != null
                  ? await fetchAuthorName(data['author_id'])
                  : 'Unknown Artist';
          if (mounted) {
            setState(() {
              title = data['title'] ?? 'Audio';
              author = tempAuthor;
              if ((data['image_url']?.toString() ?? '').isNotEmpty) {
                imageUrl = data['image_url'];
              }
              audioUrl = data['audio_url'] ?? '';
              views = data['views'] != null ? data['views'].toString() : '0';
              pdfUrl = data['pdf_url'] ?? data['lyrics_pdf'];
              dateUploaded =
                  data['uploaded_date'] != null
                      ? (DateTime.tryParse(
                            data['uploaded_date'],
                          )?.let((d) => DateFormat('MMM d, yyyy').format(d)) ??
                          data['uploaded_date'])
                      : '';
              durationStr = data['duration'] ?? '';
              isLoading = false;
            });

            print("Fetched audio data:");
            print("Title: $title");
            print("Author: $author");
            print("Audio URL: $audioUrl");
            print("Duration: $durationStr");
            print("🔢 Initial Views: $views");

            // Update global variables for the mini player.
            globalTrackTitle = title;
            globalArtistName = author;
            globalImageUrl = imageUrl;

            _lyricsTab = LyricsTab(pdfUrl: pdfUrl);
          }
        } else if (mounted)
          setState(() => errorMsg = "API Error: ${jsonData['message']}");
      } else if (mounted)
        setState(() => errorMsg = "Server Error: ${res.statusCode}");
    } catch (e) {
      if (mounted) setState(() => errorMsg = "Network Error: $e");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<String> fetchAuthorName(dynamic authorId) async {
    try {
      final res = await http.get(
        Uri.parse(
          "https://marsiyaapp.site/api/get_author.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&author_id=${authorId.toString()}",
        ),
      );
      if (res.statusCode == 200) {
        final jsonData = json.decode(res.body);
        return jsonData['status'] == 'success'
            ? jsonData['data']['name'] ?? 'Unknown Artist'
            : 'Unknown Artist';
      }
    } catch (_) {}
    return 'Unknown Artist';
  }

  Future<void> fetchRecommendations() async {
    try {
      final res = await http.get(
        Uri.parse(
          "https://marsiyaapp.site/api/get_marsiya_audio_recommendation.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&audio_id=${widget.audioId}",
        ),
      );
      if (res.statusCode == 200) {
        final jsonData = json.decode(res.body);
        if (jsonData['status'] == 'success') {
          final data = jsonData['data'];
          setState(() {
            recommendedSongs = data;
            currentIndex = recommendedSongs.indexWhere(
              (song) => song['id'].toString() == widget.audioId,
            );
          });
        }
      }
    } catch (e) {
      // Handle recommendation errors silently.
    }
  }

  Future<void> _togglePlayPause() async {
    print("Toggle play/pause called. Current state: isPlaying=$isPlaying");
    print("Player state: ${_player.processingState}");
    print("Audio source loaded: ${_player.audioSource != null}");

    try {
      await (await AudioSession.instance).setActive(true);
      if (isPlaying) {
        print("Pausing audio");
        await _player.pause();
        if (mounted) setState(() => isWaiting = false);
      } else {
        print("Starting audio playback");
        coordPlayerPlayback(false);

        if (_player.processingState == ProcessingState.idle) {
          print("Player is idle, setting up audio first");
          await _setupAudio();
        } else if (_player.processingState == ProcessingState.loading) {
          // Audio is still being loaded from initState — wait for it to become ready
          print("Player is loading — waiting for ready state before calling play()");
          await _player.processingStateStream
              .firstWhere((s) =>
                  s == ProcessingState.ready ||
                  s == ProcessingState.buffering ||
                  s == ProcessingState.idle)
              .timeout(const Duration(seconds: 10), onTimeout: () => ProcessingState.idle);
          // if it ended up idle after timeout, set up fresh
          if (_player.processingState == ProcessingState.idle) {
            print("Player timed out loading — setting up audio fresh");
            await _setupAudio();
          }
        }

        // Guard: only call play if the player is in a playable state
        final ps = _player.processingState;
        if (ps == ProcessingState.ready ||
            ps == ProcessingState.buffering ||
            ps == ProcessingState.completed) {
          print("Calling player.play()");
          await _player.play();
          if (mounted) setState(() => isWaiting = true);
          print("Play() called successfully");
        } else {
          print("Cannot play — player in state: $ps");
        }

        if (!_viewCounted && widget.audioId.isNotEmpty) {
          print('🎯 Counting view for Marsiya audioId: ${widget.audioId}');
          _viewCounted = true;
          _trackMarsiyaView();
        }
      }
    } catch (e) {
      print("Playback error: $e");
      if (mounted) setState(() => errorMsg = "Playback error: $e");
    }
  }

  // Track Marsiya view using the ViewTrackingService
  Future<void> _trackMarsiyaView() async {
    try {
      final result = await ViewTrackingService.incrementMarsiyaView(
        widget.audioId,
      );
      if (result['success']) {
        print(
          '✅ Marsiya view tracked successfully: ${result['views']} total views',
        );
        // Update the displayed view count with the new count from server
        if (mounted) {
          final newViewCount = result['views'];
          final formattedViews = ViewTrackingService.formatViewCount(
            newViewCount,
          );
          print(
            '🔄 Updating views: $views → $formattedViews (raw: $newViewCount)',
          );
          setState(() {
            views = formattedViews;
          });
        }
      } else {
        print('❌ Failed to track Marsiya view: ${result['message']}');
      }
    } catch (e) {
      print('❌ Error tracking Marsiya view: $e');
    }
  }

  Future<void> _seekForward() async =>
      await _player.seek(_position + const Duration(seconds: 10));
  Future<void> _seekBackward() async =>
      await _player.seek(_position - const Duration(seconds: 10));
  String _formatDuration(Duration d) =>
      "${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}";

  Future<void> _playNext() async {
    if (recommendedSongs.isNotEmpty) {
      int newIndex = currentIndex + 1;
      if (newIndex >= recommendedSongs.length) {
        newIndex = 0; // loop back to the first track.
      }
      final newAudioId = recommendedSongs[newIndex]['id'].toString();
      // Mark this screen as being replaced so mini-player is not shown on dispose.
      _isReplaced = true;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => FullMarsiyaAudioPlay(audioId: newAudioId),
        ),
      );
    }
  }

  Future<void> _playPrevious() async {
    if (recommendedSongs.isNotEmpty) {
      int newIndex = currentIndex - 1;
      if (newIndex < 0) {
        newIndex = recommendedSongs.length - 1; // loop to the last track.
      }
      final newAudioId = recommendedSongs[newIndex]['id'].toString();
      _isReplaced = true;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => FullMarsiyaAudioPlay(audioId: newAudioId),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sliderMax =
        _duration.inSeconds > 0 ? _duration.inSeconds.toDouble() : 1.0;
    final sliderValue = (_dragValue ?? _position.inSeconds.toDouble()).clamp(
      0.0,
      sliderMax,
    );
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: SafeArea(
        child:
            isLoading
                ? Center(
                  child: CircularProgressIndicator(color: _accent),
                )
                : errorMsg.isNotEmpty
                ? _errorView()
                : Column(
                  children: [
                    _topNavBar(),
                    _customTabBar(),
                    Expanded(
                      child: TabBarView(
                        controller: _tabCtrl,
                        children: [_audioPlayerTab(context), _lyricsTab],
                      ),
                    ),
                    _playerControls(context, sliderValue, sliderMax),
                  ],
                ),
      ),
    );
  }

  Widget _topNavBar() => Padding(
    padding: const EdgeInsets.only(left: 12, right: 12, top: 8, bottom: 2),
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
                color: Colors.black.withOpacity(0.06),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: IconButton(
            icon: const Icon(IconlyLight.arrow_left_2, color: _accent, size: 18),
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.pop(context),
          ),
        ),
        const Spacer(),
        Text(
          'Now Playing',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _accent,
          ),
        ),
        const Spacer(),
        const SizedBox(width: 36), // Balance the back button
      ],
    ),
  );

  Widget _customTabBar() => Container(
    margin: const EdgeInsets.symmetric(horizontal: 40, vertical: 8),
    height: 38,
    child: Row(
      children: [
        _buildPillTab('Audio', IconlyLight.voice_2, 0),
        const SizedBox(width: 8),
        _buildPillTab('Lyrics', Icons.menu_book_rounded, 1),
      ],
    ),
  );

  Widget _buildPillTab(String label, IconData icon, int index) {
    final isActive = _tabCtrl.index == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tabCtrl.animateTo(index)),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            color: isActive ? _accent : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive ? _accent : Colors.grey.shade300,
              width: 1,
            ),
            boxShadow: isActive
                ? [BoxShadow(color: _accent.withOpacity(0.15), blurRadius: 6, offset: const Offset(0, 2))]
                : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: isActive ? Colors.white : Colors.grey.shade600),
              const SizedBox(width: 5),
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  color: isActive ? Colors.white : Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorView() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: _accent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(IconlyLight.danger, color: _accent, size: 30),
          ),
          const SizedBox(height: 16),
          Text(
            "Something went wrong",
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            errorMsg,
            style: GoogleFonts.poppins(color: Colors.grey, fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: () async {
              setState(() {
                isLoading = true;
                errorMsg = "";
              });
              await fetchAudioData();
              await _setupAudio();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: _accent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                "Try Again",
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _audioPlayerTab(BuildContext context) => SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 20),
          // Premium Artwork with animated ring
          Hero(
            tag: 'marsiya_art_${widget.audioId}',
            child: _AnimatedGlowBuilder(
              animation: _rotationCtrl,
              builder: (context, child) {
                return Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: _accent.withOpacity(isPlaying ? 0.30 : 0.15),
                        blurRadius: isPlaying ? 40 : 20,
                        spreadRadius: isPlaying ? 4 : 1,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Outer animated glow ring
                      if (isPlaying)
                        Transform.rotate(
                          angle: _rotationCtrl.value * 2 * math.pi,
                          child: Container(
                            width: 258,
                            height: 258,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(32),
                              gradient: SweepGradient(
                                colors: [
                                  _accent.withOpacity(0.0),
                                  _accentGlow.withOpacity(0.5),
                                  _accent.withOpacity(0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      // Main artwork
                      Container(
                        width: 250,
                        height: 250,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CachedNetworkImage(
                                imageUrl: imageUrl,
                                fit: BoxFit.cover,
                                placeholder:
                                    (context, url) => Container(
                                      color: Colors.grey.shade100,
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                          color: _accent,
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    ),
                                errorWidget:
                                    (context, url, error) => Container(
                                      color: _accent.withOpacity(0.1),
                                      child: const Icon(
                                        IconlyLight.image,
                                        size: 50,
                                        color: _accent,
                                      ),
                                    ),
                              ),
                              // Bottom gradient overlay
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.transparent,
                                      _accent.withOpacity(0.5),
                                    ],
                                    stops: const [0.0, 0.5, 1.0],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Category badge
                      Positioned(
                        bottom: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.92),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(IconlyBold.voice_2, size: 12, color: _accent),
                              const SizedBox(width: 4),
                              Text(
                                "Marsiya",
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: _accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 22),
          // Info chips row
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _infoChip(IconlyLight.show, "$views views"),
              const SizedBox(width: 10),
              _infoChip(IconlyLight.calendar, dateUploaded),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    ),
  );

  Widget _infoChip(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey.shade200),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.03),
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: _accent),
        const SizedBox(width: 5),
        Text(
          text,
          style: GoogleFonts.poppins(
            fontSize: 11,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );

  Widget _playerControls(
    BuildContext context,
    double sliderValue,
    double sliderMax,
  ) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      boxShadow: [
        BoxShadow(
          color: _accent.withOpacity(0.06),
          blurRadius: 20,
          offset: const Offset(0, -5),
        ),
      ],
    ),
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Drag handle
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Title & Author
        _titleAuthor(),
        const SizedBox(height: 12),
        // Premium Slider
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            activeTrackColor: _accent,
            inactiveTrackColor: _accent.withOpacity(0.10),
            thumbColor: _accent,
            overlayColor: _accent.withOpacity(0.12),
            trackShape: const RoundedRectSliderTrackShape(),
          ),
          child: Column(
            children: [
              Slider(
                value: sliderValue,
                min: 0.0,
                max: sliderMax,
                onChanged: (v) => setState(() => _dragValue = v),
                onChangeEnd: (v) async {
                  await _player.seek(Duration(seconds: v.toInt()));
                  setState(() => _dragValue = null);
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDuration(_position),
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: _accent.withOpacity(0.7),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      _formatDuration(_duration),
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: Colors.grey.shade400,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Professional Controls Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Previous Track
            _controlButton(
              icon: Icons.skip_previous_rounded,
              onPressed: _playPrevious,
              size: 26,
              buttonSize: 44,
            ),
            // Seek Backward 10s
            _seekButton(
              icon: Icons.replay_10_rounded,
              onPressed: _seekBackward,
            ),
            // Play/Pause (Large, Central)
            _playPauseButton(),
            // Seek Forward 10s
            _seekButton(
              icon: Icons.forward_10_rounded,
              onPressed: _seekForward,
            ),
            // Next Track
            _controlButton(
              icon: Icons.skip_next_rounded,
              onPressed: _playNext,
              size: 26,
              buttonSize: 44,
            ),
          ],
        ),
      ],
    ),
  );

  Widget _playPauseButton() => GestureDetector(
    onTap: _togglePlayPause,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: 66,
      height: 66,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_accent, _accentLight, _accentGlow],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: _accent.withOpacity(0.35),
            blurRadius: 18,
            spreadRadius: 2,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: _accentGlow.withOpacity(0.15),
            blurRadius: 30,
            spreadRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: isWaiting
          ? const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              ),
            )
          : Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: animation,
                  child: child,
                ),
                child: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  key: ValueKey<bool>(isPlaying),
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ),
    ),
  );

  Widget _controlButton({
    required IconData icon,
    required VoidCallback onPressed,
    required double size,
    required double buttonSize,
  }) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(buttonSize / 2),
      onTap: onPressed,
      child: Container(
        width: buttonSize,
        height: buttonSize,
        decoration: BoxDecoration(
          color: _accent.withOpacity(0.06),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(icon, color: _accent, size: size),
        ),
      ),
    ),
  );

  Widget _seekButton({
    required IconData icon,
    required VoidCallback onPressed,
  }) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onPressed,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: _accent.withOpacity(0.08),
          shape: BoxShape.circle,
          border: Border.all(color: _accent.withOpacity(0.12), width: 1),
        ),
        child: Center(
          child: Icon(icon, color: _accent, size: 26),
        ),
      ),
    ),
  );

  Widget _titleAuthor() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        title.length > 30
            ? SizedBox(
              height: 24,
              child: Marquee(
                text: title,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1A1A2E),
                ),
                scrollAxis: Axis.horizontal,
                blankSpace: 50.0,
                velocity: 30.0,
                pauseAfterRound: const Duration(seconds: 2),
                showFadingOnlyWhenScrolling: true,
                fadingEdgeStartFraction: 0.1,
                fadingEdgeEndFraction: 0.1,
                startPadding: 10.0,
              ),
            )
            : Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1A1A2E),
              ),
              textAlign: TextAlign.center,
            ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: _accent.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(IconlyLight.profile, size: 10, color: _accent.withOpacity(0.7)),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                author.isNotEmpty ? author : "Unknown Artist",
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: _accent.withOpacity(0.65),
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

// AnimatedGlowBuilder helper
class _AnimatedGlowBuilder extends AnimatedWidget {
  final Widget Function(BuildContext context, Widget? child) builder;
  final Widget? child;

  const _AnimatedGlowBuilder({
    super.key,
    required Animation<double> animation,
    required this.builder,
    this.child,
  }) : super(listenable: animation);

  @override
  Widget build(BuildContext context) => builder(context, child);
}

class LyricsTab extends StatefulWidget {
  final String? pdfUrl;
  const LyricsTab({super.key, this.pdfUrl});
  @override
  State<LyricsTab> createState() => _LyricsTabState();
}

class _LyricsTabState extends State<LyricsTab>
    with AutomaticKeepAliveClientMixin {
  bool _isLoading = true;
  String? _localPdfPath;

  @override
  void initState() {
    super.initState();
    if (widget.pdfUrl != null) {
      _loadPdf(widget.pdfUrl!);
    } else {
      _isLoading = false;
    }
  }

  Future<void> _loadPdf(String url) async {
    try {
      final response = await http.get(Uri.parse(url));
      final bytes = response.bodyBytes;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/lyrics.pdf');
      await file.writeAsBytes(bytes);
      setState(() {
        _localPdfPath = file.path;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading PDF: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.pdfUrl == null) {
      return _noPdf();
    }

    return Stack(
      children: [
        AnimatedOpacity(
          opacity: _isLoading ? 0.0 : 1.0,
          duration: const Duration(milliseconds: 500),
          child: Container(
            margin: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child:
                  _localPdfPath != null
                      ? PDFView(
                        filePath: _localPdfPath!,
                        enableSwipe: true,
                        swipeHorizontal: false,
                        autoSpacing: true,
                        pageFling: true,
                        onRender: (_) => setState(() => _isLoading = false),
                        onError: (error) {
                          print(error);
                          setState(() => _isLoading = false);
                        },
                      )
                      : Container(color: Colors.white),
            ),
          ),
        ),
        if (_isLoading)
          const Center(
            child: CircularProgressIndicator(color: Color(0xFF0B3D2E)),
          ),
        Positioned(
          top: 16,
          right: 16,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                if (_localPdfPath != null) {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder:
                          (_) => FullScreenPdfViewer(pdfPath: _localPdfPath!),
                    ),
                  );
                }
              },
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: Color(0xFF0B3D2E),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.fullscreen,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _noPdf() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 70,
          height: 70,
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.lyrics_outlined,
            size: 35,
            color: Colors.grey.shade400,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          "No Lyrics Available",
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          "We couldn't find lyrics for this audio.",
          style: GoogleFonts.poppins(
            color: Colors.grey.shade500,
            fontSize: 12,
            height: 1.5,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

class FullScreenPdfViewer extends StatelessWidget {
  final String pdfPath;

  const FullScreenPdfViewer({super.key, required this.pdfPath});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF0B3D2E),
      ),
      body: PDFView(
        filePath: pdfPath,
        enableSwipe: true,
        swipeHorizontal: false,
        autoSpacing: true,
        pageFling: true,
      ),
    );
  }
}

extension LetExtension on DateTime {
  T let<T>(T Function(DateTime) op) => op(this);
}

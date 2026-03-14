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
import 'package:share_plus/share_plus.dart';

// Import the persistent mini player notifier.
import '../widgets/persistent_mini_player.dart';
import '../services/view_tracking_service.dart';

// Import additional screens for bottom navigation.
import 'home_screen.dart';
import 'marsiya_screen.dart';

/// Global audio player instance to persist playback.
final AudioPlayer globalNohaPlayer = AudioPlayer();

class FullNohaAudioPlay extends StatefulWidget {
  final String nohaId;
  final bool autoPlay;
  const FullNohaAudioPlay({
    super.key,
    required this.nohaId,
    this.autoPlay = false,
  });
  @override
  State<FullNohaAudioPlay> createState() => _FullNohaAudioPlayState();
}

class _FullNohaAudioPlayState extends State<FullNohaAudioPlay>
    with TickerProviderStateMixin {
  final AudioPlayer _player = globalNohaPlayer;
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
      '🚀 Noha Player InitState: _viewCounted=$_viewCounted, nohaId=${widget.nohaId}',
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
    fetchNohaData().then((_) {
      // ✅ Count view immediately when screen opens (only once per session)
      if (!_viewCounted && widget.nohaId.isNotEmpty) {
        print('🎯 Counting view immediately for Noha nohaId: ${widget.nohaId}');
        _viewCounted = true;
        _trackNohaView();
      }

      _setupAudio();
      fetchRecommendations();
    });
    _player.durationStream.listen(
      (d) => mounted ? setState(() => _duration = d ?? Duration.zero) : null,
    );
    _player.positionStream.listen(
      (p) => mounted ? setState(() => _position = p) : null,
    );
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
          print("Re-enabling mini-player for Noha content");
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

    // If already loading or ready for the SAME audio — do nothing, avoid -11850
    if (state == ProcessingState.loading ||
        state == ProcessingState.buffering ||
        state == ProcessingState.ready ||
        state == ProcessingState.completed) {
      final currentSource = _player.audioSource;
      if (currentSource is UriAudioSource) {
        final currentTag = currentSource.tag as Map<String, dynamic>?;
        if (currentTag?['nohaId'] == widget.nohaId) {
          print("Noha audio already loaded/loading for ID: ${widget.nohaId} — skipping");
          return;
        }
      }
    }
    // Player is idle OR loading a DIFFERENT audio — reload
    if (audioUrl.isNotEmpty) {
      try {
        coordPlayerPlayback(true);
        await _player.setAudioSource(
          AudioSource.uri(
            Uri.parse(audioUrl),
            tag: {'nohaId': widget.nohaId.toString()},
          ),
        );
        await (await AudioSession.instance).setActive(true);
        if (widget.autoPlay) {
          await _player.play();
          if (mounted) setState(() => isWaiting = true);
        }
      } catch (e) {
        if (mounted) setState(() => errorMsg = "Audio Setup Error: $e");
      }
    }
  }


  Future<void> fetchNohaData() async {
    try {
      final res = await http.get(
        Uri.parse(
          "https://marsiyaapp.site/api/get_noha_audio_byId.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&noha_id=${widget.nohaId}",
        ),
      );
      if (res.statusCode == 200) {
        final jsonData = json.decode(res.body);
        if (jsonData['status'] == 'success') {
          final data = jsonData['data'];
          // ✅ FIX: Properly handle async author fetching
          String tempAuthor = 'Unknown Artist';

          if (data['manual_author']?.toString().isNotEmpty == true) {
            tempAuthor = data['manual_author'];
          } else if (data['author_name']?.toString().isNotEmpty == true) {
            tempAuthor = data['author_name'];
          } else if (data['author_id'] != null) {
            // Fetch author name asynchronously
            tempAuthor = await fetchAuthorName(data['author_id']);
          }

          print("Noha Data Debug:");
          print("- Title: ${data['title']}");
          print("- Manual Author: '${data['manual_author']}'");
          print("- Author Name: '${data['author_name']}'");
          print("- Author ID: ${data['author_id']}");
          print("- Final Author: $tempAuthor");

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

            // ✅ FIX: Update globals AFTER proper values are set
            globalNohaTitle.value = title;
            globalNohaArtistName.value = author;
            globalNohaImageUrl.value = imageUrl;

            print("Updated global variables:");
            print("- Global Title: ${globalNohaTitle.value}");
            print("- Global Artist: ${globalNohaArtistName.value}");
            print("🔢 Initial Noha Views: $views");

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
          "https://marsiyaapp.site/api/get_noha_audio_recommendation.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI&noha_id=${widget.nohaId}",
        ),
      );
      if (res.statusCode == 200) {
        final jsonData = json.decode(res.body);
        if (jsonData['status'] == 'success') {
          final data = jsonData['data'];
          setState(() {
            recommendedSongs = data;
            currentIndex = recommendedSongs.indexWhere(
              (song) => song['id'].toString() == widget.nohaId,
            );
          });
        }
      }
    } catch (e) {
      // Handle recommendation errors silently.
    }
  }

  Future<void> _togglePlayPause() async {
    try {
      await (await AudioSession.instance).setActive(true);
      if (isPlaying) {
        await _player.pause();
        if (mounted) setState(() => isWaiting = false);
      } else {
        coordPlayerPlayback(true);

        if (_player.processingState == ProcessingState.idle) {
          await _setupAudio();
        } else if (_player.processingState == ProcessingState.loading) {
          // Wait for loading to complete — do NOT call play() on a loading player
          print("Noha player is loading — waiting for ready state before calling play()");
          await _player.processingStateStream
              .firstWhere((s) =>
                  s == ProcessingState.ready ||
                  s == ProcessingState.buffering ||
                  s == ProcessingState.idle)
              .timeout(const Duration(seconds: 10), onTimeout: () => ProcessingState.idle);
          if (_player.processingState == ProcessingState.idle) {
            await _setupAudio();
          }
        }

        // Only call play if in a playable state
        final ps = _player.processingState;
        if (ps == ProcessingState.ready ||
            ps == ProcessingState.buffering ||
            ps == ProcessingState.completed) {
          await _player.play();
          if (mounted) setState(() => isWaiting = true);
        } else {
          print("Cannot play Noha — player in state: $ps");
        }

        if (!_viewCounted && widget.nohaId.isNotEmpty) {
          print('🎯 Counting view for Noha nohaId: ${widget.nohaId}');
          _viewCounted = true;
          _trackNohaView();
        }
      }
    } catch (e) {
      if (mounted) setState(() => errorMsg = "Playback error: $e");
    }
  }

  // Track Noha view using the ViewTrackingService
  Future<void> _trackNohaView() async {
    try {
      final result = await ViewTrackingService.incrementNohaView(widget.nohaId);
      if (result['success']) {
        print(
          '✅ Noha view tracked successfully: ${result['views']} total views',
        );
        // Update the displayed view count with the new count from server
        if (mounted) {
          final newViewCount = result['views'];
          final formattedViews = ViewTrackingService.formatViewCount(
            newViewCount,
          );
          print(
            '🔄 Updating Noha views: $views → $formattedViews (raw: $newViewCount)',
          );
          setState(() {
            views = formattedViews;
          });
        }
      } else {
        print('❌ Failed to track Noha view: ${result['message']}');
      }
    } catch (e) {
      print('❌ Error tracking Noha view: $e');
    }
  }

  Future<void> _seekForward() async =>
      await _player.seek(_position + const Duration(seconds: 10));
  Future<void> _seekBackward() async =>
      await _player.seek(_position - const Duration(seconds: 10));
  void _toggleLoop() => setState(() => isLoop = !isLoop);
  String _formatDuration(Duration d) =>
      "${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}";

  Future<void> _playNext() async {
    if (recommendedSongs.isNotEmpty) {
      int newIndex = currentIndex + 1;
      if (newIndex >= recommendedSongs.length) {
        newIndex = 0; // loop back to the first track.
      }
      final newNohaId = recommendedSongs[newIndex]['id'].toString();
      // Mark this screen as being replaced so mini-player is not shown on dispose.
      _isReplaced = true;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => FullNohaAudioPlay(nohaId: newNohaId)),
      );
    }
  }

  Future<void> _playPrevious() async {
    if (recommendedSongs.isNotEmpty) {
      int newIndex = currentIndex - 1;
      if (newIndex < 0) {
        newIndex = recommendedSongs.length - 1; // loop to the last track.
      }
      final newNohaId = recommendedSongs[newIndex]['id'].toString();
      _isReplaced = true;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => FullNohaAudioPlay(nohaId: newNohaId)),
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
                ? const Center(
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
        const SizedBox(width: 36),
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
              await fetchNohaData();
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
            tag: 'noha_art_${widget.nohaId}',
            child: _AnimatedBuilder(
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
                                "Noha",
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

// AnimatedBuilder helper
class _AnimatedBuilder extends AnimatedWidget {
  final Widget Function(BuildContext context, Widget? child) builder;
  final Widget? child;

  const _AnimatedBuilder({
    super.key,
    required Animation<double> animation,
    required this.builder,
    this.child,
  }) : super(listenable: animation);

  @override
  Widget build(BuildContext context) => builder(context, child);
}

// Extension to make DateFormat easier
extension DateTimeExtension on DateTime {
  static DateTime? tryParse(String? input) {
    if (input == null || input.isEmpty) return null;
    try {
      return DateTime.parse(input);
    } catch (_) {
      return null;
    }
  }

  T let<T>(T Function(DateTime d) block) => block(this);
}

/// Lyrics tab to display PDF content
class LyricsTab extends StatefulWidget {
  final String? pdfUrl;

  const LyricsTab({super.key, this.pdfUrl});

  @override
  State<LyricsTab> createState() => _LyricsTabState();
}

class _LyricsTabState extends State<LyricsTab> {
  bool _isLoading = true;
  String? _localPath;
  String _errorMsg = '';
  bool _hasPdf = false;

  @override
  void initState() {
    super.initState();
    _checkPdf();
  }

  Future<void> _checkPdf() async {
    if (widget.pdfUrl == null || widget.pdfUrl!.isEmpty) {
      setState(() {
        _isLoading = false;
        _hasPdf = false;
      });
      return;
    }

    setState(() => _isLoading = true);
    try {
      final cachedDir = await getTemporaryDirectory();
      final String fileId = widget.pdfUrl!
          .split('/')
          .last
          .replaceAll(RegExp(r'[^\w]'), '_');
      final String filePath = '${cachedDir.path}/$fileId.pdf';
      final file = File(filePath);

      if (await file.exists()) {
        setState(() {
          _localPath = filePath;
          _isLoading = false;
          _hasPdf = true;
        });
        return;
      }

      // File doesn't exist, download it.
      final response = await http.get(Uri.parse(widget.pdfUrl!));
      if (response.statusCode == 200) {
        await file.writeAsBytes(response.bodyBytes);
        setState(() {
          _localPath = filePath;
          _isLoading = false;
          _hasPdf = true;
        });
      } else {
        setState(() {
          _errorMsg = 'Failed to download lyrics: ${response.statusCode}';
          _isLoading = false;
          _hasPdf = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMsg = 'Error: $e';
        _isLoading = false;
        _hasPdf = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF0B3D2E)),
      );
    }

    if (!_hasPdf) {
      return Center(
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
                Icons.description_outlined,
                size: 35,
                color: Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No lyrics available for this noha',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
            if (_errorMsg.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                _errorMsg,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: Colors.red.shade300,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 20),
            GestureDetector(
              onTap: _checkPdf,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B3D2E),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  "Try Again",
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0B3D2E), Color(0xFF0A5C3C)],
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Noha Lyrics',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      try {
                        await Share.shareFiles([
                          _localPath!,
                        ], text: 'Check out these noha lyrics!');
                      } catch (e) {
                        // Ignore errors
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      child: const Icon(Icons.share, color: Colors.white, size: 18),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: PDFView(
              filePath: _localPath!,
              enableSwipe: true,
              swipeHorizontal: false,
              autoSpacing: true,
              pageFling: true,
              onError: (error) {
                setState(() {
                  _errorMsg = error.toString();
                  _hasPdf = false;
                });
              },
              onRender: (_) {
                setState(() => _isLoading = false);
              },
              onViewCreated: (pdfViewController) {
                // Controller can be stored for further manipulation if needed
              },
            ),
          ),
        ],
      ),
    );
  }
}

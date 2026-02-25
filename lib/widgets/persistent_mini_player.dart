import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'dart:async';
import 'package:marquee/marquee.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import '../screens/full_marsiya_audio_play.dart';
import '../screens/full_noha_audio_play.dart';

/// Global notifier to control the visibility of the persistent mini player.
ValueNotifier<bool> showPersistentMiniPlayerNotifier = ValueNotifier<bool>(
  true,
);

/// Function to ensure mini-player is shown when audio is playing
void showMiniPlayer() {
  showPersistentMiniPlayerNotifier.value = true;
}

/// Coordinate playback between Noha and Marsiya players to ensure only one is active
void coordPlayerPlayback(bool playNoha) {
  if (playNoha) {
    // If we want to play noha, pause marsiya player if it's playing
    if (globalAudioPlayer.playing) {
      globalAudioPlayer.pause();
      print("Paused Marsiya player to play Noha");
    }
  } else {
    // If we want to play marsiya, pause noha player if it's playing
    if (globalNohaPlayer.playing) {
      globalNohaPlayer.pause();
      print("Paused Noha player to play Marsiya");
    }
  }
}

/// Pause all audio players (useful when you want to silence everything)
void pauseAllPlayers() {
  if (globalAudioPlayer.playing) {
    globalAudioPlayer.pause();
  }
  if (globalNohaPlayer.playing) {
    globalNohaPlayer.pause();
  }
}

/// Global metadata variables for marsiya
String globalTrackTitle = "Now Playing: Some Title";
String globalArtistName = "zakir";
String? globalImageUrl = 'https://algodream.in/admin/uploads/default_art.png';

/// Global metadata variables for noha (using ValueNotifier for reactivity)
ValueNotifier<String> globalNohaTitle = ValueNotifier("Unknown Noha");
ValueNotifier<String> globalNohaArtistName = ValueNotifier("Unknown Artist");
ValueNotifier<String> globalNohaImageUrl = ValueNotifier(
  'https://algodream.in/admin/uploads/default_art.png',
);

// Reference to the navigator key defined in main.dart
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// Constants matching MainNavigationScreen values
const double navBarHeight = 60.0;
const Color primaryColor = Color(0xFF0B3D2E);
const Color primaryLight = Color(0xFF15A06B);

class PersistentMiniPlayer extends StatefulWidget {
  const PersistentMiniPlayer({super.key});

  @override
  _PersistentMiniPlayerState createState() => _PersistentMiniPlayerState();
}

class _PersistentMiniPlayerState extends State<PersistentMiniPlayer>
    with SingleTickerProviderStateMixin {
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isPlaying = false;
  bool _isBuffering = false;
  late AnimationController _animationController;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration?>? _durationSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;
  StreamSubscription<bool>? _shuffleModeEnabledSubscription;
  StreamSubscription<LoopMode>? _loopModeSubscription;

  // Add subscriptions to monitor both players
  StreamSubscription<PlayerState>? _marsiyaPlayerStateSubscription;
  StreamSubscription<PlayerState>? _nohaPlayerStateSubscription;

  // Flag to track which player is active
  bool _isNohaPlayerActive = false;

  // Reference to the active player
  AudioPlayer get _player =>
      _isNohaPlayerActive ? globalNohaPlayer : globalAudioPlayer;

  @override
  void initState() {
    super.initState();
    // Check which player is active
    _checkActivePlayer();

    // Initialize animation controller for the play/pause button
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    // Set initial animation state based on player
    if (_player.playing) {
      _animationController.forward();
    }

    // Add listeners to global ValueNotifiers for reactive updates
    globalNohaTitle.addListener(_updateUI);
    globalNohaArtistName.addListener(_updateUI);
    globalNohaImageUrl.addListener(_updateUI);

    // Monitor both players to detect changes in active player
    _setupPlayerMonitoring();

    // Subscribe to the player's streams
    _setupPlayerListeners();
  }

  void _updateUI() {
    if (mounted) {
      setState(() {});
    }
  }

  void _setupPlayerMonitoring() {
    _marsiyaPlayerStateSubscription = globalAudioPlayer.playerStateStream.listen(
      (state) {
        if (state.playing && _isNohaPlayerActive) {
          setState(() {
            _isNohaPlayerActive = false;
            _setupPlayerListeners();
          });
        }
      },
    );

    _nohaPlayerStateSubscription = globalNohaPlayer.playerStateStream.listen((
      state,
    ) {
      if (state.playing && !_isNohaPlayerActive) {
        setState(() {
          _isNohaPlayerActive = true;
          _setupPlayerListeners();
        });
      }
    });
  }

  void _checkActivePlayer() {
    final nohaSource = globalNohaPlayer.audioSource;
    final marsiyaSource = globalAudioPlayer.audioSource;
    final nohaPlaying = globalNohaPlayer.playing;
    final marsiyaPlaying = globalAudioPlayer.playing;

    if (nohaPlaying && !marsiyaPlaying) {
      _isNohaPlayerActive = true;
    } else if (marsiyaPlaying && !nohaPlaying) {
      _isNohaPlayerActive = false;
    } else {
      if (nohaSource != null && marsiyaSource != null) {
        _isNohaPlayerActive = nohaPlaying || !marsiyaPlaying;
      } else {
        _isNohaPlayerActive = nohaSource != null;
      }
    }
  }

  void _setupPlayerListeners() {
    _disposePlayerListeners();

    _positionSubscription = _player.positionStream.listen((pos) {
      if (mounted) setState(() => _position = pos);
    });

    _durationSubscription = _player.durationStream.listen((dur) {
      if (mounted) setState(() => _duration = dur ?? Duration.zero);
    });

    _playerStateSubscription = _player.playerStateStream.listen((playerState) {
      if (mounted) {
        setState(() {
          _isPlaying = playerState.playing;
          _isBuffering =
              playerState.processingState == ProcessingState.buffering;
          if (_isPlaying) {
            _animationController.forward();
          } else {
            _animationController.reverse();
          }
        });
      }
    });

    _shuffleModeEnabledSubscription = _player.shuffleModeEnabledStream.listen((
      enabled,
    ) {
      if (mounted) setState(() {});
    });

    _loopModeSubscription = _player.loopModeStream.listen((loopMode) {
      if (mounted) setState(() {});
    });
  }

  void _disposePlayerListeners() {
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _playerStateSubscription?.cancel();
    _shuffleModeEnabledSubscription?.cancel();
    _loopModeSubscription?.cancel();
  }

  @override
  void dispose() {
    _disposePlayerListeners();
    _marsiyaPlayerStateSubscription?.cancel();
    _nohaPlayerStateSubscription?.cancel();
    _animationController.dispose();

    globalNohaTitle.removeListener(_updateUI);
    globalNohaArtistName.removeListener(_updateUI);
    globalNohaImageUrl.removeListener(_updateUI);

    super.dispose();
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return "$minutes:$seconds";
  }

  String _getAudioIdFromPlayer() {
    final audioSource = _player.audioSource;
    if (audioSource is UriAudioSource) {
      final tag = audioSource.tag as Map<String, dynamic>?;
      if (_isNohaPlayerActive) {
        return tag?['nohaId']?.toString() ?? "1";
      }
      return tag?['audioId']?.toString() ?? "1";
    }
    return "1";
  }

  void _navigateToFullPlayer() {
    String audioId = _getAudioIdFromPlayer();

    if (_isNohaPlayerActive) {
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder:
              (context) => FullNohaAudioPlay(nohaId: audioId, autoPlay: true),
        ),
      );
    } else {
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder:
              (context) =>
                  FullMarsiyaAudioPlay(audioId: audioId, autoPlay: true),
        ),
      );
    }
  }

  Future<void> _handleNextTrack() async {
    try {
      if (_player.hasNext) {
        setState(() => _isBuffering = true);
        await _player.seekToNext();
        if (mounted) setState(() => _isBuffering = false);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('End of playlist reached'),
            duration: Duration(seconds: 1),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _isBuffering = false);
    }
  }

  Future<void> _handlePreviousTrack() async {
    try {
      if (_position.inSeconds > 3) {
        await _player.seek(Duration.zero);
      } else if (_player.hasPrevious) {
        setState(() => _isBuffering = true);
        await _player.seekToPrevious();
        if (mounted) setState(() => _isBuffering = false);
      } else {
        await _player.seek(Duration.zero);
      }
    } catch (e) {
      if (mounted) setState(() => _isBuffering = false);
    }
  }

  void _closeMiniPlayer() {
    showPersistentMiniPlayerNotifier.value = false;
    if (_isPlaying) {
      _player.pause();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    final nohaHasContent = globalNohaPlayer.audioSource != null;
    final marsiyaHasContent = globalAudioPlayer.audioSource != null;

    if (!nohaHasContent && !marsiyaHasContent) {
      return const SizedBox.shrink();
    }

    if (_isNohaPlayerActive && !nohaHasContent) {
      _isNohaPlayerActive = false;
      _setupPlayerListeners();
    } else if (!_isNohaPlayerActive && !marsiyaHasContent && nohaHasContent) {
      _isNohaPlayerActive = true;
      _setupPlayerListeners();
    }

    final title =
        _isNohaPlayerActive ? globalNohaTitle.value : globalTrackTitle;
    final artist =
        _isNohaPlayerActive ? globalNohaArtistName.value : globalArtistName;
    final imageUrl =
        _isNohaPlayerActive ? globalNohaImageUrl.value : globalImageUrl;

    return ValueListenableBuilder<bool>(
      valueListenable: showPersistentMiniPlayerNotifier,
      builder: (context, show, child) {
        if (!show) return const SizedBox.shrink();

        final audioSource = _player.audioSource;
        final playerState = _player.playerState;
        if (audioSource == null ||
            playerState.processingState == ProcessingState.idle) {
          return const SizedBox.shrink();
        }

        final progress =
            _duration.inMilliseconds > 0
                ? _position.inMilliseconds / _duration.inMilliseconds
                : 0.0;

        return Container(
          height: 72,
          margin: EdgeInsets.fromLTRB(8, 4, 8, navBarHeight + bottomInset + 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: primaryColor.withOpacity(0.10),
                blurRadius: 16,
                spreadRadius: 1,
                offset: const Offset(0, 4),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 8,
                spreadRadius: 0,
                offset: const Offset(0, 2),
              ),
            ],
            border: Border.all(
              color: primaryColor.withOpacity(0.08),
              width: 1,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Stack(
                children: [
                  // Main content
                  InkWell(
                    onTap: _navigateToFullPlayer,
                    splashColor: primaryColor.withOpacity(0.06),
                    highlightColor: primaryColor.withOpacity(0.03),
                    child: Column(
                      children: [
                        // Progress bar at top
                        Container(
                          height: 3,
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.06),
                          ),
                          alignment: Alignment.centerLeft,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: constraints.maxWidth * progress,
                                height: 3,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [primaryColor, primaryLight],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        // Content row
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              children: [
                                // Album art
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: primaryColor.withOpacity(0.12),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: CachedNetworkImage(
                                      imageUrl:
                                          imageUrl ??
                                          'https://algodream.in/admin/uploads/default_art.png',
                                      fit: BoxFit.cover,
                                      placeholder:
                                          (context, url) => Container(
                                            color: primaryColor.withOpacity(0.06),
                                            child: Icon(
                                              Icons.music_note_rounded,
                                              color: primaryColor.withOpacity(0.4),
                                              size: 22,
                                            ),
                                          ),
                                      errorWidget:
                                          (context, url, error) => Container(
                                            color: primaryColor.withOpacity(0.06),
                                            child: Icon(
                                              Icons.music_note_rounded,
                                              color: primaryColor.withOpacity(0.4),
                                              size: 22,
                                            ),
                                          ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                // Track info
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        height: 18,
                                        child: Marquee(
                                          text: title,
                                          style: GoogleFonts.poppins(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF1A1A2E),
                                            letterSpacing: 0.2,
                                          ),
                                          scrollAxis: Axis.horizontal,
                                          blankSpace: 40.0,
                                          velocity: 30.0,
                                          pauseAfterRound: const Duration(
                                            seconds: 2,
                                          ),
                                          startPadding: 0.0,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        artist,
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: primaryColor.withOpacity(0.65),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 1),
                                      Row(
                                        children: [
                                          Text(
                                            _formatDuration(_position),
                                            style: GoogleFonts.poppins(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.grey.shade400,
                                            ),
                                          ),
                                          Text(
                                            " / ",
                                            style: GoogleFonts.poppins(
                                              fontSize: 9,
                                              color: Colors.grey.shade300,
                                            ),
                                          ),
                                          Text(
                                            _formatDuration(_duration),
                                            style: GoogleFonts.poppins(
                                              fontSize: 9,
                                              color: Colors.grey.shade400,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                // Controls
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Previous
                                    _miniCtrlBtn(
                                      icon: Icons.skip_previous_rounded,
                                      onTap: _handlePreviousTrack,
                                      size: 24,
                                    ),
                                    const SizedBox(width: 4),
                                    // Play/Pause - green circle
                                    GestureDetector(
                                      onTap: () async {
                                        if (_isPlaying) {
                                          await _player.pause();
                                        } else {
                                          if (_isNohaPlayerActive) {
                                            coordPlayerPlayback(true);
                                          } else {
                                            coordPlayerPlayback(false);
                                          }
                                          await _player.play();
                                        }
                                      },
                                      child: Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [primaryColor, primaryLight],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          ),
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: primaryColor.withOpacity(0.25),
                                              blurRadius: 10,
                                              offset: const Offset(0, 3),
                                            ),
                                          ],
                                        ),
                                        child: Center(
                                          child: _isBuffering
                                              ? const SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    valueColor:
                                                        AlwaysStoppedAnimation<Color>(
                                                      Colors.white,
                                                    ),
                                                  ),
                                                )
                                              : Icon(
                                                  _isPlaying
                                                      ? Icons.pause_rounded
                                                      : Icons.play_arrow_rounded,
                                                  color: Colors.white,
                                                  size: 26,
                                                ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    // Next
                                    _miniCtrlBtn(
                                      icon: Icons.skip_next_rounded,
                                      onTap: _handleNextTrack,
                                      size: 24,
                                    ),
                                    const SizedBox(width: 2),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Close button
                  Positioned(
                    top: 5,
                    right: 5,
                    child: GestureDetector(
                      onTap: _closeMiniPlayer,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          color: Colors.grey.shade500,
                          size: 13,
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
    );
  }

  Widget _miniCtrlBtn({
    required IconData icon,
    required VoidCallback onTap,
    required double size,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            icon,
            color: primaryColor,
            size: size,
          ),
        ),
      ),
    );
  }
}

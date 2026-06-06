import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'upload_content_screen.dart';

class RecorderScreen extends StatefulWidget {
  final String type; // 'marsiya_audio' or 'noha_audio'
  const RecorderScreen({super.key, required this.type});

  @override
  State<RecorderScreen> createState() => _RecorderScreenState();
}

class _RecorderScreenState extends State<RecorderScreen>
    with SingleTickerProviderStateMixin {
  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;
  bool _isPaused   = false;
  bool _isSaved    = false;      // after Save is tapped
  String? _recordedPath;
  Duration _elapsed = Duration.zero;

  late AnimationController _pulseCtrl;
  late Animation<double>   _pulseAnim;

  static const _green = Color(0xFF0B3D2E);

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.18)
        .animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
    _pulseCtrl.stop();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _recorder.dispose();
    super.dispose();
  }

  String get _displayType => widget.type == 'marsiya_audio' ? 'Marsiya' : 'Noha';

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ── Permission + Start ──────────────────────────────────────────────────────
  Future<void> _startRecording() async {
    // hasPermission() triggers the native iOS "Allow / Don't Allow" popup on first call
    final hasPerm = await _recorder.hasPermission();
    if (!hasPerm) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          'Microphone access denied. Enable it in Settings → Kashmiri Marsiya → Microphone.',
          style: GoogleFonts.poppins(color: Colors.white, fontSize: 12),
        ),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          textColor: Colors.white,
          label: 'Settings',
          onPressed: () async => openAppSettings(),
        ),
      ));
      return;
    }

    final dir  = await getTemporaryDirectory();
    final path = '${dir.path}/rec_${DateTime.now().millisecondsSinceEpoch}.m4a';

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
      ),
      path: path,
    );

    _recordedPath = path;
    _elapsed      = Duration.zero;
    _isSaved      = false;
    setState(() { _isRecording = true; _isPaused = false; });
    _pulseCtrl.repeat(reverse: true);
    _tickTimer();
  }

  // ── Timer ───────────────────────────────────────────────────────────────────
  void _tickTimer() async {
    while (_isRecording && mounted) {
      await Future.delayed(const Duration(seconds: 1));
      if (_isRecording && !_isPaused && mounted) {
        setState(() => _elapsed += const Duration(seconds: 1));
      }
    }
  }

  // ── Controls ────────────────────────────────────────────────────────────────
  Future<void> _pause() async {
    await _recorder.pause();
    _pulseCtrl.stop(); _pulseCtrl.reset();
    setState(() => _isPaused = true);
  }

  Future<void> _resume() async {
    await _recorder.resume();
    _pulseCtrl.repeat(reverse: true);
    setState(() => _isPaused = false);
  }

  /// Stop recording and mark as saved — stays on screen with action buttons
  Future<void> _save() async {
    final path = await _recorder.stop();
    _pulseCtrl.stop(); _pulseCtrl.reset();
    if (path != null) _recordedPath = path;
    setState(() { _isRecording = false; _isPaused = false; _isSaved = true; });
  }

  /// Discard current recording and reset to start state
  void _discard() {
    if (_recordedPath != null) {
      try { File(_recordedPath!).deleteSync(); } catch (_) {}
    }
    setState(() { _recordedPath = null; _elapsed = Duration.zero; _isSaved = false; });
  }

  /// Download — copy to Downloads-accessible path
  Future<void> _download() async {
    if (_recordedPath == null) return;
    try {
      final ts    = DateTime.now().millisecondsSinceEpoch;
      final dest  = Directory('/var/mobile/Media/Downloads');
      if (!dest.existsSync()) dest.createSync(recursive: true);
      File(_recordedPath!).copySync('${dest.path}/${_displayType}_$ts.m4a');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: _green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text('Saved to Downloads!', style: GoogleFonts.poppins(color: Colors.white)),
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text('Could not save: $e', style: GoogleFonts.poppins(color: Colors.white, fontSize: 12)),
      ));
    }
  }

  /// Proceed to Upload — passes recorded file + correct type + correct category filter
  void _proceedToUpload() {
    if (_recordedPath == null) return;
    // Derive allowedCategory from the recorder type so upload screen shows ONLY the right type
    final category = widget.type == 'marsiya_audio' ? 'zakir' : 'noha khan';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UploadContentScreen(
          allowedCategory:     category,
          preselectedType:     widget.type,
          preselectedFilePath: _recordedPath,
        ),
      ),
    );
  }

  // ── Build ───────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.arrow_back_ios_new, color: Colors.black87, size: 16),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Record $_displayType',
            style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.black87)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          child: Column(
            children: [
              const Spacer(flex: 2),

              // ── Animated Mic ──────────────────────────────────────────
              ScaleTransition(
                scale: _isRecording && !_isPaused ? _pulseAnim : const AlwaysStoppedAnimation(1.0),
                child: Container(
                  width: 140, height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isSaved
                        ? _green.withOpacity(0.08)
                        : (_isRecording
                            ? (_isPaused ? Colors.grey.shade100 : Colors.red.shade50)
                            : _green.withOpacity(0.08)),
                    boxShadow: _isRecording && !_isPaused
                        ? [BoxShadow(color: Colors.red.withOpacity(0.25), blurRadius: 30, spreadRadius: 6)]
                        : (_isSaved ? [BoxShadow(color: _green.withOpacity(0.2), blurRadius: 24, spreadRadius: 4)] : []),
                  ),
                  child: Icon(
                    _isSaved
                        ? Icons.check_circle_rounded
                        : (_isRecording
                            ? (_isPaused ? Icons.pause_circle_filled_rounded : Icons.mic_rounded)
                            : (_recordedPath != null ? Icons.check_circle_rounded : Icons.mic_none_rounded)),
                    size: 68,
                    color: _isSaved
                        ? _green
                        : (_isRecording
                            ? (_isPaused ? Colors.grey.shade400 : Colors.red.shade600)
                            : (_recordedPath != null ? _green : _green.withOpacity(0.4))),
                  ),
                ),
              ),

              const SizedBox(height: 28),

              Text(
                _isSaved
                    ? 'Recording Saved!'
                    : (_isRecording
                        ? (_isPaused ? 'Recording Paused' : 'Recording $_displayType...')
                        : 'Tap to start recording'),
                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
              ),

              const SizedBox(height: 8),

              // Timer pill
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                decoration: BoxDecoration(
                  color: _isRecording ? Colors.red.shade50 : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _fmt(_elapsed),
                  style: GoogleFonts.poppins(
                    fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: 3,
                    color: _isRecording ? Colors.red.shade600 : Colors.grey.shade400,
                  ),
                ),
              ),

              // LIVE/PAUSED indicator
              if (_isRecording) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 8, height: 8,
                      decoration: BoxDecoration(
                        color: _isPaused ? Colors.grey : Colors.red, shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _isPaused ? 'PAUSED' : 'LIVE',
                      style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5,
                          color: _isPaused ? Colors.grey : Colors.red),
                    ),
                  ]),
                ),
              ],

              const Spacer(flex: 2),

              // ── Controls ─────────────────────────────────────────────
              // State 1: Not yet started
              if (!_isRecording && !_isSaved && _recordedPath == null)
                _bigBtn(onTap: _startRecording, color: _green, icon: Icons.mic_rounded, label: 'Start Recording'),

              // State 2: Recording — 3 buttons: Pause | Stop | Save
              if (_isRecording)
                Row(children: [
                  // Pause / Resume
                  Expanded(child: _smallBtn(
                    onTap: _isPaused ? _resume : _pause,
                    color: Colors.orange.shade600,
                    icon: _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    label: _isPaused ? 'Resume' : 'Pause',
                  )),
                  const SizedBox(width: 10),
                  // Stop (stops + marks as paused state — NOT saved yet)
                  Expanded(child: _smallBtn(
                    onTap: () async {
                      final path = await _recorder.stop();
                      _pulseCtrl.stop(); _pulseCtrl.reset();
                      if (path != null) _recordedPath = path;
                      setState(() { _isRecording = false; _isPaused = false; });
                    },
                    color: Colors.red.shade700,
                    icon: Icons.stop_rounded,
                    label: 'Stop',
                  )),
                  const SizedBox(width: 10),
                  // Save
                  Expanded(child: _smallBtn(
                    onTap: _save,
                    color: _green,
                    icon: Icons.save_rounded,
                    label: 'Save',
                  )),
                ]),

              // State 3: Stopped (not saved yet) — show Save + Discard
              if (!_isRecording && !_isSaved && _recordedPath != null) ...[
                _bigBtn(onTap: _save, color: _green, icon: Icons.save_rounded, label: 'Save Recording'),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _discard,
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 18),
                  label: Text('Discard & Record Again', style: GoogleFonts.poppins(color: Colors.red, fontWeight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.red.shade200),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    minimumSize: const Size(double.infinity, 48),
                  ),
                ),
              ],

              // State 4: Saved — Proceed to Upload + Download + Discard
              if (_isSaved) ...[
                _bigBtn(onTap: _proceedToUpload, color: _green, icon: Icons.upload_rounded, label: 'Proceed to Upload'),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _download,
                      icon: Icon(Icons.download_rounded, color: _green, size: 18),
                      label: Text('Download', style: GoogleFonts.poppins(color: _green, fontWeight: FontWeight.w600)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: _green.withOpacity(0.4)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        minimumSize: const Size(0, 48),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _discard,
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 18),
                      label: Text('Discard', style: GoogleFonts.poppins(color: Colors.red, fontWeight: FontWeight.w600)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.red.shade200),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        minimumSize: const Size(0, 48),
                      ),
                    ),
                  ),
                ]),
              ],

              const SizedBox(height: 24),
              Text(
                'Recorded audio will be uploaded as $_displayType content.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade400, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bigBtn({required VoidCallback onTap, required Color color, required IconData icon, required String label}) =>
      SizedBox(
        width: double.infinity, height: 56,
        child: ElevatedButton.icon(
          onPressed: onTap,
          icon: Icon(icon, color: Colors.white, size: 22),
          label: Text(label, style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
          style: ElevatedButton.styleFrom(backgroundColor: color, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
        ),
      );

  Widget _smallBtn({required VoidCallback onTap, required Color color, required IconData icon, required String label}) =>
      SizedBox(
        height: 52,
        child: ElevatedButton.icon(
          onPressed: onTap,
          icon: Icon(icon, color: Colors.white, size: 18),
          label: Text(label, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
          style: ElevatedButton.styleFrom(backgroundColor: color, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        ),
      );
}

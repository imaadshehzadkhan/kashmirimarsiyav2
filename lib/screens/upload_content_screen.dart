import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconly/iconly.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import '../services/auth_service.dart';

class UploadContentScreen extends StatefulWidget {
  final String allowedCategory; // 'zakir' | 'noha khan' | 'both' | ''
  final String? preselectedType;
  final String? preselectedFilePath;

  const UploadContentScreen({
    super.key,
    this.allowedCategory = '',
    this.preselectedType,
    this.preselectedFilePath,
  });

  @override
  State<UploadContentScreen> createState() => _UploadContentScreenState();
}

class _UploadContentScreenState extends State<UploadContentScreen> {
  static const Color primaryColor = Color(0xFF0B3D2E);

  final _titleController    = TextEditingController();
  final _durationController = TextEditingController();

  String? _selectedType;
  PlatformFile? _selectedFile;
  bool _isUploading    = false;
  bool _detectingDur   = false;
  double _uploadProgress = 0;
  String _statusMessage  = '';

  // Audio content types only — no PDFs
  static const List<Map<String, dynamic>> _allContentTypes = [
    {
      'value': 'marsiya_audio',
      'label': 'Marsiya Audio',
      'icon': Icons.library_music_rounded,
      'accept': ['mp3', 'm4a', 'aac', 'wav', 'ogg'],
      'category': 'zakir',
    },
    {
      'value': 'noha_audio',
      'label': 'Noha Audio',
      'icon': Icons.mic_rounded,
      'accept': ['mp3', 'm4a', 'aac', 'wav', 'ogg'],
      'category': 'noha',
    },
  ];

  // Filter based on allowedCategory — audio types only
  List<Map<String, dynamic>> get _contentTypes {
    final cat = widget.allowedCategory.toLowerCase();
    if (cat.isEmpty) return _allContentTypes;
    final isBoth  = cat.contains('both') || (cat.contains('zakir') && cat.contains('noha'));
    if (isBoth) return _allContentTypes;
    return _allContentTypes.where((t) {
      final tc = t['category'] as String;
      return cat.contains(tc);
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    // Set type — preselectedType overrides the default
    _selectedType = widget.preselectedType ?? _contentTypes.first['value'] as String;
    // Load pre-recorded file from RecorderScreen if provided
    if (widget.preselectedFilePath != null) {
      _loadPreselectedFile(widget.preselectedFilePath!);
    }
  }

  Future<void> _loadPreselectedFile(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return;
      final bytes    = await file.readAsBytes();
      final name     = path.split('/').last;
      final platform = PlatformFile(name: name, size: bytes.length, bytes: bytes, path: path);
      setState(() {
        _selectedFile  = platform;
        _detectingDur  = true;
      });
      await _detectDurationFromPath(path);
    } catch (e) {
      debugPrint('loadPreselectedFile error: $e');
      if (mounted) setState(() => _detectingDur = false);
    }
  }

  Future<void> _detectDurationFromPath(String path) async {
    try {
      final player = AudioPlayer();
      await player.setFilePath(path);
      final dur = player.duration;
      await player.dispose();
      if (dur != null && mounted) {
        final mm = dur.inMinutes.remainder(60).toString().padLeft(2, '0');
        final ss = dur.inSeconds.remainder(60).toString().padLeft(2, '0');
        _durationController.text = '$mm:$ss';
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _detectingDur = false);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _currentTypeData =>
      _contentTypes.firstWhere(
        (t) => t['value'] == _selectedType,
        orElse: () => _contentTypes.first,
      );

  bool get _isAudio => (_selectedType ?? '').contains('audio');

  List<String> get _allowedExtensions =>
      List<String>.from(_currentTypeData['accept'] as List);

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        setState(() {
          _selectedFile = file;
          _durationController.text = '';
          _detectingDur = true;
        });
        // Auto-detect duration using just_audio
        await _detectDuration(file);
      }
    } catch (e) {
      _showSnack('Error picking file: $e', isError: true);
    }
  }

  // Write bytes to a temp file and let just_audio read the duration
  Future<void> _detectDuration(PlatformFile file) async {
    try {
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) { setState(() => _detectingDur = false); return; }

      final dir  = await getTemporaryDirectory();
      final tmp  = File('${dir.path}/${file.name}');
      await tmp.writeAsBytes(bytes);

      final player = AudioPlayer();
      await player.setFilePath(tmp.path);
      final dur = player.duration;
      await player.dispose();
      await tmp.delete().catchError((_) {});

      if (dur != null && mounted) {
        final mm = dur.inMinutes.remainder(60).toString().padLeft(2, '0');
        final ss = dur.inSeconds.remainder(60).toString().padLeft(2, '0');
        _durationController.text = '$mm:$ss';
      }
    } catch (_) {
      // If detection fails, leave field empty — user fills manually
    } finally {
      if (mounted) setState(() => _detectingDur = false);
    }
  }

  Future<void> _upload() async {
    if (_titleController.text.trim().isEmpty) {
      _showSnack('Please enter a title.', isError: true);
      return;
    }
    if (_selectedFile == null) {
      _showSnack('Please select a file.', isError: true);
      return;
    }
    final dur = _durationController.text.trim();
    if (_isAudio && dur.isEmpty) {
      _showSnack('Please enter the duration (e.g. 04:30).', isError: true);
      return;
    }

    final bytes = _selectedFile!.bytes;
    if (bytes == null || bytes.isEmpty) {
      _showSnack('Failed to read file.', isError: true);
      return;
    }

    const maxBytes = 115 * 1024 * 1024;
    if (_isAudio && bytes.length > maxBytes) {
      _showSnack('File too large. Maximum duration is 2 hours (≈115 MB).', isError: true);
      return;
    } else if (!_isAudio && bytes.length > 50 * 1024 * 1024) {
      _showSnack('File too large. Maximum PDF size is 50 MB.', isError: true);
      return;
    }

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.1;
      _statusMessage = 'Uploading...';
    });

    final result = await AuthService.uploadContent(
      type: _selectedType ?? _contentTypes.first['value'] as String,
      title: _titleController.text.trim(),
      fileBytes: bytes,
      fileName: _selectedFile!.name,
      duration: _isAudio ? dur : null,
    );

    if (!mounted) return;

    if (result['status'] == 'success') {
      setState(() {
        _uploadProgress = 1.0;
        _statusMessage = 'Upload successful!';
      });
      await Future.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      Navigator.pop(context);
      _showSnack('Content uploaded successfully!');
    } else {
      setState(() {
        _isUploading = false;
        _statusMessage = '';
      });
      _showSnack(result['message'] ?? 'Upload failed.', isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.poppins()),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Top gradient
          Container(
            height: 200,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0B3D2E), Color(0xFF0A5C3C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),

                  // Back
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  Text(
                    'Upload Content',
                    style: GoogleFonts.poppins(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'Share your Marsiya or Noha with listeners',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.white70,
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Card
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Content type
                        _buildLabel('Content Type'),
                        const SizedBox(height: 12),
                        _buildTypeGrid(),

                        const SizedBox(height: 22),

                        // Title
                        _buildLabel('Title *'),
                        const SizedBox(height: 8),
                        _buildTextField(
                          controller: _titleController,
                          hint: 'Enter title…',
                          icon: IconlyLight.paper,
                        ),

                        const SizedBox(height: 22),

                        // File picker
                        _buildLabel(
                          'Select File * (${_allowedExtensions.join(', ').toUpperCase()})',
                        ),
                        const SizedBox(height: 10),
                        _buildFilePicker(),

                        const SizedBox(height: 22),

                        // Duration — auto-detected, manually editable
                        if (_isAudio) ...[
                          _buildLabel('Duration * (MM:SS)'),
                          const SizedBox(height: 8),
                          if (_detectingDur)
                            Container(
                              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Row(children: [
                                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: primaryColor)),
                                const SizedBox(width: 12),
                                Text('Detecting duration…', style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade500)),
                              ]),
                            )
                          else
                            _buildTextField(controller: _durationController, hint: 'e.g. 04:30', icon: Icons.timer_outlined),
                        ],

                        if (_isUploading) ...[
                          const SizedBox(height: 20),
                          _buildProgressSection(),
                        ] else ...[
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton.icon(
                              onPressed: _upload,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: const Icon(Icons.upload_rounded),
                              label: Text(
                                'Upload',
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Colors.black87,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: TextField(
        controller: controller,
        style: GoogleFonts.poppins(fontSize: 14, color: Colors.black87),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle:
              GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade400),
          prefixIcon: Icon(icon, color: Colors.grey.shade500, size: 20),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildTypeGrid() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _contentTypes.map((type) {
        final isSelected = _selectedType == type['value'];
        return GestureDetector(
          onTap: () => setState(() {
            _selectedType = type['value'] as String;
            _selectedFile = null;
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? primaryColor.withOpacity(0.08)
                  : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isSelected ? primaryColor : Colors.grey.shade200,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  type['icon'] as IconData,
                  size: 15,
                  color: isSelected ? primaryColor : Colors.grey.shade500,
                ),
                const SizedBox(width: 6),
                Text(
                  type['label'] as String,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected ? primaryColor : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildFilePicker() {
    return GestureDetector(
      onTap: _pickFile,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _selectedFile != null
              ? primaryColor.withOpacity(0.04)
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _selectedFile != null
                ? primaryColor.withOpacity(0.4)
                : Colors.grey.shade200,
            style: BorderStyle.solid,
          ),
        ),
        child: _selectedFile == null
            ? Column(
                children: [
                  Icon(
                    _isAudio ? Icons.audio_file_rounded : Icons.picture_as_pdf,
                    size: 40,
                    color: Colors.grey.shade300,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Tap to select ${_allowedExtensions.join(' / ').toUpperCase()} file',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.grey.shade500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              )
            : Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _isAudio
                          ? Icons.audio_file_rounded
                          : Icons.picture_as_pdf_rounded,
                      color: primaryColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedFile!.name,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          _formatFileSize(_selectedFile!.size),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _selectedFile = null),
                    child: Icon(Icons.close, color: Colors.grey.shade400, size: 20),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildProgressSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _statusMessage,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: primaryColor,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: _uploadProgress,
            backgroundColor: Colors.grey.shade100,
            valueColor: const AlwaysStoppedAnimation(primaryColor),
            minHeight: 8,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${(_uploadProgress * 100).toInt()}%',
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: Colors.grey.shade500,
          ),
        ),
      ],
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';

// ─── Country model ────────────────────────────────────────────────────────────
class _Country {
  final String flag, name, code;
  const _Country(this.flag, this.name, this.code);
}

const List<_Country> _countries = [
  _Country('🇮🇳', 'India', '+91'),
  _Country('🇺🇸', 'United States', '+1'),
  _Country('🇬🇧', 'United Kingdom', '+44'),
  _Country('🇦🇺', 'Australia', '+61'),
  _Country('🇨🇦', 'Canada', '+1'),
  _Country('🇦🇪', 'UAE', '+971'),
  _Country('🇸🇦', 'Saudi Arabia', '+966'),
  _Country('🇶🇦', 'Qatar', '+974'),
  _Country('🇰🇼', 'Kuwait', '+965'),
  _Country('🇴🇲', 'Oman', '+968'),
  _Country('🇧🇭', 'Bahrain', '+973'),
  _Country('🇵🇰', 'Pakistan', '+92'),
  _Country('🇧🇩', 'Bangladesh', '+880'),
  _Country('🇳🇿', 'New Zealand', '+64'),
  _Country('🇩🇪', 'Germany', '+49'),
  _Country('🇫🇷', 'France', '+33'),
  _Country('🇷🇺', 'Russia', '+7'),
  _Country('🇮🇷', 'Iran', '+98'),
  _Country('🇮🇶', 'Iraq', '+964'),
  _Country('🇨🇳', 'China', '+86'),
  _Country('🇯🇵', 'Japan', '+81'),
  _Country('🇸🇬', 'Singapore', '+65'),
  _Country('🇲🇾', 'Malaysia', '+60'),
];

class PhoneInputScreen extends StatefulWidget {
  const PhoneInputScreen({super.key});
  @override
  State<PhoneInputScreen> createState() => _PhoneInputScreenState();
}

class _PhoneInputScreenState extends State<PhoneInputScreen>
    with SingleTickerProviderStateMixin {
  final _phoneCtrl = TextEditingController();
  _Country _selected = _countries[0]; // India default

  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  static const _green = Color(0xFF0B3D2E);

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero)
        .animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut));
    _animCtrl.forward();
    // Pre-cache karbala image for instant display
    WidgetsBinding.instance.addPostFrameCallback((_) {
      precacheImage(const AssetImage('assets/images/karbala.jpg'), context);
    });
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _showCountryPicker() async {
    final query = ValueNotifier<String>('');
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.92,
          builder: (_, scrollCtrl) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                children: [
                  // Handle
                  Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                  ),
                  const SizedBox(height: 16),
                  Text('Select Country', style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  // Search
                  TextField(
                    onChanged: (v) => query.value = v.toLowerCase(),
                    decoration: InputDecoration(
                      hintText: 'Search country...',
                      hintStyle: GoogleFonts.poppins(color: Colors.grey.shade400),
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ValueListenableBuilder<String>(
                      valueListenable: query,
                      builder: (_, q, __) {
                        final filtered = _countries
                            .where((c) => c.name.toLowerCase().contains(q) || c.code.contains(q))
                            .toList();
                        return ListView.separated(
                          controller: scrollCtrl,
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => Divider(color: Colors.grey.shade100, height: 1),
                          itemBuilder: (_, i) {
                            final c = filtered[i];
                            final isChosen = c.code == _selected.code && c.name == _selected.name;
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              leading: Text(c.flag, style: const TextStyle(fontSize: 26)),
                              title: Text(c.name, style: GoogleFonts.poppins(fontSize: 14, fontWeight: isChosen ? FontWeight.w600 : FontWeight.normal)),
                              trailing: Text(
                                c.code,
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: isChosen ? _green : Colors.grey.shade500,
                                ),
                              ),
                              selected: isChosen,
                              selectedTileColor: _green.withOpacity(0.06),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              onTap: () {
                                setState(() => _selected = c);
                                Navigator.pop(context);
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _submit() async {
    final raw = _phoneCtrl.text.trim().replaceAll(RegExp(r'[^\d]'), '');
    if (raw.isEmpty || raw.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Text('Enter a valid phone number', style: GoogleFonts.poppins(color: Colors.white)),
        ),
      );
      return;
    }
    
    final auth = context.read<AuthProvider>();
    await auth.sendOtp('${_selected.code}$raw');
    
    // Once successful, PhoneInputScreen needs to pop itself to reveal 
    // the OtpLoginScreen that was rendered underneath by ProfileTabScreen.
    if (mounted && auth.status == AuthStatus.phoneEntered) {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // ── Hero Banner with karbala.jpg ─────────────────────────────
          ClipRRect(
            borderRadius: const BorderRadius.only(
              bottomLeft:  Radius.circular(36),
              bottomRight: Radius.circular(36),
            ),
            child: SizedBox(
              width: double.infinity,
              height: MediaQuery.of(context).size.height * 0.30,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Karbala background image
                  Image.asset(
                    'assets/images/karbala.jpg',
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                  ),
                  // Lighter overlay — just enough for text, image clearly visible
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withOpacity(0.35),
                          const Color(0xFF0B3D2E).withOpacity(0.55),
                        ],
                      ),
                    ),
                  ),
                  // Text content
                  Positioned(
                    left: 28,
                    right: 28,
                    bottom: 32,
                    child: FadeTransition(
                      opacity: _fadeAnim,
                      child: SlideTransition(
                        position: _slideAnim,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 50, height: 50,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.18),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 28),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Kashmiri Marsiya',
                              style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Join us in preserving our heritage.',
                              style: GoogleFonts.poppins(fontSize: 12.5, color: Colors.white.withOpacity(0.82), height: 1.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Top safe area padding + back button
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 8,
                    left: 16,
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.25),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withOpacity(0.4),
                            width: 1,
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Form Area ────────────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
              child: FadeTransition(
                opacity: _fadeAnim,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Enter Your WhatsApp-linked Number',
                      style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "We'll send a 6-digit code to your WhatsApp.",
                      style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade500),
                    ),

                    const SizedBox(height: 28),

                    // Phone Input with Country Picker
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          // Country Picker Button
                          GestureDetector(
                            onTap: _showCountryPicker,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                              decoration: BoxDecoration(
                                color: _green.withOpacity(0.08),
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(16),
                                  bottomLeft: Radius.circular(16),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_selected.flag, style: const TextStyle(fontSize: 20)),
                                  const SizedBox(width: 6),
                                  Text(
                                    _selected.code,
                                    style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: _green, fontSize: 14),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(Icons.arrow_drop_down_rounded, color: _green, size: 20),
                                ],
                              ),
                            ),
                          ),
                          Container(width: 1, height: 52, color: Colors.grey.shade200),
                          Expanded(
                            child: TextField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              style: GoogleFonts.poppins(fontSize: 17, color: Colors.black87, letterSpacing: 1.5),
                              decoration: InputDecoration(
                                hintText: 'Phone number',
                                hintStyle: GoogleFonts.poppins(fontSize: 14, color: Colors.grey.shade400),
                                border: InputBorder.none,
                                counterText: '',
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                              ),
                              onSubmitted: (_) => _submit(),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),
                    Text(
                      'Select your country code by tapping the flag',
                      style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade400),
                    ),

                    if (auth.errorMessage != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade100),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline_rounded, color: Colors.red.shade600, size: 18),
                            const SizedBox(width: 8),
                            Expanded(child: Text(auth.errorMessage!, style: GoogleFonts.poppins(color: Colors.red.shade700, fontSize: 13))),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 28),

                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: auth.isLoading ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _green,
                          disabledBackgroundColor: _green.withOpacity(0.5),
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: auth.isLoading
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Continue',
                                    style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
                                ],
                              ),
                      ),
                    ),

                    const SizedBox(height: 24),
                    Center(
                      child: Text(
                        '🔒  Your number is never shared publicly.',
                        style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade400),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

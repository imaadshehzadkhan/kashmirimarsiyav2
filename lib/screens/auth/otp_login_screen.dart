import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';

class OtpLoginScreen extends StatefulWidget {
  final String phone;
  const OtpLoginScreen({super.key, required this.phone});

  @override
  State<OtpLoginScreen> createState() => _OtpLoginScreenState();
}

class _OtpLoginScreenState extends State<OtpLoginScreen>
    with SingleTickerProviderStateMixin {
  final _ctrl  = TextEditingController();
  final _focus = FocusNode();

  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;

  static const _green = Color(0xFF0B3D2E);

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _animCtrl.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });

    _ctrl.addListener(() {
      if (mounted) setState(() {});
      if (_ctrl.text.length == 6) {
        Future.delayed(const Duration(milliseconds: 80), _verify);
      }
    });
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _verify() {
    final code = _ctrl.text.trim();
    if (code.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Text('Please enter all 6 digits',
              style: GoogleFonts.poppins(color: Colors.white)),
        ),
      );
      return;
    }
    context.read<AuthProvider>().verifyOtp(code);
  }

  void _resend() => context.read<AuthProvider>().sendOtp(widget.phone);

  /// Go back: reset auth to unauthenticated so ProfileTabScreen
  /// shows HeritageLandingScreen again. No Navigator.pop() needed —
  /// the screen is embedded (not pushed), so popping would expose a
  /// black route underneath.
  void _goBack() {
    FocusScope.of(context).unfocus();
    context.read<AuthProvider>().cancelLogin();
  }

  @override
  Widget build(BuildContext context) {
    final auth   = context.watch<AuthProvider>();
    final digits = _ctrl.text.padRight(6).split('');

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        // Keep layout when keyboard appears — SingleChildScrollView handles it
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.arrow_back_ios_new,
                  color: Colors.black87, size: 16),
            ),
            onPressed: _goBack,
          ),
        ),
        body: FadeTransition(
          opacity: _fadeAnim,
          child: GestureDetector(
            onTap: () => _focus.requestFocus(),
            child: SingleChildScrollView(
              // Extra padding at bottom so content scrolls above keyboard
              padding: EdgeInsets.fromLTRB(
                28,
                8,
                28,
                MediaQuery.of(context).viewInsets.bottom + 32,
              ),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── WhatsApp icon pill ──────────────────────────────
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: const Color(0xFF25D366).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(Icons.chat_bubble_rounded,
                        color: Color(0xFF25D366), size: 30),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'Enter Verification Code',
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 6),
                  RichText(
                    text: TextSpan(
                      style: GoogleFonts.poppins(
                          fontSize: 14, color: Colors.grey.shade500),
                      children: [
                        const TextSpan(text: 'A 6-digit code was sent to '),
                        TextSpan(
                          text: widget.phone,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        const TextSpan(text: ' via WhatsApp.'),
                      ],
                    ),
                  ),

                  const SizedBox(height: 36),

                  // ── Hidden real TextField ─────────────────────────
                  SizedBox(
                    width: 0,
                    height: 0,
                    child: TextField(
                      controller: _ctrl,
                      focusNode: _focus,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        counterText: '',
                      ),
                      style: const TextStyle(
                          color: Colors.transparent, fontSize: 1),
                      cursorColor: Colors.transparent,
                      showCursor: false,
                      enableInteractiveSelection: false,
                    ),
                  ),

                  // ── Visual OTP Boxes ──────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(6, (i) {
                      final char     = digits[i].trim();
                      final isFilled  = char.isNotEmpty;
                      final isCurrent = _ctrl.text.length == i;

                      return GestureDetector(
                        onTap: () => _focus.requestFocus(),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 46,
                          height: 58,
                          decoration: BoxDecoration(
                            color: isFilled
                                ? _green.withValues(alpha: 0.06)
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isCurrent
                                  ? _green
                                  : (isFilled
                                      ? _green.withValues(alpha: 0.4)
                                      : Colors.grey.shade200),
                              width: isCurrent ? 2.5 : 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: isFilled
                              ? Text(
                                  char,
                                  style: GoogleFonts.poppins(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                )
                              : (isCurrent
                                  ? AnimatedOpacity(
                                      opacity: 1,
                                      duration:
                                          const Duration(milliseconds: 500),
                                      child: Container(
                                          width: 2,
                                          height: 24,
                                          color: _green),
                                    )
                                  : null),
                        ),
                      );
                    }),
                  ),

                  // ── Error message ────────────────────────────────
                  if (auth.errorMessage != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.shade100),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline,
                              color: Colors.red.shade600, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              auth.errorMessage!,
                              style: GoogleFonts.poppins(
                                  color: Colors.red.shade700, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 28),

                  // ── Verify button ────────────────────────────────
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: auth.isLoading ? null : _verify,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _green,
                        disabledBackgroundColor:
                            _green.withValues(alpha: 0.5),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      child: auth.isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2.5),
                            )
                          : Text(
                              'Verify & Continue',
                              style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Resend ───────────────────────────────────────
                  Center(
                    child: TextButton(
                      onPressed: auth.isLoading ? null : _resend,
                      child: RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: "Didn't receive it? ",
                              style: GoogleFonts.poppins(
                                  color: Colors.grey.shade500, fontSize: 13),
                            ),
                            TextSpan(
                              text: 'Resend Code',
                              style: GoogleFonts.poppins(
                                  color: _green,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Bottom breathing room
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

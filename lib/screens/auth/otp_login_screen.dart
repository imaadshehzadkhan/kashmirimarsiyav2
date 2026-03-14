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
  // ── Single hidden TextField approach ──────────────────────────
  // This prevents the keyboard from hiding between box taps.
  final _ctrl = TextEditingController();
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
      setState(() {});
      // Auto-verify when 6 digits entered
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text(
            'Please enter all 6 digits',
            style: GoogleFonts.poppins(color: Colors.white),
          ),
        ),
      );
      return;
    }
    context.read<AuthProvider>().verifyOtp(code);
  }

  void _resend() => context.read<AuthProvider>().sendOtp(widget.phone);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final digits = _ctrl.text.padRight(6).split(''); // always 6 chars for UI

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        context.read<AuthProvider>().cancelLogin();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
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
              child: const Icon(
                Icons.arrow_back_ios_new,
                color: Colors.black87,
                size: 16,
              ),
            ),
            onPressed: () => context.read<AuthProvider>().cancelLogin(),
          ),
        ),
        body: FadeTransition(
          opacity: _fadeAnim,
          child: GestureDetector(
            // Tapping anywhere refocuses the hidden field (keeps keyboard up)
            onTap: () => _focus.requestFocus(),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 8, 28, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: const Color(0xFF25D366).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.chat_bubble_rounded,
                      color: Color(0xFF25D366),
                      size: 30,
                    ),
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
                        fontSize: 14,
                        color: Colors.grey.shade500,
                      ),
                      children: [
                        const TextSpan(text: 'A 6-digit OTP was sent to '),
                        TextSpan(
                          text: widget.phone,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 44),

                  // ── Hidden real TextField ─────────────────────────────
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
                        color: Colors.transparent,
                        fontSize: 1,
                      ),
                      cursorColor: Colors.transparent,
                      showCursor: false,
                      enableInteractiveSelection: false,
                    ),
                  ),

                  // ── Visual OTP Boxes ──────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(6, (i) {
                      final char = digits[i].trim();
                      final isFilled = char.isNotEmpty;
                      final isCurrent = _ctrl.text.length == i;

                      return GestureDetector(
                        onTap: () => _focus.requestFocus(),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 46,
                          height: 58,
                          decoration: BoxDecoration(
                            color:
                                isFilled
                                    ? _green.withOpacity(0.06)
                                    : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color:
                                  isCurrent
                                      ? _green
                                      : (isFilled
                                          ? _green.withOpacity(0.4)
                                          : Colors.grey.shade200),
                              width: isCurrent ? 2.5 : 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child:
                              isFilled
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
                                        duration: const Duration(
                                          milliseconds: 500,
                                        ),
                                        child: Container(
                                          width: 2,
                                          height: 24,
                                          color: _green,
                                        ),
                                      )
                                      : null),
                        ),
                      );
                    }),
                  ),

                  if (auth.errorMessage != null) ...[
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.shade100),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: Colors.red.shade600,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              auth.errorMessage!,
                              style: GoogleFonts.poppins(
                                color: Colors.red.shade700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 32),

                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: auth.isLoading ? null : _verify,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _green,
                        disabledBackgroundColor: _green.withOpacity(0.5),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child:
                          auth.isLoading
                              ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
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

                  const SizedBox(height: 24),
                  Center(
                    child: TextButton(
                      onPressed: auth.isLoading ? null : _resend,
                      child: RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: "Didn't receive it? ",
                              style: GoogleFonts.poppins(
                                color: Colors.grey.shade500,
                                fontSize: 13,
                              ),
                            ),
                            TextSpan(
                              text: 'Resend OTP',
                              style: GoogleFonts.poppins(
                                color: _green,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

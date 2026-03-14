import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';

class PendingApprovalScreen extends StatefulWidget {
  const PendingApprovalScreen({super.key});

  @override
  State<PendingApprovalScreen> createState() => _PendingApprovalScreenState();
}

class _PendingApprovalScreenState extends State<PendingApprovalScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseCtrl;
  late AnimationController _fadeCtrl;
  late Animation<double> _pulseAnim;
  late Animation<double> _fadeAnim;
  bool _refreshed = false;

  static const _green = Color(0xFF0B3D2E);

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..repeat(reverse: true);
    _fadeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))
      ..forward();

    _pulseAnim = Tween<double>(begin: 0.93, end: 1.07)
        .animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  Future<void> _doRefresh() async {
    setState(() => _refreshed = false);
    await context.read<AuthProvider>().refreshStatus();
    // Check after refresh if just approved → show congratulations
    if (mounted) {
      final auth = context.read<AuthProvider>();
      if (auth.justApproved) {
        auth.consumeApproval();
        await _showCongratulations();
      }
    }
  }

  Future<void> _showCongratulations() async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 30, offset: const Offset(0, 10))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 90, height: 90,
                decoration: BoxDecoration(
                  gradient: const RadialGradient(colors: [Color(0xFFFFF9C4), Color(0xFFFFF3E0)]),
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Colors.amber.withOpacity(0.4), blurRadius: 20, spreadRadius: 4)],
                ),
                child: const Icon(Icons.emoji_events_rounded, size: 50, color: Color(0xFFF59E0B)),
              ),
              const SizedBox(height: 24),
              Text('🎉 Congratulations!', textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87)),
              const SizedBox(height: 10),
              Text('Your account has been approved by\nour admin team. Welcome aboard!',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey.shade600, height: 1.6)),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity, height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(backgroundColor: _green, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  child: Text('Go to My Dashboard →', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: Colors.white,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              children: [
                const Spacer(flex: 2),

                // Animated hourglass
                ScaleTransition(
                  scale: _pulseAnim,
                  child: Container(
                    width: 120, height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [Colors.amber.shade100, Colors.amber.shade50]),
                      boxShadow: [BoxShadow(color: Colors.amber.shade200.withOpacity(0.6), blurRadius: 24, spreadRadius: 4)],
                    ),
                    child: const Icon(Icons.hourglass_top_rounded, size: 58, color: Color(0xFFF59E0B)),
                  ),
                ),

                const SizedBox(height: 36),

                Text(
                  'Application Under Review',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87, height: 1.3),
                ),

                const SizedBox(height: 14),

                Text(
                  'Your profile has been successfully submitted.\nOur team reviews all applications within\n24–48 hours.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey.shade500, height: 1.7),
                ),

                const SizedBox(height: 32),

                _step(Icons.check_circle_rounded, 'Profile Submitted', true),
                const SizedBox(height: 12),
                _step(Icons.radio_button_unchecked_rounded, 'Admin Review', false),
                const SizedBox(height: 12),
                _step(Icons.radio_button_unchecked_rounded, 'Account Activated', false),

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
                        Icon(Icons.error_outline, color: Colors.red.shade600, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(auth.errorMessage!, style: GoogleFonts.poppins(color: Colors.red.shade700, fontSize: 13))),
                      ],
                    ),
                  ),
                ],

                const Spacer(flex: 2),

                // Refresh button
                SizedBox(
                  width: double.infinity, height: 54,
                  child: ElevatedButton(
                    onPressed: auth.isLoading ? null : _doRefresh,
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
                              const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
                              const SizedBox(width: 8),
                              Text('Check Approval Status', style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
                            ],
                          ),
                  ),
                ),

                const SizedBox(height: 14),

                TextButton(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => AlertDialog(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        title: Text('Logout?', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                        content: Text('You can login again with the same number later.', style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey.shade600, height: 1.5)),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel', style: GoogleFonts.poppins(color: Colors.grey))),
                          ElevatedButton(
                            onPressed: () { Navigator.pop(context); context.read<AuthProvider>().logout(); },
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                            child: Text('Logout', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    );
                  },
                  child: Text('Use a different number', style: GoogleFonts.poppins(color: Colors.grey.shade500, fontSize: 13)),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _step(IconData icon, String label, bool done) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    decoration: BoxDecoration(
      color: done ? _green.withOpacity(0.06) : Colors.grey.shade50,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: done ? _green.withOpacity(0.2) : Colors.grey.shade200),
    ),
    child: Row(
      children: [
        Icon(icon, color: done ? _green : Colors.grey.shade400, size: 22),
        const SizedBox(width: 12),
        Text(label, style: GoogleFonts.poppins(fontSize: 14, fontWeight: done ? FontWeight.w600 : FontWeight.normal, color: done ? _green : Colors.grey.shade500)),
        const Spacer(),
        if (done) Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: _green, borderRadius: BorderRadius.circular(20)),
          child: Text('Done', style: GoogleFonts.poppins(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
}

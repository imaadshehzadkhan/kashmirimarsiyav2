import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'auth/heritage_landing_screen.dart';
import 'auth/otp_login_screen.dart';
import 'auth/create_profile_screen.dart';
import 'auth/pending_approval_screen.dart';
import 'artist_dashboard_screen.dart';

class ProfileTabScreen extends StatelessWidget {
  const ProfileTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final status = context.watch<AuthProvider>().status;

    switch (status) {
      case AuthStatus.initial:
      case AuthStatus.checking:
        return Scaffold(
          backgroundColor: Colors.white,
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(color: Color(0xFF0B3D2E)),
                const SizedBox(height: 16),
                Text('Checking session...', style: GoogleFonts.poppins(color: Colors.grey.shade600)),
              ],
            ),
          ),
        );
        
      case AuthStatus.unauthenticated:
        return const HeritageLandingScreen();
        
      case AuthStatus.phoneEntered:
        final phone = context.read<AuthProvider>().phoneNumber ?? '';
        return OtpLoginScreen(phone: phone);
        
      case AuthStatus.otpVerifiedNewUser:
        final phone = context.read<AuthProvider>().phoneNumber ?? '';
        final otp = context.read<AuthProvider>().otpCode ?? '';
        return CreateProfileScreen(phone: phone, otp: otp);
        
      case AuthStatus.pending:
        return const PendingApprovalScreen();
        
      case AuthStatus.verified:
        return const ArtistDashboardScreen();
        
      case AuthStatus.blocked:
        return _dismissedScreen(
          context,
          icon: Icons.block_rounded,
          iconColor: Colors.orange.shade700,
          title: 'Account Blocked',
          message: context.watch<AuthProvider>().dismissReason ??
              'Your account has been blocked by the administrator.',
        );

      case AuthStatus.deleted:
        return _dismissedScreen(
          context,
          icon: Icons.delete_forever_rounded,
          iconColor: Colors.red.shade700,
          title: 'Profile Deleted',
          message: context.watch<AuthProvider>().dismissReason ??
              'Your profile has been deleted by the administrator.',
        );
    }
  }

  Widget _dismissedScreen(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String message,
  }) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: iconColor.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(icon, color: iconColor, size: 52),
              ),
              const SizedBox(height: 20),
              Text(title,
                  style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87),
                  textAlign: TextAlign.center),
              const SizedBox(height: 10),
              Text(message,
                  style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600, height: 1.5),
                  textAlign: TextAlign.center),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: () => context.read<AuthProvider>().logout(),
                icon: const Icon(Icons.logout_rounded, color: Colors.white, size: 18),
                label: Text('Log Out', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: iconColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}

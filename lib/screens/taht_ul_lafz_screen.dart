import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconly/iconly.dart';

class TahtUlLafzScreen extends StatelessWidget {
  const TahtUlLafzScreen({super.key});

  static const Color accentTeal = Color(0xFF008F41);
  static const Color backgroundColor = Color(0xFFF2F7F7);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: backgroundColor,
        title: Text(
          'تحت اللفظ - Taht ul Lafz',
          style: GoogleFonts.nunitoSans(
            color: accentTeal,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        leading: IconButton(
          icon: const Icon(IconlyLight.arrow_left, color: accentTeal, size: 26),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                IconlyLight.time_circle,
                size: 60,
                color: accentTeal.withOpacity(0.5),
              ),
              const SizedBox(height: 16),
              Text(
                'Coming Soon',
                style: GoogleFonts.nunitoSans(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: accentTeal,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'We are working on this feature.',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

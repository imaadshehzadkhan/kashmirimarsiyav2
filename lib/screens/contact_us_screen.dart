import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:iconly/iconly.dart';

class ContactUsScreen extends StatefulWidget {
  const ContactUsScreen({super.key});

  @override
  State<ContactUsScreen> createState() => _ContactUsScreenState();
}

class _ContactUsScreenState extends State<ContactUsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  // Colors — dark green theme
  static const Color primaryColor = Color(0xFF0B3D2E);
  static const Color accentColor = Color(0xFF0A5C3C);
  static const Color backgroundColor = Color(0xFFF5F5F7);
  static const Color textDark = Color(0xFF212121);
  static const Color textMedium = Color(0xFF757575);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Back button row
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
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
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: IconButton(
                        icon: const Icon(
                          IconlyLight.arrow_left_2,
                          color: primaryColor,
                          size: 18,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          Navigator.of(context).pop();
                        },
                      ),
                    ),
                    const Spacer(),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Header icon
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  IconlyBold.chat,
                  color: primaryColor,
                  size: 24,
                ),
              )
                  .animate(controller: _controller)
                  .fadeIn(duration: 600.ms)
                  .scale(
                    begin: const Offset(0.8, 0.8),
                    end: const Offset(1, 1),
                    duration: 600.ms,
                  ),

              const SizedBox(height: 12),

              // Title
              Text(
                "Get In Touch",
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: primaryColor,
                  letterSpacing: 0.3,
                ),
              )
                  .animate(controller: _controller)
                  .fadeIn(delay: 200.ms, duration: 600.ms),

              const SizedBox(height: 2),

              Text(
                "We'd love to hear from you",
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: textMedium,
                ),
              )
                  .animate(controller: _controller)
                  .fadeIn(delay: 300.ms, duration: 600.ms),

              const SizedBox(height: 4),

              // Green divider
              Container(
                width: 40,
                height: 3,
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              )
                  .animate(controller: _controller)
                  .fadeIn(delay: 400.ms, duration: 400.ms)
                  .scaleX(delay: 400.ms, begin: 0, end: 1, duration: 400.ms),

              const SizedBox(height: 32),

              // — CONTACT OPTIONS —
              _buildSectionHeading("CONTACT OPTIONS", IconlyBold.calling, 500),

              const SizedBox(height: 16),

              // Email
              _buildContactRow(
                IconlyBold.message,
                "Email Us",
                "info@adtstechnologies.com",
                () => _launchEmail('info@adtstechnologies.com'),
                600,
                color: const Color(0xFF4285F4),
              ),

              const SizedBox(height: 10),

              // Phone
              _buildContactRow(
                IconlyBold.call,
                "Call Us",
                "+91 9103521261 / +91 7889704442",
                () => _makePhoneCall('+919103521261'),
                700,
              ),

              const SizedBox(height: 10),

              // WhatsApp
              _buildContactRow(
                IconlyBold.chat,
                "Message on WhatsApp",
                "+1 (940) 629-6878",
                () => _launchWhatsApp('+19406296878'),
                800,
                color: const Color(0xFF25D366),
              ),

              const SizedBox(height: 10),

              // Website
              _buildContactRow(
                IconlyBold.discovery,
                "Website",
                "adtstechnologies.com",
                () => _launchUrl('https://adtstechnologies.com'),
                900,
                color: accentColor,
              ),

              const SizedBox(height: 32),

              // — SEND FEEDBACK —
              _buildSectionHeading("SEND FEEDBACK", IconlyBold.edit, 1000),

              const SizedBox(height: 12),

              _buildParagraph(
                "Your feedback helps us improve. Share your thoughts, suggestions, or report any issues you encounter.",
                1100,
              ),

              const SizedBox(height: 16),

              // Send Feedback button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _launchEmail(
                      'info@adtstechnologies.com?subject=App Feedback',
                    ),
                    icon: const Icon(IconlyBold.edit, size: 16),
                    label: Text(
                      "Send Feedback",
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              )
                  .animate(controller: _controller)
                  .fadeIn(delay: 1200.ms, duration: 600.ms),

              const SizedBox(height: 36),

              // Footer
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    Container(
                      width: 30,
                      height: 2,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '© ADTS Technologies All Rights Reserved',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: textMedium,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Version 1.0.0',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: Colors.grey.shade500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
                  .animate(controller: _controller)
                  .fadeIn(delay: 1300.ms, duration: 600.ms),

              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeading(String title, IconData icon, int delay) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: primaryColor, size: 16),
          const SizedBox(width: 8),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: primaryColor,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    )
        .animate(controller: _controller)
        .fadeIn(delay: delay.ms, duration: 600.ms);
  }

  Widget _buildParagraph(String text, int delay) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontSize: 12,
          height: 1.7,
          color: textMedium,
        ),
        textAlign: TextAlign.center,
      ),
    )
        .animate(controller: _controller)
        .fadeIn(delay: delay.ms, duration: 600.ms);
  }

  Widget _buildContactRow(
    IconData icon,
    String title,
    String value,
    VoidCallback onTap,
    int delay, {
    Color? color,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 6),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (color ?? primaryColor).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color ?? primaryColor, size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: textDark,
                    ),
                  ),
                  Text(
                    value,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: textMedium,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              IconlyLight.arrow_right_2,
              size: 14,
              color: (color ?? primaryColor).withOpacity(0.5),
            ),
          ],
        ),
      ),
    )
        .animate(controller: _controller)
        .fadeIn(delay: delay.ms, duration: 600.ms)
        .slideX(delay: delay.ms, begin: 20, end: 0, duration: 600.ms);
  }

  // URL launcher methods
  Future<void> _launchUrl(String url) async {
    if (!await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    )) {
      debugPrint('Could not launch $url');
    }
  }

  Future<void> _launchEmail(String email) async {
    final Uri emailLaunchUri = Uri(scheme: 'mailto', path: email);
    launchUrl(emailLaunchUri);
  }

  Future<void> _launchWhatsApp(String phone) async {
    String url = "https://wa.me/$phone";
    if (!await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    )) {
      debugPrint('Could not launch WhatsApp');
    }
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);
    if (!await launchUrl(phoneUri)) {
      debugPrint('Could not launch $phoneUri');
    }
  }
}

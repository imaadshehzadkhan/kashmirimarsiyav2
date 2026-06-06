import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconly/iconly.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_animate/flutter_animate.dart';

class AboutUsScreen extends StatefulWidget {
  const AboutUsScreen({super.key});

  @override
  State<AboutUsScreen> createState() => _AboutUsScreenState();
}

class _AboutUsScreenState extends State<AboutUsScreen>
    with SingleTickerProviderStateMixin {
  // Colors — dark green theme
  static const Color primaryColor = Color(0xFF0B3D2E);
  static const Color accentColor = Color(0xFF0A5C3C);
  static const Color backgroundColor = Color(0xFFF5F5F7);
  static const Color textDark = Color(0xFF212121);
  static const Color textMedium = Color(0xFF757575);

  late AnimationController _controller;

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

              const SizedBox(height: 20),

              // Logo
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withOpacity(0.1),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: CircleAvatar(
                  radius: 36,
                  backgroundColor: Colors.white,
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        IconlyBold.document,
                        color: primaryColor,
                        size: 28,
                      ),
                    ),
                  ),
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

              // Kashmiri Marsiya Team
              Text(
                "Kashmiri Marsiya",
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: primaryColor,
                  letterSpacing: 0.5,
                ),
              )
                  .animate(controller: _controller)
                  .fadeIn(delay: 200.ms, duration: 600.ms),

              const SizedBox(height: 2),

              Text(
                "Team",
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: textMedium,
                  letterSpacing: 0.5,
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

              const SizedBox(height: 28),

              // — ABOUT US —
              _buildSectionHeading("ABOUT US", IconlyBold.info_circle, 500),

              const SizedBox(height: 10),

              _buildParagraph(
                "Kashmiri Marsiya App is a community initiative dedicated to preserving and promoting great works of Kashmiri Marsiya and Nohas. Our mission is to digitalize these significant religious and cultural works, making them easily accessible to everyone.",
                600,
              ),

              const SizedBox(height: 8),

              _buildParagraph(
                "Our team at ADTS Technologies is committed to the success of this project. We are continuously working to enhance the app and ensure these important cultural traditions endure for future generations.",
                700,
              ),

              const SizedBox(height: 28),

              // — OUR MISSION —
              _buildSectionHeading("OUR MISSION", IconlyBold.paper, 800),

              const SizedBox(height: 10),

              _buildParagraph(
                "We welcome any support you can provide. If you have Marsiya or Nohas in PDF format, ideas for improvement, or wish to support us financially, please get in touch with us.",
                900,
              ),

              const SizedBox(height: 20),

              // Join Our Mission button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _launchWhatsApp('+19406296878'),
                    icon: const Icon(IconlyBold.message, size: 16),
                    label: Text(
                      "Join Our Mission",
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
                  .fadeIn(delay: 1000.ms, duration: 600.ms),

              const SizedBox(height: 32),

              // — CONNECT WITH US —
              _buildSectionHeading("CONNECT WITH US", IconlyBold.call, 1100),

              const SizedBox(height: 16),

              // Email
              _buildContactRow(
                IconlyBold.message,
                "Email Us",
                "info@adtstechnologies.com",
                () => _launchEmail('info@adtstechnologies.com'),
                1200,
              ),

              const SizedBox(height: 12),

              // Phone
              _buildContactRow(
                IconlyBold.call,
                "Call Us",
                "+91 9103521261 / +91 7889704442",
                () => _makePhoneCall('+919103521261'),
                1300,
              ),

              const SizedBox(height: 12),

              // WhatsApp
              _buildContactRow(
                IconlyBold.chat,
                "Message on WhatsApp",
                "+1 (940) 629-6878",
                () => _launchWhatsApp('+19406296878'),
                1400,
                color: const Color(0xFF25D366),
              ),

              const SizedBox(height: 12),

              // Website
              _buildContactRow(
                IconlyBold.discovery,
                "Visit Our Website",
                "adtstechnologies.com",
                () => _launchUrl('https://adtstechnologies.com'),
                1500,
                color: accentColor,
              ),

              const SizedBox(height: 32),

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
                  .fadeIn(delay: 1500.ms, duration: 600.ms),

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

  Future<void> _launchUrl(String url) async {
    if (!await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    )) {
      debugPrint('Could not launch $url');
    }
  }

  // URL launcher methods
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

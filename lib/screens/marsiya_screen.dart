import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconly/iconly.dart';
import 'full_marsiya_screen.dart';
import 'marsiya_audio_screen.dart';
import 'without_wazan_screen.dart';
import 'taht_ul_lafz_screen.dart';
import 'main_navigation_screen.dart';
import 'marsiya_podcasts_screen.dart';

class MarsiyaScreen extends StatefulWidget {
  const MarsiyaScreen({super.key});

  @override
  State<MarsiyaScreen> createState() => _MarsiyaScreenState();
}

class _MarsiyaScreenState extends State<MarsiyaScreen>
    with SingleTickerProviderStateMixin {
  // Updated color palette with dark green theme
  static const Color primaryColor = Color(0xFF0B3D2E); // Dark green
  static const Color backgroundColor = Color(
    0xFFF5F5F7,
  ); // Light gray background
  static const Color cardBackground = Color(0xFFF5F5F5);
  static const Color textDark = Color(0xFF212121);
  static const Color textMedium = Color(0xFF757575);

  // Icons — more descriptive for each category
  static const IconData audioIcon = IconlyBold.voice_2;
  static const IconData bookIcon = Icons.menu_book_rounded;
  static const IconData bookmarkIcon = IconlyBold.star;
  static const IconData wordIcon = IconlyBold.edit;

  late AnimationController _animationController;
  final List<Animation<double>> _animations = [];

  // Sections with refined titles
  final List<Map<String, dynamic>> sections = [
    {
      'titleEn': 'Audio Recitations',
      'titleUr': 'مع وزن',
      'icon': audioIcon,
      'screen': const MarsiyaAudioScreen(),
      'color': const Color(0xFF0B3D2E), // Dark green
    },
    {
      'titleEn': 'Complete Marsiya',
      'titleUr': 'مکمل مضمون',
      'icon': bookIcon,
      'screen': const FullMarsiyaScreen(),
      'color': const Color(0xFF0A5C3C), // Medium green
    },
    {
      'titleEn': 'Without Wazan',
      'titleUr': 'رَوانی',
      'icon': audioIcon,
      'screen': const WithoutWazanScreen(),
      'color': const Color(0xFF1A7A4A), // Light green
    },
    {
      'titleEn': 'Word Meanings',
      'titleUr': 'تحت اللفظ',
      'icon': bookIcon,
      'screen': const TahtUlLafzScreen(),
      'color': const Color(0xFF0D4F36), // Forest green
    },
    {
      'titleEn': 'Marsiya Podcasts',
      'titleUr': 'ویڈیو پوڈکاسٹ',
      'icon': Icons.podcasts_rounded,
      'screen': const MarsiyaPodcastsScreen(),
      'color': const Color(0xFF1B3A5C), // Deep navy
    },
  ];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    // Create staggered animations for each grid item
    for (int i = 0; i < sections.length; i++) {
      final start = i * 0.15;
      final end = (start + 0.4) > 1.0 ? 1.0 : (start + 0.4);
      _animations.add(
        Tween<double>(begin: 0.0, end: 1.0).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: Interval(start, end, curve: Curves.easeOut),
          ),
        ),
      );
    }
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isPortrait = size.height > size.width;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(0), // Hide default AppBar
        child: AppBar(backgroundColor: backgroundColor, elevation: 0),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Custom app bar with back button
              Padding(
                padding: const EdgeInsets.only(top: 10, left: 16, right: 16),
                child: Row(
                  children: [
                    // Back button
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: primaryColor.withOpacity(0.1),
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
                          final bool canPop = Navigator.of(context).canPop();
                          if (canPop) {
                            Navigator.of(context).pop();
                          } else {
                            final MainNavigationScreenState? parentState =
                                context.findAncestorStateOfType<MainNavigationScreenState>();
                            if (parentState != null) {
                              parentState.changeTab(0);
                            } else {
                              Navigator.of(context, rootNavigator: true).pop();
                            }
                          }
                        },
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          'Marsiya Collection',
                          style: GoogleFonts.poppins(
                            color: textDark,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 36),
                  ],
                ),
              ),

              // Simple heading section (no card)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.menu_book_rounded,
                        color: primaryColor,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'کشمیری مرثیہ',
                            style: GoogleFonts.poppins(
                              color: primaryColor,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Explore the rich Kashmiri tradition of Marsiya',
                            style: GoogleFonts.poppins(
                              color: textMedium,
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Categories heading
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: Row(
                  children: [
                    Container(
                      width: 3,
                      height: 16,
                      decoration: BoxDecoration(
                        color: primaryColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Browse Categories',
                      style: GoogleFonts.nunitoSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textDark,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: GridView.builder(
                    physics: const BouncingScrollPhysics(),
                    itemCount: sections.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.45,
                    ),
                    itemBuilder: (context, index) {
                      final section = sections[index];
                      return _buildCategoryCard(
                        context,
                        section['titleEn'] as String,
                        section['titleUr'] as String,
                        section['icon'] as IconData,
                        section['screen'] as Widget,
                        _animations[index],
                        section['color'] as Color,
                      );
                    },
                  ),
                ),
              ),
              // Bottom padding to ensure content is visible above tab bar if needed
              const SizedBox(height: 10),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCard(
    BuildContext context,
    String titleEn,
    String titleUr,
    IconData icon,
    Widget screen,
    Animation<double> animation,
    Color cardColor,
  ) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, 16 * (1 - animation.value)),
          child: Opacity(
            opacity: animation.value.clamp(0.0, 1.0),
            child: GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => screen,
                    maintainState: true,
                  ),
                );
              },
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      cardColor,
                      cardColor.withOpacity(0.75),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: cardColor.withOpacity(0.25),
                      blurRadius: 8,
                      spreadRadius: 0,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      // Decorative circle — bottom right
                      Positioned(
                        right: -18,
                        bottom: -18,
                        child: Container(
                          width: 70,
                          height: 70,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.08),
                          ),
                        ),
                      ),
                      // Decorative circle — top left
                      Positioned(
                        left: -10,
                        top: -10,
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.08),
                          ),
                        ),
                      ),
                      // Content
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Icon badge
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(icon, size: 18, color: Colors.white),
                            ),
                            const Spacer(),
                            // English title
                            Text(
                              titleEn,
                              style: GoogleFonts.nunitoSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.1,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            // Urdu title
                            Text(
                              titleUr,
                              style: GoogleFonts.notoNastaliqUrdu(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withOpacity(0.8),
                              ),
                              textAlign: TextAlign.left,
                              textDirection: TextDirection.rtl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            // Arrow row
                            Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.22),
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: Icon(
                                    IconlyLight.arrow_right,
                                    color: Colors.white,
                                    size: 11,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

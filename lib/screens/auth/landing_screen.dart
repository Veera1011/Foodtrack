import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'login_screen.dart';

class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  Future<void> _launchURL() async {
    final Uri url = Uri.parse('https://www.sanmarkkam.org');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {}
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final width = size.width;

    // Define breakpoints
    final isMobile = width < 600;
    final isTablet = width >= 600 && width < 1024;
    final isDesktop = width >= 1024;

    // Responsive padding
    double horizontalPadding() {
      if (isMobile) return 20;
      if (isTablet) return 40;
      return 80;
    }

    double sectionPadding() {
      if (isMobile) return 24;
      if (isTablet) return 60;
      return 120;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFFFDF6),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // ✅ Header
            Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding(),
                vertical: isMobile ? 12 : 18,
              ),
              child: SafeArea(
                bottom: false,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            'assets/images/sanmarkkam-logo1.png',
                            height: isMobile ? 36 : (isTablet ? 42 : 48),
                          ),
                          const SizedBox(width: 10),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const LoginScreen()));
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFFD84E),
                        foregroundColor: Colors.black87,
                        elevation: 3,
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 16 : (isTablet ? 24 : 30),
                          vertical: isMobile ? 8 : (isTablet ? 12 : 14),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(Icons.login_rounded, size: isMobile ? 18 : 20),
                      label: Text(
                        'STAFF LOGIN',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          fontSize: isMobile ? 12 : 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ✅ Hero Section
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFFFFBE3), Color(0xFFFFF7C0)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: sectionPadding(),
                vertical: isMobile ? 50 : (isTablet ? 70 : 100),
              ),
              child: Column(
                children: [
                  Text(
                    'Empowering Lives Through\nEducation & Service',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: isMobile ? 26 : (isTablet ? 36 : 46),
                      fontWeight: FontWeight.w900,
                      color: Colors.black87,
                      height: 1.3,
                    ),
                  ),
                  SizedBox(height: isMobile ? 16 : 20),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 0 : (isTablet ? 20 : 40),
                    ),
                    child: Text(
                      'A non-profit organization dedicated to empowering students and graduates through free training, job placement, counseling, career guidance, and essential support.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.nunito(
                        fontSize: isMobile ? 14 : (isTablet ? 16 : 18),
                        color: Colors.grey.shade700,
                        height: 1.7,
                      ),
                    ),
                  ),
                  SizedBox(height: isMobile ? 30 : 40),
                  ElevatedButton(
                    onPressed: _launchURL,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFD84E),
                      foregroundColor: Colors.black87,
                      elevation: 2,
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 28 : (isTablet ? 40 : 50),
                        vertical: isMobile ? 14 : (isTablet ? 18 : 20),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      'LEARN MORE',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: isMobile ? 13 : 15,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ✅ Stats Section
            Container(
              color: Colors.white,
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding(),
                vertical: isMobile ? 50 : (isTablet ? 60 : 80),
              ),
              child: Column(
                children: [
                  Text(
                    'OUR IMPACT',
                    style: GoogleFonts.poppins(
                      fontSize: isMobile ? 11 : 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFFFC400),
                      letterSpacing: 2,
                    ),
                  ),
                  SizedBox(height: isMobile ? 30 : 40),
                  Wrap(
                    spacing: isMobile ? 30 : (isTablet ? 60 : 100),
                    runSpacing: isMobile ? 30 : 40,
                    alignment: WrapAlignment.center,
                    children: [
                      _StatBox(
                        number: '2,368',
                        label: 'Counselling\nSessions',
                        isMobile: isMobile,
                        isTablet: isTablet,
                      ),
                      _StatBox(
                        number: '410',
                        label: 'Training\nPrograms',
                        isMobile: isMobile,
                        isTablet: isTablet,
                      ),
                      _StatBox(
                        number: '134',
                        label: 'Job\nPlacements',
                        isMobile: isMobile,
                        isTablet: isTablet,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ✅ Services Section
            Container(
              color: const Color(0xFFFFFBE8),
              padding: EdgeInsets.symmetric(
                horizontal: sectionPadding(),
                vertical: isMobile ? 50 : (isTablet ? 60 : 80),
              ),
              child: Column(
                children: [
                  Text(
                    'WHAT WE DO',
                    style: GoogleFonts.poppins(
                      fontSize: isMobile ? 11 : 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFFFC400),
                      letterSpacing: 2,
                    ),
                  ),
                  SizedBox(height: isMobile ? 12 : 16),
                  Text(
                    'Our Core Services',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: isMobile ? 24 : (isTablet ? 32 : 36),
                      fontWeight: FontWeight.w900,
                      color: Colors.black87,
                    ),
                  ),
                  SizedBox(height: isMobile ? 35 : 50),
                  _buildServicesGrid(isMobile, isTablet),
                ],
              ),
            ),

            // ✅ Mission Section
            Container(
              color: Colors.white,
              padding: EdgeInsets.symmetric(
                horizontal: sectionPadding(),
                vertical: isMobile ? 50 : (isTablet ? 60 : 80),
              ),
              child: Column(
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 20 : 24,
                      vertical: isMobile ? 6 : 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF9E2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'OUR MISSION',
                      style: GoogleFonts.poppins(
                        fontSize: isMobile ? 11 : 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFFFC400),
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  SizedBox(height: isMobile ? 20 : 24),
                  Text(
                    'Building a Better Future',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: isMobile ? 24 : (isTablet ? 32 : 36),
                      fontWeight: FontWeight.w900,
                      color: Colors.black87,
                    ),
                  ),
                  SizedBox(height: isMobile ? 16 : 20),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 0 : (isTablet ? 20 : 40),
                    ),
                    child: Text(
                      'We are committed to creating opportunities for students and graduates through scholarships, guidance, and essential resources to empower every individual.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.nunito(
                        fontSize: isMobile ? 15 : (isTablet ? 17 : 18),
                        color: Colors.grey.shade700,
                        height: 1.8,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ✅ Footer
            Container(
              color: const Color(0xFFFFFBE3),
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding(),
                vertical: isMobile ? 30 : 40,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        'assets/images/sanmarkkam-logo1.png',
                        height: isMobile ? 32 : 40,
                      ),
                      SizedBox(width: isMobile ? 8 : 12),
                      Flexible(
                        child: Text(
                          'SANMARKKAM',
                          style: GoogleFonts.poppins(
                            fontSize: isMobile ? 16 : 20,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFFFFC400),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: isMobile ? 12 : 16),
                  GestureDetector(
                    onTap: _launchURL,
                    child: Text(
                      'www.sanmarkkam.org',
                      style: GoogleFonts.nunito(
                        fontSize: isMobile ? 14 : 16,
                        color: const Color(0xFFFFB700),
                        decoration: TextDecoration.underline,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SizedBox(height: isMobile ? 10 : 12),
                  Text(
                    '© 2025 Sanmarkkam.org • All rights reserved',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.nunito(
                      fontSize: isMobile ? 12 : 13,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServicesGrid(bool isMobile, bool isTablet) {
    return Wrap(
      spacing: isMobile ? 0 : (isTablet ? 20 : 32),
      runSpacing: isMobile ? 20 : 24,
      alignment: WrapAlignment.center,
      children: [
        _ServiceCard(
          icon: Icons.school_rounded,
          title: 'Student Counselling',
          description:
              'Scholarships, counselling, and admission guidance — all free of cost.',
          isMobile: isMobile,
          isTablet: isTablet,
        ),
        _ServiceCard(
          icon: Icons.work_rounded,
          title: 'Career Guidance',
          description:
              'Comprehensive grooming and professional development programs.',
          isMobile: isMobile,
          isTablet: isTablet,
        ),
        _ServiceCard(
          icon: Icons.spa_rounded,
          title: 'Healthy Living',
          description:
              'Lifestyle and wellness programs including yoga and meditation.',
          isMobile: isMobile,
          isTablet: isTablet,
        ),
        _ServiceCard(
          icon: Icons.volunteer_activism_rounded,
          title: 'Support Services',
          description: 'Essential resources for those in need of assistance.',
          isMobile: isMobile,
          isTablet: isTablet,
        ),
      ],
    );
  }
}

class _ServiceCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final bool isMobile;
  final bool isTablet;

  const _ServiceCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.isMobile,
    required this.isTablet,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    double cardWidth;

    if (isMobile) {
      cardWidth = width - 40; // Full width with margin
    } else if (isTablet) {
      cardWidth = (width - 100) / 2; // 2 columns on tablet
    } else {
      cardWidth = 260; // Fixed width on desktop
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: cardWidth,
      constraints: BoxConstraints(
        maxWidth: isMobile ? double.infinity : 320,
        minWidth: isMobile ? 280 : 240,
      ),
      padding: EdgeInsets.all(isMobile ? 20 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: const Color(0xFFFFC400),
            size: isMobile ? 32 : 36,
          ),
          SizedBox(height: isMobile ? 14 : 16),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: isMobile ? 16 : 18,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: isMobile ? 6 : 8),
          Text(
            description,
            style: GoogleFonts.nunito(
              fontSize: isMobile ? 13 : 14,
              color: Colors.grey.shade700,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String number;
  final String label;
  final bool isMobile;
  final bool isTablet;

  const _StatBox({
    required this.number,
    required this.label,
    required this.isMobile,
    required this.isTablet,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: isMobile ? 100 : (isTablet ? 110 : 120),
      child: Column(
        children: [
          Text(
            number,
            style: GoogleFonts.poppins(
              fontSize: isMobile ? 32 : (isTablet ? 36 : 40),
              fontWeight: FontWeight.w900,
              color: const Color(0xFFFFC400),
            ),
          ),
          SizedBox(height: isMobile ? 6 : 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.nunito(
              fontSize: isMobile ? 12 : 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

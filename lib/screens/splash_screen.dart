import 'dart:async';
import 'package:flutter/material.dart';
import '../services/storage_service.dart';
import '../services/notification_service.dart';
import 'login_screen.dart';
import 'tasks_list_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );

    _scaleAnim = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutBack),
    );

    _animController.forward();
    _initializeApp();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _initializeApp() async {
    final startTime = DateTime.now();

    // Perform background initialization
    bool loggedIn = false;
    try {
      await NotificationService.instance.init();
      loggedIn = await StorageService.isLoggedIn();
    } catch (_) {}

    // Ensure minimum splash duration of 2.5 seconds for a smooth, premium feel
    final elapsed = DateTime.now().difference(startTime);
    const minDuration = Duration(milliseconds: 2400);
    if (elapsed < minDuration) {
      await Future.delayed(minDuration - elapsed);
    }

    if (!mounted) return;

    // Navigate with a smooth fade transition
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 700),
        pageBuilder: (context, animation, secondaryAnimation) =>
            loggedIn ? const TasksListScreen() : const LoginScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // 1. Full Background Image
          Positioned.fill(
            child: Image.asset(
              'assets/images/splash_bg.jpg',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF87CEEB), // Sky blue
                      Color(0xFFE0F2FE),
                      Color(0xFFF8FAFC),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 2. Subtle gradient overlay to ensure text contrast at top
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: size.height * 0.45,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.65),
                    Colors.white.withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // 3. Top Branding & Logo Header
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: ScaleTransition(
                scale: _scaleAnim,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Column(
                    children: [
                      const SizedBox(height: 36),

                      // Logo Icon (Sprout Pin)
                      _buildLogoIcon(),
                      const SizedBox(height: 18),

                      // App Title: "Field Activity"
                      const Text(
                        'Field Activity',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F172A), // Dark navy
                          letterSpacing: -0.5,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Subtitle 1: "Management System"
                      const Text(
                        'Management System',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF334155), // Slate dark
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Subtitle 2: "Track • Execute • Report"
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Track',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.blueGrey.shade700,
                              letterSpacing: 0.3,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8.0),
                            child: Icon(Icons.circle, size: 5, color: Colors.blueGrey.shade600),
                          ),
                          Text(
                            'Execute',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.blueGrey.shade700,
                              letterSpacing: 0.3,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8.0),
                            child: Icon(Icons.circle, size: 5, color: Colors.blueGrey.shade600),
                          ),
                          Text(
                            'Report',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.blueGrey.shade700,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 4. Bottom Curved Wave with Loading Spinner
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipPath(
              clipper: _BottomWaveClipper(),
              child: Container(
                height: 120,
                color: Colors.white,
                padding: const EdgeInsets.only(top: 36, bottom: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Blue circular progress indicator
                    const SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 3.2,
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B82F6)), // Bright blue
                      ),
                    ),
                    const SizedBox(height: 10),

                    // "Loading..." text
                    const Text(
                      'Loading...',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF64748B), // Soft slate
                        letterSpacing: 0.2,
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

  Widget _buildLogoIcon() {
    return Container(
      width: 78,
      height: 78,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.9),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10B981).withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(8),
      child: CustomPaint(
        painter: _SproutPinPainter(),
      ),
    );
  }
}

/// Custom Clipper for smooth upward curved white bottom sheet
class _BottomWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(0, size.height);
    path.lineTo(0, 32);

    // Smooth single upward arc from left to right
    path.quadraticBezierTo(
      size.width * 0.5,
      0, // Peak of curve at top middle
      size.width,
      32,
    );

    path.lineTo(size.width, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

/// Precise vector painter for the Location Pin + Sprout Leaves Logo
class _SproutPinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Pin Gradient: Mint green to Emerald Green
    final pinPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF34D399), // Light mint emerald
          Color(0xFF10B981), // Emerald
          Color(0xFF059669), // Deep green
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

    // Leaf Gradient: slightly lighter & vibrant
    final leafPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF34D399),
          Color(0xFF059669),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

    // Center hole eraser / white paint
    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    // 1. Draw Location Pin Body
    final pinCenter = Offset(w * 0.5, h * 0.36);
    final pinRadius = w * 0.32;

    final pinPath = Path();
    pinPath.addArc(
      Rect.fromCircle(center: pinCenter, radius: pinRadius),
      -0.75 * 3.14159,
      1.5 * 3.14159,
    );
    // Pin tip pointing down
    pinPath.lineTo(w * 0.5, h * 0.72);
    pinPath.close();

    canvas.drawPath(pinPath, pinPaint);

    // 2. Draw Center White Circle inside Pin
    canvas.drawCircle(pinCenter, pinRadius * 0.44, whitePaint);

    // 3. Draw Left Sprout Leaf
    final leftLeaf = Path();
    leftLeaf.moveTo(w * 0.48, h * 0.68);
    leftLeaf.quadraticBezierTo(w * 0.30, h * 0.74, w * 0.12, h * 0.58);
    leftLeaf.quadraticBezierTo(w * 0.22, h * 0.78, w * 0.48, h * 0.78);
    leftLeaf.close();
    canvas.drawPath(leftLeaf, leafPaint);

    // 4. Draw Right Sprout Leaf
    final rightLeaf = Path();
    rightLeaf.moveTo(w * 0.52, h * 0.68);
    rightLeaf.quadraticBezierTo(w * 0.70, h * 0.74, w * 0.88, h * 0.58);
    rightLeaf.quadraticBezierTo(w * 0.78, h * 0.78, w * 0.52, h * 0.78);
    rightLeaf.close();
    canvas.drawPath(rightLeaf, leafPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

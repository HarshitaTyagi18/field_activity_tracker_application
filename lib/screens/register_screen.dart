import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/server_config_dialog.dart';
import 'tasks_list_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _companyCodeController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _agreedToTerms = true;
  bool _loading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _companyCodeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please agree to the Terms & Conditions and Privacy Policy to register.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final compCode = _companyCodeController.text.trim().isNotEmpty
          ? _companyCodeController.text.trim()
          : 'COMP001';

      final response = await ApiService.registerWorker(
        name: _nameController.text.trim(),
        mobile: _mobileController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        passwordConfirmation: _confirmController.text,
        companyCode: compCode,
      );

      // Try auto-login after successful registration
      try {
        await ApiService.login(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Registration & Login successful! Welcome to Field Activity.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const TasksListScreen()),
          (route) => false,
        );
        return;
      } catch (_) {
        // Fallback to success dialog if auto-login fails
      }

      if (!mounted) return;

      final message = response['message'] ?? 'Account registered successfully.';

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Color(0xFF10B981), size: 28),
              SizedBox(width: 8),
              Text('Registration Success', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ],
          ),
          content: Text(
            '$message\n\nYou can now log in using your registered email and password.',
            style: const TextStyle(fontSize: 14, color: Color(0xFF334155)),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pop(); // Back to login screen
              },
              child: const Text('Proceed to Login'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.error_outline, color: Colors.red, size: 28),
              SizedBox(width: 8),
              Text('Registration Failed', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ],
          ),
          content: Text(
            e.toString(),
            style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                ServerConfigDialog.show(context);
              },
              child: const Text('Check Server URL'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showCompanyCodeInfo() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.info_outline, color: Color(0xFF2563EB), size: 24),
            SizedBox(width: 8),
            Text('Company Code', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: const Text(
          'Enter the Company Code provided by your employer (e.g. COMP001) to automatically link your worker profile with assigned projects and activities.\n\nIf left empty, you will be assigned to the default company.',
          style: TextStyle(fontSize: 13, color: Color(0xFF334155), height: 1.4),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _showTermsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Terms & Privacy Policy', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        content: const SingleChildScrollView(
          child: Text(
            'By creating a worker account on Field Activity Management System, you agree that your GPS locations and field activity photo proofs will be logged and reviewed by company administrators for verification and work order tracking.\n\nAll data is encrypted and handled in accordance with privacy and enterprise security protocols.',
            style: TextStyle(fontSize: 13, color: Color(0xFF334155), height: 1.4),
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Accept & Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 1. Top Graphic Header with Curved Wave, Engineer Photo & Vector Logo
            _buildTopHeader(size),

            // 2. Main Form Card
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 8.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Heading: "Create Account"
                    RichText(
                      text: const TextSpan(
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                        children: [
                          TextSpan(
                            text: 'Create ',
                            style: TextStyle(color: Color(0xFF0F172A)), // Dark navy
                          ),
                          TextSpan(
                            text: 'Account',
                            style: TextStyle(color: Color(0xFF2563EB)), // Vibrant blue
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Join the Field Activity Management System and start managing your field activities.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // 1. Full Name Field
                    _buildInputField(
                      controller: _nameController,
                      hintText: 'Full Name',
                      prefixIcon: Icons.person_outline,
                      textCapitalization: TextCapitalization.words,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Please enter your full name' : null,
                    ),
                    const SizedBox(height: 12),

                    // 2. Mobile Number Field
                    _buildInputField(
                      controller: _mobileController,
                      hintText: 'Mobile Number',
                      prefixIcon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Please enter your mobile number';
                        if (v.trim().length < 8) return 'Please enter a valid mobile number';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // 3. Email Address Field
                    _buildInputField(
                      controller: _emailController,
                      hintText: 'Email Address',
                      prefixIcon: Icons.mail_outline,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Please enter your email';
                        if (!v.contains('@') || !v.contains('.')) return 'Enter a valid email address';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // 4. Password Field
                    _buildInputField(
                      controller: _passwordController,
                      hintText: 'Password',
                      prefixIcon: Icons.lock_outline,
                      obscureText: _obscurePassword,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          size: 20,
                          color: const Color(0xFF64748B),
                        ),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                      validator: (v) =>
                          (v == null || v.length < 6) ? 'Password must be at least 6 characters' : null,
                    ),
                    const SizedBox(height: 12),

                    // 5. Confirm Password Field
                    _buildInputField(
                      controller: _confirmController,
                      hintText: 'Confirm Password',
                      prefixIcon: Icons.lock_outline,
                      obscureText: _obscureConfirm,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          size: 20,
                          color: const Color(0xFF64748B),
                        ),
                        onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Please confirm your password';
                        if (v != _passwordController.text) return 'Passwords do not match';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // 6. Company Code Field (Optional)
                    _buildInputField(
                      controller: _companyCodeController,
                      hintText: 'Company Code (Optional)',
                      prefixIcon: Icons.apartment_outlined,
                      textCapitalization: TextCapitalization.characters,
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.info_outline, size: 20, color: Color(0xFF64748B)),
                        onPressed: _showCompanyCodeInfo,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Terms & Conditions Checkbox
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: Checkbox(
                            value: _agreedToTerms,
                            activeColor: const Color(0xFF2563EB),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                            side: const BorderSide(color: Color(0xFF94A3B8)),
                            onChanged: (val) => setState(() => _agreedToTerms = val ?? false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF334155),
                                height: 1.35,
                              ),
                              children: [
                                const TextSpan(text: 'I agree to the '),
                                TextSpan(
                                  text: 'Terms & Conditions',
                                  style: const TextStyle(
                                    color: Color(0xFF2563EB),
                                    fontWeight: FontWeight.bold,
                                    decoration: TextDecoration.underline,
                                  ),
                                  recognizer: TapGestureRecognizer()..onTap = _showTermsDialog,
                                ),
                                const TextSpan(text: ' and '),
                                TextSpan(
                                  text: 'Privacy Policy',
                                  style: const TextStyle(
                                    color: Color(0xFF2563EB),
                                    fontWeight: FontWeight.bold,
                                    decoration: TextDecoration.underline,
                                  ),
                                  recognizer: TapGestureRecognizer()..onTap = _showTermsDialog,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Register Button
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _loading ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB), // Vibrant blue
                          foregroundColor: Colors.white,
                          elevation: 1.5,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: _loading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Register',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  SizedBox(width: 8),
                                  Icon(Icons.arrow_forward, size: 18),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Footer: "Already have an account? Login Now"
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Already have an account? ',
                          style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                        ),
                        GestureDetector(
                          onTap: _loading ? null : () => Navigator.of(context).pop(),
                          child: const Text(
                            'Login Now',
                            style: TextStyle(
                              color: Color(0xFF2563EB),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Top Graphic Header with Wave, Logo, and Back Button
  Widget _buildTopHeader(Size size) {
    return Stack(
      children: [
        // 1. Background Image with Bottom Wave Curve
        ClipPath(
          clipper: _RegisterHeaderWaveClipper(),
          child: SizedBox(
            height: 275,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Engineer & City photo on right
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/splash_bg.jpg',
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    errorBuilder: (context, error, stackTrace) => Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
                        ),
                      ),
                    ),
                  ),
                ),

                // White / Light cyan soft gradient mask blending left to right
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: const [0.0, 0.42, 0.68, 1.0],
                        colors: [
                          const Color(0xFFEBF6FF).withValues(alpha: 0.98),
                          const Color(0xFFEBF6FF).withValues(alpha: 0.88),
                          const Color(0xFFEBF6FF).withValues(alpha: 0.20),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),

                // Subtle Network location pins overlay on right side
                Positioned(
                  top: 40,
                  right: 15,
                  width: 140,
                  height: 180,
                  child: CustomPaint(
                    painter: _NetworkPinsPainter(),
                  ),
                ),
              ],
            ),
          ),
        ),

        // 2. Top Action Buttons (Back arrow on Left & Server Settings on Right)
        Positioned(
          top: 40,
          left: 14,
          child: IconButton(
            tooltip: 'Back to Login',
            icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A), size: 24),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        Positioned(
          top: 40,
          right: 14,
          child: IconButton(
            tooltip: 'Server Settings',
            icon: const Icon(Icons.settings_ethernet, color: Color(0xFF0F172A), size: 20),
            onPressed: () => ServerConfigDialog.show(context),
          ),
        ),

        // 3. Logo and Title (Left aligned on header)
        Positioned(
          top: 54,
          left: 60,
          right: 130,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sprout Pin Logo
              SizedBox(
                width: 48,
                height: 48,
                child: CustomPaint(
                  painter: _SproutPinPainterSmall(),
                ),
              ),
              const SizedBox(height: 8),

              // Title: Field Activity
              const Text(
                'Field Activity',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.5,
                ),
              ),
              const Text(
                'Management System',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Track. Execute. Report.\nField Activities Efficiently.',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF64748B),
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Reusable Form Input Field
  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
    bool obscureText = false,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        prefixIcon: Icon(prefixIcon, size: 20, color: const Color(0xFF64748B)),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.8),
        ),
      ),
      validator: validator,
    );
  }
}

/// Custom wave clipper for smooth arched diagonal wave on register header
class _RegisterHeaderWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height - 35);

    // Smooth wave flowing upward from left to right
    path.quadraticBezierTo(
      size.width * 0.40,
      size.height,
      size.width,
      size.height - 25,
    );

    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

/// Precise painter for the small emerald pin sprout logo on the register header
class _SproutPinPainterSmall extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Pin Gradient: Mint green to deep emerald
    final pinPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF34D399),
          Color(0xFF10B981),
          Color(0xFF059669),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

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
    pinPath.lineTo(w * 0.5, h * 0.72);
    pinPath.close();

    canvas.drawPath(pinPath, pinPaint);

    // 2. Center White Hole
    canvas.drawCircle(pinCenter, pinRadius * 0.44, whitePaint);

    // 3. Left Sprout Leaf
    final leftLeaf = Path();
    leftLeaf.moveTo(w * 0.48, h * 0.68);
    leftLeaf.quadraticBezierTo(w * 0.30, h * 0.74, w * 0.12, h * 0.58);
    leftLeaf.quadraticBezierTo(w * 0.22, h * 0.78, w * 0.48, h * 0.78);
    leftLeaf.close();
    canvas.drawPath(leftLeaf, leafPaint);

    // 4. Right Sprout Leaf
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

/// Subtle decorative painter for connected map location nodes
class _NetworkPinsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.6)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final pinFillPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.fill;

    // Node locations
    const p1 = Offset(90, 20);
    const p2 = Offset(45, 60);
    const p3 = Offset(110, 80);
    const p4 = Offset(20, 120);

    // Connecting dashed lines
    canvas.drawLine(p1, p2, linePaint);
    canvas.drawLine(p2, p3, linePaint);
    canvas.drawLine(p2, p4, linePaint);

    // Draw small pin dots/icons
    void drawPin(Offset pos, double r) {
      canvas.drawCircle(pos, r, pinFillPaint);
      canvas.drawCircle(
        pos,
        r * 0.4,
        Paint()..color = const Color(0xFF0284C7),
      );
    }

    drawPin(p1, 7);
    drawPin(p2, 8);
    drawPin(p3, 7);
    drawPin(p4, 8);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
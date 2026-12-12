import 'package:flutter/material.dart';

import '../../core/api/gym_api.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({
    super.key,
    required this.api,
    required this.onBackToLogin,
  });

  final GymApi api;
  final VoidCallback onBackToLogin;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  bool _saving = false;
  bool _registered = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _error;

  // Colors matching the PeakFit Gym mockup
  static const Color _bgDark = Color(0xFF141619);
  static const Color _inputFill = Color(0xFF212429);
  static const Color _inputBorder = Color(0xFF4B4F56);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFD0D3D9);

  Future<void> _register() async {
    if (_saving || _registered || !_form.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await widget.api.registerMember(
        fullName: _name.text.trim(),
        phone: _phone.text.trim(),
        password: _password.text,
      );

      if (!mounted) return;
      _password.clear();
      _confirmPassword.clear();
      setState(() => _registered = true);
    } on GymApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) {
        setState(() => _error = 'Could not reach the gym API. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration({
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        color: _textMuted,
        fontSize: 16,
        fontWeight: FontWeight.w400,
      ),
      filled: true,
      fillColor: _inputFill,
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 18, right: 14),
        child: Icon(prefixIcon, color: Colors.white, size: 22),
      ),
      suffixIcon: suffixIcon,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _inputBorder, width: 1),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: _inputBorder.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _voltLime, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double heroHeight = (MediaQuery.of(context).size.height * 0.34).clamp(
      210.0,
      320.0,
    );

    return Scaffold(
      backgroundColor: _bgDark,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 1. Top Gym Hero Photo + PeakFit Gym Logo
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  height: heroHeight,
                  width: double.infinity,
                  child: Image.network(
                    // Replace with Image.asset('assets/gym_hero.jpg', fit: BoxFit.cover) for local asset
                    'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=1000&q=80',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(color: _inputFill),
                  ),
                ),
                Container(
                  height: heroHeight,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.30),
                        Colors.black.withValues(alpha: 0.40),
                        _bgDark,
                      ],
                      stops: const [0.0, 0.82, 1.0],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 16.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CustomPaint(
                        size: const Size(86, 36),
                        painter: const _PeakMountainPainter(color: _voltLime),
                      ),
                      const SizedBox(height: 6),
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            fontStyle: FontStyle.italic,
                            letterSpacing: -0.3,
                          ),
                          children: [
                            TextSpan(
                              text: 'PeakFit ',
                              style: TextStyle(color: Colors.white),
                            ),
                            TextSpan(
                              text: 'Gym',
                              style: TextStyle(color: _voltLime),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // 2. Registration Form or Success State
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: _registered
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28.0),
                          child: Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: _inputFill,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: _inputBorder),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: _voltLime.withValues(alpha: 0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.check_circle_outline_rounded,
                                    color: _voltLime,
                                    size: 42,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Your member account was created.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                SizedBox(
                                  width: double.infinity,
                                  height: 56,
                                  child: FilledButton(
                                    onPressed: widget.onBackToLogin,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _voltLime,
                                      foregroundColor: _bgDark,
                                      shape: const StadiumBorder(),
                                    ),
                                    child: const Text(
                                      'Go to sign-in',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 8),
                              const Text(
                                'Create account',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Center(
                                child: Container(
                                  width: 110,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: _voltLime,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 28),

                              // Full Name Field
                              TextFormField(
                                controller: _name,
                                enabled: !_saving,
                                textInputAction: TextInputAction.next,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                                decoration: _fieldDecoration(
                                  hintText: 'Full name',
                                  prefixIcon: Icons.person_outline_rounded,
                                ),
                                validator: (value) =>
                                    (value ?? '').trim().length < 2
                                    ? 'Enter your full name.'
                                    : null,
                              ),
                              const SizedBox(height: 14),

                              // Phone Number Field
                              TextFormField(
                                controller: _phone,
                                enabled: !_saving,
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.next,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                                decoration: _fieldDecoration(
                                  hintText: 'Phone number',
                                  prefixIcon: Icons.phone,
                                ),
                                validator: (value) =>
                                    (value ?? '').trim().isEmpty
                                    ? 'Enter your phone number.'
                                    : null,
                              ),
                              const SizedBox(height: 14),

                              // Password Field
                              TextFormField(
                                controller: _password,
                                enabled: !_saving,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.next,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                                decoration: _fieldDecoration(
                                  hintText: 'Password',
                                  prefixIcon: Icons.lock_outline,
                                  suffixIcon: Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: IconButton(
                                      onPressed: _saving
                                          ? null
                                          : () => setState(
                                              () => _obscurePassword =
                                                  !_obscurePassword,
                                            ),
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: Colors.white,
                                        size: 22,
                                      ),
                                    ),
                                  ),
                                ),
                                validator: (value) => (value ?? '').length < 12
                                    ? 'Use at least 12 characters.'
                                    : null,
                              ),
                              const SizedBox(height: 14),

                              // Confirm Password Field
                              TextFormField(
                                controller: _confirmPassword,
                                enabled: !_saving,
                                obscureText: _obscureConfirmPassword,
                                textInputAction: TextInputAction.done,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                                decoration: _fieldDecoration(
                                  hintText: 'Confirm password',
                                  prefixIcon: Icons.lock_outline,
                                  suffixIcon: Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: IconButton(
                                      onPressed: _saving
                                          ? null
                                          : () => setState(
                                              () => _obscureConfirmPassword =
                                                  !_obscureConfirmPassword,
                                            ),
                                      icon: Icon(
                                        _obscureConfirmPassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: Colors.white,
                                        size: 22,
                                      ),
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  if ((value ?? '').isEmpty) {
                                    return 'Confirm your password.';
                                  }
                                  if (value != _password.text) {
                                    return 'Passwords do not match.';
                                  }
                                  return null;
                                },
                                onFieldSubmitted: (_) => _register(),
                              ),
                              const SizedBox(height: 20),

                              // Error Message
                              if (_error case final message?) ...[
                                Text(
                                  message,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.redAccent,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],

                              // Create Account Pill Button
                              SizedBox(
                                height: 60,
                                child: FilledButton(
                                  onPressed: _saving ? null : _register,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _voltLime,
                                    disabledBackgroundColor: _voltLime
                                        .withValues(alpha: 0.55),
                                    foregroundColor: _bgDark,
                                    disabledForegroundColor: _bgDark.withValues(
                                      alpha: 0.75,
                                    ),
                                    shape: const StadiumBorder(),
                                  ),
                                  child: Text(
                                    _saving
                                        ? 'Creating account…'
                                        : 'Create account',
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 22),

                              // Already a member? Sign in
                              Center(
                                child: GestureDetector(
                                  onTap: _saving ? null : widget.onBackToLogin,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8.0,
                                      horizontal: 12.0,
                                    ),
                                    child: RichText(
                                      text: TextSpan(
                                        style: const TextStyle(fontSize: 16),
                                        children: [
                                          const TextSpan(
                                            text: 'Already a member? ',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w400,
                                            ),
                                          ),
                                          TextSpan(
                                            text: 'Sign in',
                                            style: TextStyle(
                                              color: _saving
                                                  ? _voltLime.withValues(
                                                      alpha: 0.5,
                                                    )
                                                  : _voltLime,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeakMountainPainter extends CustomPainter {
  const _PeakMountainPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(size.width * 0.14, size.height * 0.85)
      ..lineTo(size.width * 0.34, size.height * 0.46)
      ..lineTo(size.width * 0.44, size.height * 0.66)
      ..moveTo(size.width * 0.36, size.height * 0.85)
      ..lineTo(size.width * 0.58, size.height * 0.24)
      ..lineTo(size.width * 0.86, size.height * 0.85);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PeakMountainPainter oldDelegate) =>
      oldDelegate.color != color;
}

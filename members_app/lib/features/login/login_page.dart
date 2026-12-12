import 'package:flutter/material.dart';

import '/core/api/gym_api.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.api,
    required this.onSignedIn,
    required this.onCreateAccount,
  });

  final GymApi api;
  final ValueChanged<MemberSession> onSignedIn;
  final VoidCallback onCreateAccount;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _password = TextEditingController();

  bool _busy = false;
  bool _obscurePassword = true;
  String? _error;

  // Colors matching the PeakFit Gym mockup
  static const Color _bgDark = Color(0xFF141619);
  static const Color _inputFill = Color(0xFF212429);
  static const Color _inputBorder = Color(0xFF4B4F56);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFD0D3D9);

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final session = await widget.api.signIn(
        phone: _phone.text.trim(),
        password: _password.text,
      );

      if (mounted) widget.onSignedIn(session);
    } on GymApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) {
        setState(() => _error = 'Could not reach the gym API. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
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
    final double heroHeight = (MediaQuery.of(context).size.height * 0.40).clamp(
      240.0,
      380.0,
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

            // 2. Login Form Section
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 12),
                        const Text(
                          'Welcome back',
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
                        const SizedBox(height: 32),

                        // Phone Number Input
                        TextFormField(
                          controller: _phone,
                          enabled: !_busy,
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
                          validator: (value) => (value ?? '').trim().isEmpty
                              ? 'Enter your phone number.'
                              : null,
                        ),
                        const SizedBox(height: 16),

                        // Password Input
                        TextFormField(
                          controller: _password,
                          enabled: !_busy,
                          obscureText: _obscurePassword,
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
                                onPressed: _busy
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
                          validator: (value) => (value ?? '').isEmpty
                              ? 'Enter your password.'
                              : null,
                          onFieldSubmitted: (_) => _submit(),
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

                        // Sign In Pill Button
                        SizedBox(
                          height: 60,
                          child: FilledButton(
                            onPressed: _busy ? null : _submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: _voltLime,
                              disabledBackgroundColor: _voltLime.withValues(
                                alpha: 0.55,
                              ),
                              foregroundColor: _bgDark,
                              disabledForegroundColor: _bgDark.withValues(
                                alpha: 0.75,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              _busy ? 'Signing in…' : 'Sign in',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Create an account (preserves widget.onCreateAccount)
                        Center(
                          child: TextButton.icon(
                            onPressed: _busy ? null : widget.onCreateAccount,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                            ),
                            icon: const Icon(
                              Icons.person_add_alt_1_outlined,
                              color: _voltLime,
                              size: 22,
                            ),
                            label: const Text(
                              'Create an account',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Colors.white,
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

import 'package:flutter/material.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key, required this.onGetStarted});

  final VoidCallback onGetStarted;

  static const _lime = Color(0xFFD7FA69);
  static const _heroUrl =
      'https://images.unsplash.com/photo-1534438327276-14e5300c3a48'
      '?auto=format&fit=crop&w=1000&q=80';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF10110F),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                _heroUrl,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: Color(0xFF20231C)),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x55000000),
                      Color(0x00000000),
                      Color(0xB3000000),
                      Color(0xFF080908),
                    ],
                    stops: [0, 0.32, 0.68, 1],
                  ),
                ),
              ),
              SafeArea(
                minimum: const EdgeInsets.fromLTRB(100, 20, 104, 150),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                   
                    const Spacer(),
                    const Text(
                      'Train with purpose.\nBuild your strength.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 36,
                        height: 1.06,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.1,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: onGetStarted,
                      style: FilledButton.styleFrom(
                        backgroundColor: Color(0xFFC8F000),
                        foregroundColor: const Color(0xFF151A0D),
                        minimumSize: const Size(0, 58),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      child: const Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: Colors.white,
                            foregroundColor: Color(0xFF151A0D),
                            child: Icon(Icons.arrow_forward, size: 25),
                          ),
                          Expanded(
                            child: Text(
                              'Get Started',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 50,
                            child: Icon(Icons.keyboard_double_arrow_right),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

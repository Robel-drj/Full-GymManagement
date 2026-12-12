import 'package:flutter/material.dart';

import 'core/api/gym_api.dart';
import 'features/home/member_home_shell.dart';
import 'features/login/login_page.dart';
import 'features/register/register_page.dart';
import 'features/welcome/welcome_page.dart';
class MembersApp extends StatefulWidget {
  const MembersApp({super.key});

  @override
  State<MembersApp> createState() => _MembersAppState();
}

class _MembersAppState extends State<MembersApp> {
  final _api = GymApi();
  MemberSession? _session;
bool _started = false;
  @override
  Widget build(BuildContext context) {
    final session = _session;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PeakFit Gym',
      theme: ThemeData(colorSchemeSeed: const Color(0xFFF26E00)),
     home: Builder(
        builder: (context) {
          if (session != null) {
            return MemberHomeShell(
              api: _api,
              session: session,
              onSignOut: () => setState(() => _session = null),
            );
          }

          if (!_started) {
            return WelcomePage(
              onGetStarted: () => setState(() => _started = true),
            );
          }

          return LoginPage(
            api: _api,
            onSignedIn: (value) => setState(() => _session = value),
            onCreateAccount: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (routeContext) => RegisterPage(
                    api: _api,
                    onBackToLogin: () => Navigator.of(routeContext).pop(),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

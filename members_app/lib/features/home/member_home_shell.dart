import 'package:flutter/material.dart';

import '../../core/api/gym_api.dart';
import '../dashboard/dashboard_page.dart';
import '../inbox/inbox_page.dart';
import '../music/workout_music_page.dart';
import '../receipts/receipts_page.dart';
import '../training/training_page.dart';

class MemberHomeShell extends StatefulWidget {
  const MemberHomeShell({
    super.key,
    required this.api,
    required this.session,
    required this.onSignOut,
  });

  final GymApi api;
  final MemberSession session;
  final VoidCallback onSignOut;

  @override
  State<MemberHomeShell> createState() => _MemberHomeShellState();
}

class _MemberHomeShellState extends State<MemberHomeShell> {
  int _selectedIndex = 0;
  final _openedTabs = <int>{0};

  // PeakFit Gym Palette
  static const Color _bgDark = Color(0xFF141619);
  static const Color _navSurface = Color(0xFF1A1D21);
  static const Color _navBorder = Color(0xFF2D3138);

  void _selectTab(int index) {
    setState(() {
      _selectedIndex = index;
      _openedTabs.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final session = widget.session;

    return Scaffold(
      backgroundColor: _bgDark,
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          DashboardPage(
            api: api,
            session: session,
            onSignOut: widget.onSignOut,
          ),
          if (_openedTabs.contains(1))
            TrainingPage(api: api, session: session)
          else
            const SizedBox.shrink(),
          if (_openedTabs.contains(2))
            WorkoutMusicPage(api: api, session: session)
          else
            const SizedBox.shrink(),
          if (_openedTabs.contains(3))
            InboxPage(api: api, session: session)
          else
            const SizedBox.shrink(),
          if (_openedTabs.contains(4))
            ReceiptsPage(api: api, session: session)
          else
            const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: _navSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: const Border(top: BorderSide(color: _navBorder, width: 1)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
            child: Row(
              children: [
                _NavDotItem(
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home_rounded,
                  label: 'Home',
                  selected: _selectedIndex == 0,
                  onTap: () => _selectTab(0),
                ),
                _NavDotItem(
                  icon: Icons.fitness_center_outlined,
                  selectedIcon: Icons.fitness_center_rounded,
                  label: 'Training',
                  selected: _selectedIndex == 1,
                  onTap: () => _selectTab(1),
                ),
                _NavDotItem(
                  icon: Icons.music_note_outlined,
                  selectedIcon: Icons.music_note_rounded,
                  label: 'Music',
                  selected: _selectedIndex == 2,
                  onTap: () => _selectTab(2),
                ),
                _NavDotItem(
                  icon: Icons.mail_outline_rounded,
                  selectedIcon: Icons.mail_rounded,
                  label: 'Inbox',
                  selected: _selectedIndex == 3,
                  onTap: () => _selectTab(3),
                ),
                _NavDotItem(
                  icon: Icons.receipt_long_outlined,
                  selectedIcon: Icons.receipt_long_rounded,
                  label: 'Receipts',
                  selected: _selectedIndex == 4,
                  onTap: () => _selectTab(4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavDotItem extends StatelessWidget {
  const _NavDotItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _inactiveSlate = Color(0xFF9CA3AF);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? selectedIcon : icon,
                size: 23,
                color: selected ? _voltLime : _inactiveSlate,
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? _voltLime : _inactiveSlate,
                ),
              ),
              const SizedBox(height: 5),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                width: selected ? 5 : 0,
                height: 5,
                decoration: BoxDecoration(
                  color: selected ? _voltLime : Colors.transparent,
                  shape: BoxShape.circle,
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: _voltLime.withValues(alpha: 0.65),
                            blurRadius: 6,
                          ),
                        ]
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

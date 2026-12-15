import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/gym_api.dart';
import 'training_items.dart';
import 'training_video.dart';
class TrainingPage extends StatefulWidget {
  const TrainingPage({super.key, required this.api, required this.session});

  final GymApi api;
  final MemberSession session;

  @override
  State<TrainingPage> createState() => _TrainingPageState();
}

class _TrainingPageState extends State<TrainingPage> {
  late Future<List<TrainingPost>> _posts;
  late Future<List<TrainingEvent>> _events;
late Future<List<Map<String, dynamic>>> _schedule;

 
  // PeakFit Gym Palette
  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  static const List<String> _weekdays = [
    'MON',
    'TUE',
    'WED',
    'THU',
    'FRI',
    'SAT',
    'SUN',
  ];

  static const List<String> _months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  @override
  void initState() {
    super.initState();
    _loadTraining();
  }

  void _loadTraining() {
    final token = widget.session.token;
_schedule = widget.api.trainerSchedule(token);
    _posts = widget.api
        .trainingPosts(token)
        .then((rows) => rows.map(TrainingPost.fromJson).toList());

    _events = widget.api
        .trainingEvents(token)
        .then((rows) => rows.map(TrainingEvent.fromJson).toList());
  }

  Future<void> _refresh() async {
    setState(_loadTraining);
  }

  DateTime? _ethiopiaTime(DateTime? start) {
    if (start == null) return null;
    return start.toUtc().add(const Duration(hours: 3));
  }

  String _formatTimeOnly(BuildContext context, DateTime? start) {
    final time = _ethiopiaTime(start);
    if (time == null) return 'Time TBA';
    final format = MaterialLocalizations.of(context);
    return '${format.formatTimeOfDay(TimeOfDay.fromDateTime(time))} EAT';
  }

  String _formatFullEthiopiaDate(BuildContext context, DateTime? start) {
    final time = _ethiopiaTime(start);
    if (time == null) return 'Start time unavailable';
    final format = MaterialLocalizations.of(context);
    return '${format.formatMediumDate(time)} · '
        '${format.formatTimeOfDay(TimeOfDay.fromDateTime(time))} Ethiopia time';
  }

  Future<void> _openVideo(String link) async {
    final url = Uri.tryParse(link);

    try {
      if (url != null && url.scheme == 'https' && url.host.isNotEmpty) {
        if (await launchUrl(url)) return;
      }
    } on Exception {
      // Show the same message if the link could not be opened.
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: _cardSurface,
        behavior: SnackBarBehavior.floating,
        content: Text(
          'Could not open the video link.',
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Editorial Top Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
              child: Row(
                children: [
                  if (canPop) ...[
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: _cardSurface,
                        shape: BoxShape.circle,
                        border: Border.all(color: _cardBorder),
                      ),
                      child: IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                        tooltip: 'Back',
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Training',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Schedule & Coach Workouts',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _cardSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: IconButton(
                      onPressed: _refresh,
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      tooltip: 'Refresh training',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _cardSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: Center(
                      child: CustomPaint(
                        size: const Size(26, 14),
                        painter: const _PeakMountainPainter(color: _voltLime),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Container(
              height: 1,
              width: double.infinity,
              color: _cardBorder.withValues(alpha: 0.7),
            ),

            // 2. Scrollable Feed
            Expanded(
              child: RefreshIndicator(
                color: _voltLime,
                backgroundColor: _cardSurface,
                onRefresh: _refresh,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                      children: [
                        // Section 1: Left-Accented Timeline Schedule Cards
                        _TrainingSection<Map<String, dynamic>>(
                          title: 'MY TRAINER’S SCHEDULE',
                          badgeText: 'Weekly · Ethiopia Time',
                          emptyMessage:
                              'No weekly schedule is available for your current membership.',
                          request: _schedule,
                          itemBuilder: (slot) {
                            final weekday = slot['weekday'] as int;
                            final day = _weekdays[weekday - 1];

                            return Card(
                              color: _cardSurface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: const BorderSide(color: _cardBorder),
                              ),
                              child: ListTile(
                                leading: const Icon(
                                  Icons.schedule_rounded,
                                  color: _voltLime,
                                ),
                                title: Text(
                                  '$day · ${slot['startsAt']}–${slot['endsAt']}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${slot['trainerName']}\n${slot['description']}',
                                  style: const TextStyle(color: _textMuted),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 26),
                        _TrainingSection<TrainingEvent>(
                          title: 'GYM EVENTS',
                          badgeText: 'Ethiopia Time',
                          emptyMessage: 'No scheduled events yet.',
                          request: _events,
                          itemBuilder: (event) {
                            final eat = _ethiopiaTime(event.startsAt);
                            final details = event.description?.trim() ?? '';

                            return _TimelineEventCard(
                              event: event,
                              weekdayLabel: eat != null
                                  ? _weekdays[eat.weekday - 1]
                                  : 'DATE',
                              dayLabel: eat != null ? '${eat.day}' : '--',
                              monthLabel: eat != null
                                  ? _months[eat.month - 1]
                                  : 'TBA',
                              timeBadge: _formatTimeOnly(
                                context,
                                event.startsAt,
                              ),
                              fullDateText: _formatFullEthiopiaDate(
                                context,
                                event.startsAt,
                              ),
                              description: details,
                            );
                          },
                        ),

                        const SizedBox(height: 26),

                        // Section 2: Editorial Coach Workout Posts
                        _TrainingSection<TrainingPost>(
                          title: 'WORKOUT POSTS',
                          badgeText: 'Latest from Coaches',
                          emptyMessage: 'No workout posts yet.',
                          request: _posts,
                          itemBuilder: (post) {
                            return _EditorialWorkoutCard(
                              post: post,
                              onWatchVideo:
                                  post.videoUrl != null &&
                                      post.videoUrl!.isNotEmpty
                                  ? () => _openVideo(post.videoUrl!)
                                  : null,
                            );
                          },
                        ),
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

class _TrainingSection<T> extends StatelessWidget {
  const _TrainingSection({
    required this.title,
    required this.badgeText,
    required this.emptyMessage,
    required this.request,
    required this.itemBuilder,
  });

  final String title;
  final String badgeText;
  final String emptyMessage;
  final Future<List<T>> request;
  final Widget Function(T) itemBuilder;

  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _oliveChipBg = Color(0xFF2B3314);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: _textMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _oliveChipBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _voltLime.withValues(alpha: 0.3)),
              ),
              child: Text(
                badgeText,
                style: const TextStyle(
                  color: _voltLime,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        FutureBuilder<List<T>>(
          future: request,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: const LinearProgressIndicator(
                  color: _voltLime,
                  backgroundColor: _cardSurface,
                  minHeight: 4,
                ),
              );
            }

            if (snapshot.hasError) {
              final error = snapshot.error;
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.redAccent.withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  error is GymApiException
                      ? error.message
                      : 'Could not load $title. Tap Refresh to retry.',
                  style: const TextStyle(color: Colors.redAccent, fontSize: 14),
                ),
              );
            }

            final items = snapshot.data!;
            if (items.isEmpty) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 28,
                  horizontal: 20,
                ),
                decoration: BoxDecoration(
                  color: _cardSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _cardBorder),
                ),
                child: Text(
                  emptyMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _textMuted, fontSize: 14.5),
                ),
              );
            }

            return Column(children: items.map(itemBuilder).toList());
          },
        ),
      ],
    );
  }
}

class _TimelineEventCard extends StatelessWidget {
  const _TimelineEventCard({
    required this.event,
    required this.weekdayLabel,
    required this.dayLabel,
    required this.monthLabel,
    required this.timeBadge,
    required this.fullDateText,
    required this.description,
  });

  final TrainingEvent event;
  final String weekdayLabel;
  final String dayLabel;
  final String monthLabel;
  final String timeBadge;
  final String fullDateText;
  final String description;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder, width: 1.1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Volt Lime Left Timeline Accent Bar
              Container(width: 4, color: _voltLime),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Compact Calendar Date Block
                      Container(
                        width: 54,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _bgDark,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _cardBorder),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              weekdayLabel,
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              dayLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              monthLabel,
                              style: const TextStyle(
                                color: _voltLime,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Event Title, Ethiopia Time Chip & Description
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _bgDark,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: _cardBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.schedule_rounded,
                                    color: _voltLime,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      fullDateText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFFD6DCE2),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (description.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                description,
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontSize: 13.5,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorialWorkoutCard extends StatelessWidget {
  const _EditorialWorkoutCard({required this.post, required this.onWatchVideo});

  final TrainingPost post;
  final VoidCallback? onWatchVideo;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'PF';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final author = post.authorName?.trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Coach Header Row (when authorName is present)
          if (author != null && author.isNotEmpty) ...[
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _voltLime.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _voltLime.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      _initials(author),
                      style: const TextStyle(
                        color: _voltLime,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        author,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 1),
                      const Text(
                        'PeakFit Coach',
                        style: TextStyle(color: _textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _bgDark,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _cardBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.fitness_center_rounded,
                        color: _voltLime,
                        size: 13,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'WORKOUT',
                        style: TextStyle(
                          color: _voltLime,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],

          // Post Title
          Text(
            post.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),

          const SizedBox(height: 12),

          // Highlighted Workout Notes Panel
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _bgDark,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _cardBorder),
            ),
            child: Text(
              post.body,
              style: const TextStyle(
                color: Color(0xFFD6DCE2),
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ),
if (post.imageUrl case final imageUrl?) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                imageUrl,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Text(
                  'Photo unavailable.',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ),
          ],
          // Action Footer with Solid Volt Lime Watch Video Button
         if (post.videoPlaybackUrl case final playbackUrl?) ...[
            const SizedBox(height: 14),
            TrainingVideo(key: ValueKey(playbackUrl), url: playbackUrl),
          ] else if (onWatchVideo != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 44,
              child: FilledButton.icon(
                onPressed: onWatchVideo,
                style: FilledButton.styleFrom(
                  backgroundColor: _voltLime,
                  foregroundColor: _bgDark,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 22),
                label: const Text(
                  'Watch video',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ],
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
      ..strokeWidth = 2.6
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

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class TrainingVideo extends StatefulWidget {
  const TrainingVideo({super.key, required this.url});

  final String url;

  @override
  State<TrainingVideo> createState() => _TrainingVideoState();
}

class _TrainingVideoState extends State<TrainingVideo> {
  late VideoPlayerController _controller;
  late Future<void> _initialization;

  // PeakFit Gym Palette
  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  void initState() {
    super.initState();
    _initController();
  }

  void _initController() {
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _initialization = _controller.initialize().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant TrainingVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller.dispose();
      setState(_initController);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _retry() {
    _controller.dispose();
    setState(_initController);
  }

  Future<void> _togglePlayback(VideoPlayerValue value) async {
    if (value.isPlaying) {
      await _controller.pause();
    } else {
      if (value.position >= value.duration && value.duration > Duration.zero) {
        await _controller.seekTo(Duration.zero);
      }
      await _controller.play();
    }
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _bgDark,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.redAccent.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.redAccent,
                  size: 20,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Could not load this video.',
                    style: TextStyle(color: Colors.white70, fontSize: 13.5),
                  ),
                ),
                TextButton(
                  onPressed: _retry,
                  style: TextButton.styleFrom(foregroundColor: _voltLime),
                  child: const Text(
                    'Retry',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          );
        }

        if (snapshot.connectionState != ConnectionState.done) {
          // 16:9 dark media placeholder while fetching first frame
          return AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              decoration: BoxDecoration(
                color: _bgDark,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _cardBorder),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      color: _voltLime,
                    ),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Loading video preview…',
                    style: TextStyle(color: _textMuted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          );
        }

        return ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: _controller,
          builder: (context, value, _) {
            if (value.hasError) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _bgDark,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.redAccent.withValues(alpha: 0.5),
                  ),
                ),
                child: const Text(
                  'This video could not be played.',
                  style: TextStyle(color: Colors.white70, fontSize: 13.5),
                ),
              );
            }

            final aspectRatio = value.aspectRatio > 0
                ? value.aspectRatio
                : 16 / 9;
            final isMuted = value.volume == 0;

            return ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black,
                  border: Border.all(color: _cardBorder),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: AspectRatio(
                  aspectRatio: aspectRatio,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _togglePlayback(value),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // 1. Full Video Frame Visual
                        VideoPlayer(_controller),

                        // 2. Subtle Bottom Gradient for Controls Legibility
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.72),
                                  ],
                                  stops: const [0.0, 0.55, 1.0],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // 3. Center Volt-Lime Play Button Overlay (when paused)
                        if (!value.isPlaying)
                          Center(
                            child: Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                color: _voltLime,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    blurRadius: 16,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: _bgDark,
                                size: 36,
                              ),
                            ),
                          ),

                        // 4. Top-Right Mute / Unmute Pill
                        Positioned(
                          top: 10,
                          right: 10,
                          child: GestureDetector(
                            onTap: () async {
                              await _controller.setVolume(isMuted ? 1.0 : 0.0);
                            },
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: _bgDark.withValues(alpha: 0.75),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white24),
                              ),
                              child: Icon(
                                isMuted
                                    ? Icons.volume_off_rounded
                                    : Icons.volume_up_rounded,
                                color: Colors.white,
                                size: 17,
                              ),
                            ),
                          ),
                        ),

                        // 5. Bottom Overlay Controls (Play/Pause, Time & Volt-Lime Scrubber)
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 10,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () => _togglePlayback(value),
                                    child: Icon(
                                      value.isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: _voltLime,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${_formatDuration(value.position)} / ${_formatDuration(value.duration)}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black87,
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: SizedBox(
                                  height: 5,
                                  child: VideoProgressIndicator(
                                    _controller,
                                    allowScrubbing: true,
                                    padding: EdgeInsets.zero,
                                    colors: const VideoProgressColors(
                                      playedColor: _voltLime,
                                      bufferedColor: Colors.white38,
                                      backgroundColor: _cardSurface,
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
            );
          },
        );
      },
    );
  }
}

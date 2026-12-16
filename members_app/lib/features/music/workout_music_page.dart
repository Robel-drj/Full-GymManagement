import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../core/api/gym_api.dart';

typedef MusicPage = ({
  List<Map<String, dynamic>> videos,
  String? nextPageToken,
});

class WorkoutMusicPage extends StatefulWidget {
  const WorkoutMusicPage({
    super.key,
    required this.api,
    required this.session,
  });

  final GymApi api;
  final MemberSession session;

  @override
  State<WorkoutMusicPage> createState() => _WorkoutMusicPageState();
}

class _WorkoutMusicPageState extends State<WorkoutMusicPage> {
  static const _genres = {
    'phonk': 'Phonk',
    'electronic': 'Electronic',
    'rnb': 'R&B',
    'rap': 'Rap',
    'other': 'Other',
  };

  // PeakFit Gym Palette
  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  String _genre = 'phonk';
  late Future<MusicPage> _videos;
  bool _loadingMore = false;
  String? _loadMoreError;

  late final YoutubePlayerController _playerController;
  String? _activeVideoId;
  String? _activeTitle;
  String? _activeChannel;
  String? _activeThumbnail;
  bool _isPlaying = false;
  bool _isBuffering = false;

  // Music controller state
  StreamSubscription<YoutubeVideoState>? _positionSubscription;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double? _scrubbingSeconds;
  double? _pendingSeekSeconds;
  DateTime? _pendingSeekUntil;

  int _volume = 75;

  bool _shuffleEnabled = false;
  bool _repeatEnabled = false;

  List<Map<String, dynamic>> _queueVideos = [];
  int _currentIndex = -1;

  String? _handledEndedVideoId;

  @override
  void initState() {
    super.initState();
    _videos = _loadVideos();

    _playerController = YoutubePlayerController(
      params: const YoutubePlayerParams(
        showControls: false,
        showFullscreenButton: false,
        mute: false,
        playsInline: true,
      ),
    );

    _playerController.listen((value) async {
      if (!mounted) return;

      final playing = value.playerState == PlayerState.playing;
      final buffering = value.playerState == PlayerState.buffering;
      var duration = value.metaData.duration;

      if (duration <= Duration.zero && _activeVideoId != null) {
        final rawDuration = await _playerController.duration;
        if (rawDuration > 0) {
          duration = Duration(milliseconds: (rawDuration * 1000).round());
        }
      }

      if (!mounted) return;

      if (playing != _isPlaying ||
          buffering != _isBuffering ||
          (duration > Duration.zero && duration != _duration)) {
        setState(() {
          _isPlaying = playing;
          _isBuffering = buffering;
          if (duration > Duration.zero) {
            _duration = duration;
          }
        });
      }

      if (value.playerState == PlayerState.ended &&
          _activeVideoId != null &&
          _handledEndedVideoId != _activeVideoId) {
        _handledEndedVideoId = _activeVideoId;
        _handleTrackEnded();
      }
    });

    _positionSubscription = _playerController.videoStateStream.listen((state) {
      if (!mounted || _scrubbingSeconds != null) return;

      final pending = _pendingSeekSeconds;
      final until = _pendingSeekUntil;
      if (pending != null && until != null) {
        final reportedSec = state.position.inMilliseconds / 1000.0;
        final reachedTarget = (reportedSec - pending).abs() <= 2.0;
        final timedOut = DateTime.now().isAfter(until);

        if (!reachedTarget && !timedOut) {
          return;
        }
        _pendingSeekSeconds = null;
        _pendingSeekUntil = null;
      }

      setState(() {
        _position = state.position;
      });
    });
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _playerController.close();
    super.dispose();
  }

  Future<void> _loadMore(MusicPage current) async {
    final token = current.nextPageToken;
    if (_loadingMore || token == null) return;

    final genre = _genre;
    final previousRequest = _videos;

    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });

    try {
      final next = await widget.api.workoutMusic(
        widget.session.token,
        genre: genre,
        pageToken: token,
      );

      if (!mounted || !identical(_videos, previousRequest)) return;

      final seen = current.videos.map((video) => video['videoId']).toSet();
      final combined = [
        ...current.videos,
        ...next.videos.where((video) => seen.add(video['videoId'])),
      ];

      setState(() {
        _videos = Future.value((
          videos: combined,
          nextPageToken:
              next.nextPageToken == token ? null : next.nextPageToken,
        ));
        _loadingMore = false;
      });
    } on Exception {
      if (!mounted || !identical(_videos, previousRequest)) return;

      setState(() {
        _loadingMore = false;
        _loadMoreError = 'Could not load more tracks. Try again.';
      });
    }
  }

  Future<MusicPage> _loadVideos() {
    return widget.api.workoutMusic(widget.session.token, genre: _genre);
  }

  Future<void> _refreshVideos() async {
    final selectedGenre = _genre;

    await _playerController.stopVideo();

    if (!mounted) return;

    setState(() {
      _activeVideoId = null;
      _activeTitle = null;
      _activeChannel = null;
      _activeThumbnail = null;
      _isPlaying = false;
      _isBuffering = false;
      _loadingMore = false;
      _loadMoreError = null;
      _position = Duration.zero;
      _duration = Duration.zero;
      _scrubbingSeconds = null;
      _pendingSeekSeconds = null;
      _pendingSeekUntil = null;

      _videos = widget.api.workoutMusic(
        widget.session.token,
        genre: selectedGenre,
        refresh: true,
      );
    });
  }

  void _selectGenre(String genre) {
    if (_genre == genre) return;

    setState(() {
      _genre = genre;
      _videos = _loadVideos();
      _loadingMore = false;
      _loadMoreError = null;
    });
  }

  Future<void> _toggleTrack(Map<String, dynamic> video) async {
    final videoId = video['videoId'] as String;
    final title = video['title'] as String;
    final channel = video['channelTitle'] as String;
    final thumbnail = video['thumbnailUrl'] as String?;

    if (_activeVideoId == videoId) {
      if (_isPlaying) {
        await _playerController.pauseVideo();
        if (mounted) setState(() => _isPlaying = false);
      } else {
        await _playerController.playVideo();
        if (mounted) setState(() => _isPlaying = true);
      }
      return;
    }

    setState(() {
      _activeVideoId = videoId;
      _activeTitle = title;
      _activeChannel = channel;
      _activeThumbnail = thumbnail;
      _isBuffering = true;
      _isPlaying = true;
      _currentIndex = _queueVideos.indexWhere(
        (item) => item['videoId'] == videoId,
      );

      _position = Duration.zero;
      _duration = Duration.zero;
      _scrubbingSeconds = null;
      _pendingSeekSeconds = null;
      _pendingSeekUntil = null;
      _handledEndedVideoId = null;
    });

    await _playerController.loadVideoById(videoId: videoId);
    await _playerController.playVideo();
    await _playerController.setVolume(_volume);
  }

  Future<void> _stopPlayback() async {
    await _playerController.stopVideo();
    if (!mounted) return;
    setState(() {
      _activeVideoId = null;
      _activeTitle = null;
      _activeChannel = null;
      _activeThumbnail = null;
      _isPlaying = false;
      _isBuffering = false;
      _position = Duration.zero;
      _duration = Duration.zero;
      _scrubbingSeconds = null;
      _pendingSeekSeconds = null;
      _pendingSeekUntil = null;
    });
  }

  Future<void> _playNext({bool automatic = false}) async {
    if (_queueVideos.isEmpty) return;

    int nextIndex;

    if (_shuffleEnabled && _queueVideos.length > 1) {
      do {
        nextIndex = math.Random().nextInt(_queueVideos.length);
      } while (nextIndex == _currentIndex);
    } else {
      nextIndex = _currentIndex + 1;

      if (nextIndex >= _queueVideos.length) {
        if (automatic) {
          await _stopPlayback();
          return;
        }
        nextIndex = 0;
      }
    }

    await _toggleTrack(_queueVideos[nextIndex]);
  }

  Future<void> _playPrevious() async {
    if (_queueVideos.isEmpty) return;

    if (_position.inSeconds > 3) {
      await _commitSeek(0);
      return;
    }

    final previousIndex = _currentIndex <= 0
        ? _queueVideos.length - 1
        : _currentIndex - 1;

    await _toggleTrack(_queueVideos[previousIndex]);
  }

  Future<void> _handleTrackEnded() async {
    if (!mounted || _activeVideoId == null) return;

    if (_repeatEnabled) {
      await _commitSeek(0);
      await _playerController.playVideo();
    } else {
      await _playNext(automatic: true);
    }
  }

  void _onScrubChanged(double seconds) {
    setState(() {
      _scrubbingSeconds = seconds;
      _position = Duration(milliseconds: (seconds * 1000).round());
    });
  }

  Future<void> _commitSeek(double seconds) async {
    final target = seconds.clamp(
      0.0,
      _duration.inMilliseconds > 0
          ? _duration.inMilliseconds / 1000.0
          : seconds,
    );

    setState(() {
      _position = Duration(milliseconds: (target * 1000).round());
      _scrubbingSeconds = null;
      _pendingSeekSeconds = target;
      _pendingSeekUntil = DateTime.now().add(
        const Duration(milliseconds: 2500),
      );
    });

    await _playerController.seekTo(seconds: target, allowSeekAhead: true);
    if (!_isPlaying) {
      await _playerController.playVideo();
    }
  }

  Future<void> _changeVolume(double value) async {
    final volume = value.round();

    setState(() {
      _volume = volume;
    });

    await _playerController.setVolume(volume);
  }

  @override
  Widget build(BuildContext context) {
    final bool canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            // Hidden 1x1 YouTube audio iframe (kept mounted so audio plays smoothly)
            Positioned(
              left: 0,
              top: 0,
              width: 1,
              height: 1,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.01,
                  child: YoutubePlayer(
                    controller: _playerController,
                    aspectRatio: 16 / 9,
                  ),
                ),
              ),
            ),

            Column(
              children: [
                // 1. Sleek Top Header Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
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
                              'Workout Music',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'PeakFit Audio & Playlists',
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
                          onPressed: _refreshVideos,
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.refresh_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          tooltip: 'Refresh music',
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
                            painter:
                                const _PeakMountainPainter(color: _voltLime),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Horizontal Volt-Lime Genre Filter Pills
                SizedBox(
                  height: 46,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      for (final genre in _genres.entries) ...[
                        _GenrePillButton(
                          label: genre.value,
                          selected: _genre == genre.key,
                          onTap: () => _selectGenre(genre.key),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 12),
                Container(
                  height: 1,
                  width: double.infinity,
                  color: _cardBorder.withValues(alpha: 0.7),
                ),

                // 3. Featured Hero Track + Compact Track Queue
                Expanded(
                  child: FutureBuilder<MusicPage>(
                    future: _videos,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(
                          child: CircularProgressIndicator(color: _voltLime),
                        );
                      }

                      if (snapshot.hasError) {
                        final error = snapshot.error;
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 400),
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: _cardSurface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: _cardBorder),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: Colors.redAccent,
                                    size: 40,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    error is GymApiException
                                        ? error.message
                                        : 'Could not load workout music.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 48,
                                    child: FilledButton(
                                      onPressed: _refreshVideos,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: _voltLime,
                                        foregroundColor: _bgDark,
                                        shape: const StadiumBorder(),
                                      ),
                                      child: const Text(
                                        'Try again',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      final page = snapshot.data!;
                      final videos = page.videos;
                      _queueVideos = videos;

                      if (_activeVideoId != null) {
                        _currentIndex = videos.indexWhere(
                          (video) => video['videoId'] == _activeVideoId,
                        );
                      }
                      final canLoadMore = page.nextPageToken != null;

                      final loadMoreFooter = Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_loadMoreError case final message?)
                              Text(
                                message,
                                style: const TextStyle(color: Colors.redAccent),
                              ),
                            OutlinedButton(
                              onPressed: _loadingMore
                                  ? null
                                  : () => _loadMore(page),
                              child: Text(
                                _loadingMore ? 'Loading…' : 'Load more',
                              ),
                            ),
                          ],
                        ),
                      );

                      if (videos.isEmpty && canLoadMore) {
                        return Center(child: loadMoreFooter);
                      }
                      if (videos.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 400),
                              padding: const EdgeInsets.symmetric(
                                vertical: 40,
                                horizontal: 24,
                              ),
                              decoration: BoxDecoration(
                                color: _cardSurface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: _cardBorder),
                              ),
                              child: const Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.music_off_rounded,
                                    color: _textMuted,
                                    size: 38,
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'No videos in this genre.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: _textMuted,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      final featuredVideo = videos.first;
                      final featuredId = featuredVideo['videoId'] as String;
                      final isFeaturedActive = _activeVideoId == featuredId;
                      final upNextVideos = videos.skip(1).toList();

                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: ListView(
                            padding: EdgeInsets.fromLTRB(
                              20,
                              18,
                              20,
                              _activeVideoId != null ? 210 : 28,
                            ),
                            children: [
                              // Featured Olive-Lime Hero Track Card
                              _FeaturedMixHeroCard(
                                video: featuredVideo,
                                genreLabel: _genres[_genre] ?? 'Workout',
                                isCurrent: isFeaturedActive,
                                isPlaying: isFeaturedActive && _isPlaying,
                                isBuffering: isFeaturedActive && _isBuffering,
                                onTogglePlay: () =>
                                    _toggleTrack(featuredVideo),
                              ),

                              // Compact Track Queue ("UP NEXT")
                              if (upNextVideos.isNotEmpty) ...[
                                const SizedBox(height: 24),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'UP NEXT',
                                      style: TextStyle(
                                        color: _textMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.1,
                                      ),
                                    ),
                                    Text(
                                      '${upNextVideos.length} ${upNextVideos.length == 1 ? 'track' : 'tracks'} in queue',
                                      style: const TextStyle(
                                        color: _textMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                for (final video in upNextVideos) ...[
                                  Builder(
                                    builder: (context) {
                                      final id = video['videoId'] as String;
                                      final isCurrent = _activeVideoId == id;
                                      return _CompactTrackTile(
                                        video: video,
                                        isCurrent: isCurrent,
                                        isPlaying: isCurrent && _isPlaying,
                                        isBuffering: isCurrent && _isBuffering,
                                        onTap: () => _toggleTrack(video),
                                      );
                                    },
                                  ),
                                ],
                              ],
                              if (canLoadMore) loadMoreFooter,
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),

            // 4. Option 3: Edge-to-Edge Studio Console Audio Bar
            if (_activeVideoId != null && _activeTitle != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _StudioConsoleAudioBar(
                  title: _activeTitle!,
                  channel: _activeChannel ?? '',
                  thumbnailUrl: _activeThumbnail,
                  isPlaying: _isPlaying,
                  isBuffering: _isBuffering,
                  position: _scrubbingSeconds != null
                      ? Duration(
                          milliseconds: (_scrubbingSeconds! * 1000).round(),
                        )
                      : _position,
                  duration: _duration,
                  volume: _volume,
                  shuffleEnabled: _shuffleEnabled,
                  repeatEnabled: _repeatEnabled,
                  onTogglePlay: () async {
                    if (_isPlaying) {
                      await _playerController.pauseVideo();
                    } else {
                      await _playerController.playVideo();
                    }
                  },
                  onPrevious: _playPrevious,
                  onNext: () => _playNext(),
                  onStop: _stopPlayback,
                  onScrubChanged: _onScrubChanged,
                  onScrubEnd: _commitSeek,
                  onVolumeChanged: _changeVolume,
                  onShuffle: () {
                    setState(() {
                      _shuffleEnabled = !_shuffleEnabled;
                    });
                  },
                  onRepeat: () {
                    setState(() {
                      _repeatEnabled = !_repeatEnabled;
                    });
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GenrePillButton extends StatelessWidget {
  const _GenrePillButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? _voltLime : _cardSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? _voltLime : _cardBorder,
            width: 1.1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: _voltLime.withValues(alpha: 0.22),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: selected ? _bgDark : Colors.white,
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _FeaturedMixHeroCard extends StatelessWidget {
  const _FeaturedMixHeroCard({
    required this.video,
    required this.genreLabel,
    required this.isCurrent,
    required this.isPlaying,
    required this.isBuffering,
    required this.onTogglePlay,
  });

  final Map<String, dynamic> video;
  final String genreLabel;
  final bool isCurrent;
  final bool isPlaying;
  final bool isBuffering;
  final VoidCallback onTogglePlay;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardOliveTop = Color(0xFF3B490B);
  static const Color _cardOliveBottom = Color(0xFF1E240A);
  static const Color _cardOliveBorder = Color(0xFF8EB118);
  static const Color _voltLime = Color(0xFFC8F000);

  @override
  Widget build(BuildContext context) {
    final title = video['title'] as String;
    final channelTitle = video['channelTitle'] as String;
    final thumbnail = video['thumbnailUrl'] as String?;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_cardOliveTop, _cardOliveBottom],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isCurrent ? _voltLime : _cardOliveBorder,
          width: isCurrent ? 1.8 : 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: _voltLime.withValues(alpha: isPlaying ? 0.2 : 0.12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'FEATURED ${genreLabel.toUpperCase()} MIX',
                  style: const TextStyle(
                    color: Color(0xFFD6DCE2),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _voltLime,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isPlaying ? 'PLAYING AUDIO' : 'TOP MIX',
                    style: const TextStyle(
                      color: _bgDark,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: onTogglePlay,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (thumbnail != null && thumbnail.isNotEmpty)
                        Image.network(
                          thumbnail,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              _FallbackCover(genreLabel: genreLabel),
                        )
                      else
                        _FallbackCover(genreLabel: genreLabel),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.45),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              channelTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFD6DCE2),
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: onTogglePlay,
                style: FilledButton.styleFrom(
                  backgroundColor: _voltLime,
                  foregroundColor: _bgDark,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: isBuffering
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: _bgDark,
                        ),
                      )
                    : Icon(
                        isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 22,
                      ),
                label: Text(
                  isBuffering
                      ? 'Loading Audio…'
                      : isPlaying
                          ? 'Pause Mix'
                          : 'Play Mix',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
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

class _CompactTrackTile extends StatelessWidget {
  const _CompactTrackTile({
    required this.video,
    required this.isCurrent,
    required this.isPlaying,
    required this.isBuffering,
    required this.onTap,
  });

  final Map<String, dynamic> video;
  final bool isCurrent;
  final bool isPlaying;
  final bool isBuffering;
  final VoidCallback onTap;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  Widget build(BuildContext context) {
    final title = video['title'] as String;
    final channelTitle = video['channelTitle'] as String;
    final thumbnail = video['thumbnailUrl'] as String?;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            color: isCurrent ? const Color(0xFF242B16) : _cardSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isCurrent ? _voltLime : _cardBorder,
              width: isCurrent ? 1.4 : 1.1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            splashColor: _voltLime.withValues(alpha: 0.12),
            highlightColor: _voltLime.withValues(alpha: 0.06),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 64,
                      height: 48,
                      child: thumbnail == null || thumbnail.isEmpty
                          ? Container(
                              color: _bgDark,
                              child: const Icon(
                                Icons.music_note_rounded,
                                color: _voltLime,
                                size: 22,
                              ),
                            )
                          : Image.network(
                              thumbnail,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: _bgDark,
                                child: const Icon(
                                  Icons.music_note_rounded,
                                  color: _voltLime,
                                  size: 22,
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isCurrent ? _voltLime : Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isPlaying
                              ? 'Playing now • $channelTitle'
                              : channelTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isCurrent
                                ? const Color(0xFFD6DCE2)
                                : _textMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isCurrent ? _voltLime : _bgDark,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isCurrent ? _voltLime : _cardBorder,
                      ),
                    ),
                    child: isBuffering
                        ? const Padding(
                            padding: EdgeInsets.all(10),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _bgDark,
                            ),
                          )
                        : Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: isCurrent ? _bgDark : _voltLime,
                            size: 20,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StudioConsoleAudioBar extends StatelessWidget {
  const _StudioConsoleAudioBar({
    required this.title,
    required this.channel,
    required this.thumbnailUrl,
    required this.isPlaying,
    required this.isBuffering,
    required this.position,
    required this.duration,
    required this.volume,
    required this.shuffleEnabled,
    required this.repeatEnabled,
    required this.onTogglePlay,
    required this.onPrevious,
    required this.onNext,
    required this.onStop,
    required this.onScrubChanged,
    required this.onScrubEnd,
    required this.onVolumeChanged,
    required this.onShuffle,
    required this.onRepeat,
  });

  final String title;
  final String channel;
  final String? thumbnailUrl;

  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;
  final int volume;
  final bool shuffleEnabled;
  final bool repeatEnabled;

  final VoidCallback onTogglePlay;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onStop;
  final ValueChanged<double> onScrubChanged;
  final ValueChanged<double> onScrubEnd;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onShuffle;
  final VoidCallback onRepeat;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  String _formatTime(Duration value) {
    final totalSeconds = value.inSeconds.clamp(0, 359999);
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final maxSeconds = duration.inMilliseconds > 0
        ? duration.inMilliseconds / 1000.0
        : 1.0;
    final currentSeconds = (position.inMilliseconds / 1000.0).clamp(
      0.0,
      maxSeconds,
    );

    return Container(
      decoration: BoxDecoration(
        color: _cardSurface,
        border: const Border(
          top: BorderSide(color: _cardBorder, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.7),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Top Edge-to-Edge Volt-Lime Scrubber Bar
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: _voltLime,
                    inactiveTrackColor: _cardBorder,
                    thumbColor: _voltLime,
                    overlayColor: _voltLime.withValues(alpha: 0.2),
                    trackHeight: 3.5,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 12,
                    ),
                    trackShape: const RectangularSliderTrackShape(),
                  ),
                  child: SizedBox(
                    height: 18,
                    child: Slider(
                      min: 0.0,
                      max: maxSeconds,
                      value: currentSeconds,
                      onChangeStart:
                          duration.inMilliseconds > 0 ? onScrubChanged : null,
                      onChanged:
                          duration.inMilliseconds > 0 ? onScrubChanged : null,
                      onChangeEnd:
                          duration.inMilliseconds > 0 ? onScrubEnd : null,
                    ),
                  ),
                ),

                // Timestamps Row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatTime(position),
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        duration.inMilliseconds > 0
                            ? _formatTime(duration)
                            : '--:--',
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 6),

                // 2. Middle Row: Cover + Track Info + Inline Volume + Close
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: thumbnailUrl != null && thumbnailUrl!.isNotEmpty
                              ? Image.network(
                                  thumbnailUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => _cover(),
                                )
                              : _cover(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isBuffering ? 'Connecting audio…' : channel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Compact Inline Volume Slider
                      Icon(
                        volume == 0
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        color: _textMuted,
                        size: 18,
                      ),
                      SizedBox(
                        width: 74,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: _voltLime,
                            inactiveTrackColor: _cardBorder,
                            thumbColor: _voltLime,
                            overlayColor: _voltLime.withValues(alpha: 0.16),
                            trackHeight: 2.8,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 4.5,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 10,
                            ),
                          ),
                          child: Slider(
                            min: 0,
                            max: 100,
                            value: volume.toDouble(),
                            onChanged: onVolumeChanged,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: onStop,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 30,
                          minHeight: 30,
                        ),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: _textMuted,
                          size: 19,
                        ),
                        tooltip: 'Stop audio',
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 4),

                // 3. Bottom Transport Row: Shuffle / Prev / Play-Pause / Next / Repeat
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        onPressed: onShuffle,
                        tooltip: 'Shuffle',
                        icon: Icon(
                          Icons.shuffle_rounded,
                          color: shuffleEnabled ? _voltLime : _textMuted,
                          size: 21,
                        ),
                      ),
                      IconButton(
                        onPressed: onPrevious,
                        tooltip: 'Previous',
                        icon: const Icon(
                          Icons.skip_previous_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      GestureDetector(
                        onTap: isBuffering ? null : onTogglePlay,
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: const BoxDecoration(
                            color: _voltLime,
                            shape: BoxShape.circle,
                          ),
                          child: isBuffering
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: _bgDark,
                                  ),
                                )
                              : Icon(
                                  isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: _bgDark,
                                  size: 28,
                                ),
                        ),
                      ),
                      IconButton(
                        onPressed: onNext,
                        tooltip: 'Next',
                        icon: const Icon(
                          Icons.skip_next_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      IconButton(
                        onPressed: onRepeat,
                        tooltip: 'Repeat one',
                        icon: Icon(
                          Icons.repeat_one_rounded,
                          color: repeatEnabled ? _voltLime : _textMuted,
                          size: 21,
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
  }

  Widget _cover() {
    return Container(
      color: _bgDark,
      child: const Icon(Icons.graphic_eq_rounded, color: _voltLime, size: 22),
    );
  }
}

class _FallbackCover extends StatelessWidget {
  const _FallbackCover({required this.genreLabel});

  final String genreLabel;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _voltLime = Color(0xFFC8F000);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _bgDark,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.graphic_eq_rounded,
              color: _voltLime,
              size: 40,
            ),
            const SizedBox(height: 6),
            Text(
              '$genreLabel Mix',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w700,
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
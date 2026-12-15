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

    _playerController.listen((value) {
      if (!mounted) return;
      final playing = value.playerState == PlayerState.playing;
      final buffering = value.playerState == PlayerState.buffering;
      if (playing != _isPlaying || buffering != _isBuffering) {
        setState(() {
          _isPlaying = playing;
          _isBuffering = buffering;
        });
      }
    });
  }

  @override
  void dispose() {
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
          nextPageToken: next.nextPageToken == token
              ? null
              : next.nextPageToken,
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
    });

    await _playerController.loadVideoById(videoId: videoId);
    await _playerController.playVideo();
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
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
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
                         onPressed: () {
                            setState(() {
                              _videos = _loadVideos();
                              _loadingMore = false;
                              _loadMoreError = null;
                            });
                          },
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
                                      onPressed: () {
                                        setState(() => _videos = _loadVideos());
                                      },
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
                              _activeVideoId != null ? 96 : 28,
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

            // 4. Docked Now Playing Audio Mini-Bar
            if (_activeVideoId != null && _activeTitle != null)
              Positioned(
                left: 16,
                right: 16,
                bottom: 12,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: _NowPlayingMiniBar(
                      title: _activeTitle!,
                      channel: _activeChannel ?? '',
                      thumbnailUrl: _activeThumbnail,
                      isPlaying: _isPlaying,
                      isBuffering: _isBuffering,
                      onTogglePlay: () async {
                        if (_isPlaying) {
                          await _playerController.pauseVideo();
                          if (mounted) setState(() => _isPlaying = false);
                        } else {
                          await _playerController.playVideo();
                          if (mounted) setState(() => _isPlaying = true);
                        }
                      },
                      onStop: _stopPlayback,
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
                          isPlaying ? 'Playing now • $channelTitle' : channelTitle,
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

class _NowPlayingMiniBar extends StatelessWidget {
  const _NowPlayingMiniBar({
    required this.title,
    required this.channel,
    required this.thumbnailUrl,
    required this.isPlaying,
    required this.isBuffering,
    required this.onTogglePlay,
    required this.onStop,
  });

  final String title;
  final String channel;
  final String? thumbnailUrl;
  final bool isPlaying;
  final bool isBuffering;
  final VoidCallback onTogglePlay;
  final VoidCallback onStop;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _voltLime, width: 1.3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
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
                      errorBuilder: (_, _, _) => Container(
                        color: _bgDark,
                        child: const Icon(
                          Icons.graphic_eq_rounded,
                          color: _voltLime,
                          size: 20,
                        ),
                      ),
                    )
                  : Container(
                      color: _bgDark,
                      child: const Icon(
                        Icons.graphic_eq_rounded,
                        color: _voltLime,
                        size: 20,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                  isBuffering
                      ? 'Connecting audio…'
                      : isPlaying
                          ? 'Playing • $channel'
                          : 'Paused • $channel',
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
          GestureDetector(
            onTap: onTogglePlay,
            child: Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: _voltLime,
                shape: BoxShape.circle,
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
                      color: _bgDark,
                      size: 22,
                    ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: onStop,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: const Icon(
              Icons.close_rounded,
              color: _textMuted,
              size: 19,
            ),
            tooltip: 'Stop audio',
          ),
        ],
      ),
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
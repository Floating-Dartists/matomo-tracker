import 'dart:async';

import 'package:flutter/material.dart';
import 'package:matomo_tracker/matomo_tracker.dart';
import 'package:video_player/video_player.dart';

typedef Video = ({String title, String url});

const _baseUrl = 'https://flutter.github.io/assets-for-api-docs/assets/videos';
const _videos = <Video>[
  (title: 'Bee', url: '$_baseUrl/bee.mp4'),
  (title: 'Butterfly', url: '$_baseUrl/butterfly.mp4'),
];

/// The sessions are kept outside of the page, so coming back to a video
/// continues its playback instead of counting a new one, even if the page was
/// closed in the meantime.
final _sessions = <Video, MediaSession>{};
final _positions = <Video, Duration>{};

/// Example for media tracking: one player that switches between videos.
///
/// Your Matomo server needs the Media Analytics plugin to show the result.
class MediaPage extends StatefulWidget {
  const MediaPage({super.key});

  @override
  State<MediaPage> createState() => _MediaPageState();
}

class _MediaPageState extends State<MediaPage> with TraceableClientMixin {
  Video _video = _videos.first;
  late VideoPlayerController _controller;
  bool _failed = false;

  @override
  String get actionName => 'Media';

  @override
  String get path => '/media';

  @override
  void initState() {
    super.initState();
    _open(_video);
  }

  @override
  void dispose() {
    _close();
    super.dispose();
  }

  /// Creating the session tracks the impression of the video.
  MediaSession _sessionFor(Video video) => _sessions.putIfAbsent(
        video,
        () => MediaSession(
          type: MediaType.video,
          resource: video.url,
          title: video.title,
          playerName: 'video_player',
          pvId: pvId,
          path: path,
        ),
      );

  Future<void> _open(Video video) async {
    final controller = VideoPlayerController.networkUrl(Uri.parse(video.url));
    _video = video;
    _controller = controller;
    _failed = false;
    _sessionFor(video);
    controller.addListener(() => _onPlayerChanged(video, controller.value));

    try {
      await controller.initialize();
      // The user might have switched to another video in the meantime.
      if (!mounted || controller != _controller) return;
      await controller.seekTo(_positions[video] ?? Duration.zero);
    } catch (_) {
      if (!mounted || controller != _controller) return;
      setState(() => _failed = true);
    }
  }

  /// Leaves the current video. This is not `finish()`, which would report the
  /// video as completed.
  void _close() {
    final value = _controller.value;
    _positions[_video] = value.isCompleted ? Duration.zero : value.position;
    _sessions[_video]?.pause();
    unawaited(_controller.dispose());
  }

  void _switchTo(Video video) {
    if (video == _video) return;
    setState(() {
      _close();
      _open(video);
    });
  }

  /// Forwards the state of the player to the session.
  void _onPlayerChanged(Video video, VideoPlayerValue value) {
    if (value.isCompleted) {
      // Removed, so that watching the video again is a new playback.
      _sessions.remove(video)?.finish();
      return;
    }
    if (!value.isPlaying) {
      _sessions[video]?.pause();
      return;
    }
    final session = _sessionFor(video);
    value.isBuffering ? session.seekStart() : session.seekFinish();
    session
      ..play()
      ..update(position: value.position, length: value.duration);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Media Tracking')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: _failed
                ? const Center(child: Text('The video could not be loaded.'))
                : _Player(controller: _controller),
          ),
          for (final video in _videos)
            ListTile(
              leading: const Icon(Icons.movie),
              title: Text(video.title),
              selected: video == _video,
              onTap: () => _switchTo(video),
            ),
        ],
      ),
    );
  }
}

class _Player extends StatelessWidget {
  const _Player({required this.controller});

  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) {
        if (!value.isInitialized) {
          return const Center(child: CircularProgressIndicator());
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: AspectRatio(
                aspectRatio: value.aspectRatio,
                child: VideoPlayer(controller),
              ),
            ),
            VideoProgressIndicator(controller, allowScrubbing: true),
            IconButton(
              tooltip: value.isPlaying ? 'Pause' : 'Play',
              onPressed: value.isPlaying ? controller.pause : controller.play,
              icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
            ),
          ],
        );
      },
    );
  }
}

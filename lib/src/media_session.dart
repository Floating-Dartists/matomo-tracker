import 'package:flutter/foundation.dart';
import 'package:matomo_tracker/src/matomo.dart';
import 'package:matomo_tracker/src/media_info.dart';
import 'package:matomo_tracker/utils/generate_code.dart';
import 'package:matomo_tracker/utils/random_alpha_numeric.dart';

/// Tracks one playback of a media with [MatomoTracker.trackMedia].
///
/// Forward the state changes of your media player to this class. It measures
/// how long the media was played and limits how often it is tracked. All
/// methods can be called repeatedly, e.g. from a listener of the player.
///
/// If the user switches to another media and comes back later, call [play] on
/// the same session to continue the playback. A new session is counted as a new
/// playback.
class MediaSession {
  /// Starts a session and tracks the impression of the media.
  ///
  /// Every request of the session is sent with the same [pvId], [path] and
  /// [dimensions], even if the user navigates to other screens. If [pvId] or
  /// [path] is `null`, the one of the last page view is used, see
  /// [MatomoTracker.attachLastScreenInfo]. Without a page view, the [pvId]
  /// is generated from [contentId], or is the [id] if there is none.
  ///
  /// The [MatomoTracker] must be initialized.
  MediaSession({
    required this.type,
    required this.resource,
    this.title,
    this.playerName,
    String? contentId,
    String? pvId,
    String? path,
    this.referrer,
    this.dimensions,
    MatomoTracker? tracker,
    // Not `clock.stopwatch`: it follows the wall clock, which can jump.
    @visibleForTesting Stopwatch Function() createStopwatch = Stopwatch.new,
  })  : _tracker = tracker ?? MatomoTracker.instance,
        _sinceImpression = createStopwatch()..start(),
        _watched = createStopwatch() {
    this.pvId = pvId ??
        _tracker.lastPvId ??
        (contentId == null ? id : generateCode(contentId));
    this.path = path ?? _tracker.lastPath;
    _track();
  }

  static const _firstUpdate = Duration(seconds: 1);
  static const _updateInterval = Duration(seconds: 10);

  /// Identifies this playback, see [MediaInfo.id].
  final String id = randomAlphaNumeric(6);

  final MediaType type;

  /// The URL of the media.
  final String resource;

  final String? title;
  final String? playerName;
  late final String pvId;
  late final String? path;

  /// The full URL the user came from.
  final String? referrer;
  final Map<String, String>? dimensions;

  final MatomoTracker _tracker;
  final Stopwatch _sinceImpression;
  final Stopwatch _watched;

  bool _playing = false;
  bool _seeking = false;
  bool _finished = false;

  Duration _lastTracked = Duration.zero;
  Duration? _timeToPlay;
  Duration? _position;
  Duration? _length;
  int? _width;
  int? _height;
  bool? _fullscreen;

  final _seenSegments = <int>{};
  final _pendingSegments = <int>[];

  /// The media starts or resumes playing.
  void play() {
    if (_finished) return;
    _timeToPlay ??= _sinceImpression.elapsed;
    _playing = true;
    _updateStopwatch();
  }

  /// The media is paused, or the user leaves it before its end.
  void pause() {
    if (_finished) return;
    _playing = false;
    _updateStopwatch();
    if (_watched.elapsed.inSeconds > _lastTracked.inSeconds) _track();
  }

  /// Stops measuring the played time until [seekFinish] is called.
  ///
  /// Can also be used while the media is buffering.
  void seekStart() {
    _seeking = true;
    _updateStopwatch();
  }

  /// Resumes measuring the played time, unless the media is paused.
  void seekFinish() {
    _seeking = false;
    _updateStopwatch();
  }

  /// Updates the state of the media, values left to `null` are unchanged.
  ///
  /// Call this regularly while the media is playing, at least every 5 seconds.
  /// It is only tracked about every 10 seconds of played time.
  void update({
    Duration? position,
    Duration? length,
    int? width,
    int? height,
    bool? fullscreen,
  }) {
    if (_finished) return;

    // Some players report negative values, e.g. for live streams.
    if (position != null) {
      _position = position.isNegative ? Duration.zero : position;
    }
    if (length != null && !length.isNegative) _length = length;
    _width = width ?? _width;
    _height = height ?? _height;
    _fullscreen = fullscreen ?? _fullscreen;

    if (!_watched.isRunning) return;
    _recordSegment();

    final interval =
        _lastTracked == Duration.zero ? _firstUpdate : _updateInterval;
    if (_watched.elapsed - _lastTracked >= interval) _track();
  }

  /// The media was played until its end.
  ///
  /// Use [pause] instead if the user leaves the media before its end, otherwise
  /// it is reported as completed. Ends this session: later calls are ignored,
  /// and playing the media again needs a new session.
  void finish() {
    if (_finished) return;
    _position = _length ?? _position;
    if (_watched.isRunning) _recordSegment();
    _playing = false;
    _updateStopwatch();
    _finished = true;
    _track();
  }

  void _updateStopwatch() {
    if (_playing && !_seeking) {
      _watched.start();
    } else {
      _watched.stop();
    }
  }

  void _recordSegment() {
    final segment = ((_position?.inSeconds ?? 0) / 5).ceil() * 5;
    if (segment > 0 && _seenSegments.add(segment)) {
      _pendingSegments.add(segment);
    }
  }

  void _track() {
    _lastTracked = _watched.elapsed;
    _tracker.trackMedia(
      mediaInfo: MediaInfo(
        id: id,
        type: type,
        resource: resource,
        title: title,
        playerName: playerName,
        timeSpent: _lastTracked,
        length: _length,
        position: _position,
        timeToPlay: _timeToPlay,
        width: _width,
        height: _height,
        fullscreen: _fullscreen,
        segments: List.of(_pendingSegments),
      ),
      pvId: pvId,
      path: path,
      referrer: referrer,
      dimensions: dimensions,
    );
    _pendingSegments.clear();
  }
}

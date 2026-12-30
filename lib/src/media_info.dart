import 'package:matomo_tracker/src/assert.dart';

/// The type of a media, corresponds with `ma_mt`.
enum MediaType { video, audio }

/// Describes the state of a media (video or audio) that is shown or played.
///
/// Prefer using a `MediaSession`, which creates these for you with a stable
/// [id] and a measured [timeSpent].
///
/// The Matomo server needs the
/// [Media Analytics](https://plugins.matomo.org/MediaAnalytics) plugin to
/// process this information. Read more about the parameters in the
/// [Media Analytics guide](https://developer.matomo.org/guides/media-analytics/custom-player).
class MediaInfo {
  /// Describes the state of a media.
  ///
  /// Note: Strings filled with whitespace will be considered as (invalid) empty
  /// values. Negative durations are invalid. Both result in [ArgumentError]s.
  factory MediaInfo({
    required String id,
    required MediaType type,
    required String resource,
    String? title,
    String? playerName,
    Duration timeSpent = Duration.zero,
    Duration? length,
    Duration? position,
    Duration? timeToPlay,
    int? width,
    int? height,
    bool? fullscreen,
    List<int> segments = const [],
  }) {
    assertStringIsFilled(value: id, name: 'id');
    assertStringIsFilled(value: resource, name: 'resource');
    assertStringIsFilled(value: title, name: 'title');
    assertStringIsFilled(value: playerName, name: 'playerName');
    assertDurationNotNegative(value: timeSpent, name: 'timeSpent');
    assertDurationNotNegative(value: length, name: 'length');
    assertDurationNotNegative(value: position, name: 'position');
    assertDurationNotNegative(value: timeToPlay, name: 'timeToPlay');

    return MediaInfo._(
      id: id,
      type: type,
      resource: resource,
      title: title,
      playerName: playerName,
      timeSpent: timeSpent,
      length: length,
      position: position,
      timeToPlay: timeToPlay,
      width: width,
      height: height,
      fullscreen: fullscreen,
      segments: segments,
    );
  }

  const MediaInfo._({
    required this.id,
    required this.type,
    required this.resource,
    required this.timeSpent,
    required this.segments,
    this.title,
    this.playerName,
    this.length,
    this.position,
    this.timeToPlay,
    this.width,
    this.height,
    this.fullscreen,
  });

  /// Identifies one playback of a media.
  ///
  /// Has to stay the same while the same media is playing and has to change
  /// when another media is played.
  ///
  /// Corresponds with `ma_id`.
  final String id;

  /// Corresponds with `ma_mt`.
  final MediaType type;

  /// The URL of the media.
  ///
  /// Corresponds with `ma_re`.
  final String resource;

  /// The name of the media.
  ///
  /// Corresponds with `ma_ti`.
  final String? title;

  /// The name of the media player.
  ///
  /// Corresponds with `ma_pn`.
  final String? playerName;

  /// The total time the user has spent playing this media, excluding pauses.
  ///
  /// [Duration.zero] tracks an impression: the media was shown, but not played.
  ///
  /// Corresponds with `ma_st`.
  final Duration timeSpent;

  /// The length of the media. Leave it to `null` if unknown, e.g. for a live
  /// stream.
  ///
  /// Corresponds with `ma_le`.
  final Duration? length;

  /// The current position within the media.
  ///
  /// Corresponds with `ma_ps`.
  final Duration? position;

  /// The time between the media being shown and the user starting to play it.
  ///
  /// Corresponds with `ma_ttp`.
  final Duration? timeToPlay;

  /// The width of the player in pixels, only recommended for videos.
  ///
  /// Corresponds with `ma_w`.
  final int? width;

  /// The height of the player in pixels, only recommended for videos.
  ///
  /// Corresponds with `ma_h`.
  final int? height;

  /// Whether the media is shown in fullscreen, only recommended for videos.
  ///
  /// Corresponds with `ma_fs`.
  final bool? fullscreen;

  /// The positions in seconds the user has played, rounded up to the next 5
  /// seconds. A position should only be sent once for the same [id].
  ///
  /// Corresponds with `ma_se`.
  final List<int> segments;

  /// Converts this object to a map.
  ///
  /// A zero [length] is omitted in the map.
  Map<String, String> toMap() {
    final maLe = length?.inSeconds ?? 0;

    return {
      'ma_id': id,
      'ma_mt': type.name,
      'ma_re': resource,
      if (title case final title?) 'ma_ti': title,
      if (playerName case final playerName?) 'ma_pn': playerName,
      'ma_st': timeSpent.inSeconds.toString(),
      if (maLe > 0) 'ma_le': maLe.toString(),
      if (position case final position?) 'ma_ps': position.inSeconds.toString(),
      if (timeToPlay case final timeToPlay?)
        'ma_ttp': timeToPlay.inSeconds.toString(),
      if (width case final width?) 'ma_w': width.toString(),
      if (height case final height?) 'ma_h': height.toString(),
      if (fullscreen case final fullscreen?) 'ma_fs': fullscreen ? '1' : '0',
      if (segments.isNotEmpty) 'ma_se': segments.join(','),
    };
  }
}

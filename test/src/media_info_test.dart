import 'package:flutter_test/flutter_test.dart';
import 'package:matomo_tracker/src/media_info.dart';

import '../ressources/mock/data.dart';

void main() {
  MediaInfo create({
    String id = matomoMediaId,
    String resource = matomoMediaResource,
    String? title,
    String? playerName,
    Duration timeSpent = Duration.zero,
    Duration? length,
    Duration? position,
    Duration? timeToPlay,
    bool? fullscreen,
  }) =>
      MediaInfo(
        id: id,
        type: MediaType.video,
        resource: resource,
        title: title,
        playerName: playerName,
        timeSpent: timeSpent,
        length: length,
        position: position,
        timeToPlay: timeToPlay,
        fullscreen: fullscreen,
      );

  group('MediaInfo', () {
    group('toMap', () {
      test('should only have the required properties by default', () {
        expect(create().toMap(), wantedMediaMap);
      });

      test('should have all properties', () {
        final mediaInfo = MediaInfo(
          id: matomoMediaId,
          type: MediaType.audio,
          resource: matomoMediaResource,
          title: matomoMediaTitle,
          playerName: matomoMediaPlayerName,
          timeSpent: const Duration(seconds: 12, milliseconds: 900),
          length: const Duration(seconds: 90),
          position: const Duration(seconds: 34),
          timeToPlay: const Duration(seconds: 3),
          width: 640,
          height: 360,
          fullscreen: true,
          segments: const [5, 10, 35],
        );

        expect(mediaInfo.toMap(), wantedMediaMapFull);
      });

      test('should omit a zero length', () {
        expect(create(length: Duration.zero).toMap(), wantedMediaMap);
      });

      test('should have ma_fs if not in fullscreen', () {
        expect(create(fullscreen: false).toMap()['ma_fs'], '0');
      });
    });

    final blankStrings = <String, MediaInfo Function(String)>{
      'id': (value) => create(id: value),
      'resource': (value) => create(resource: value),
      'title': (value) => create(title: value),
      'playerName': (value) => create(playerName: value),
    };
    for (final MapEntry(key: name, value: call) in blankStrings.entries) {
      test('should throw an ArgumentError if $name is blank', () {
        expect(() => call(''), throwsArgumentError);
        expect(() => call(' '), throwsArgumentError);
      });
    }

    final negativeDurations = <String, MediaInfo Function(Duration)>{
      'timeSpent': (value) => create(timeSpent: value),
      'length': (value) => create(length: value),
      'position': (value) => create(position: value),
      'timeToPlay': (value) => create(timeToPlay: value),
    };
    for (final MapEntry(key: name, value: call) in negativeDurations.entries) {
      test('should throw an ArgumentError if $name is negative', () {
        expect(() => call(const Duration(seconds: -1)), throwsArgumentError);
      });
    }
  });
}

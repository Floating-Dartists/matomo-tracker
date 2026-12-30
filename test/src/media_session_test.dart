import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matomo_tracker/matomo_tracker.dart';

import '../ressources/mock/data.dart';
import '../ressources/utils/get_initialized_mamoto_tracker.dart';
import '../ressources/utils/matomo_tracker_setup.dart';

void main() {
  late DateTime now;
  late MatomoTracker tracker;

  setUp(() async {
    matomoTrackerSetup();
    now = DateTime(2022);
    tracker = await getInitializedMatomoTracker();
  });

  tearDown(() => tracker.dispose());

  void elapse(int seconds) => now = now.add(Duration(seconds: seconds));

  MediaSession createSession({String? path, Map<String, String>? dimensions}) =>
      MediaSession(
        type: MediaType.video,
        resource: matomoMediaResource,
        title: matomoMediaTitle,
        playerName: matomoMediaPlayerName,
        path: path,
        dimensions: dimensions,
        tracker: tracker,
        createStopwatch: Clock(() => now).stopwatch,
      );

  /// Plays [seconds] seconds with a position update every second.
  void watch(MediaSession session, int seconds, {int from = 0}) {
    session.play();
    for (var i = 1; i <= seconds; i++) {
      elapse(1);
      session.update(position: Duration(seconds: from + i));
    }
  }

  List<String?> sent(String key) => [for (final a in tracker.queue) a[key]];

  group('MediaSession', () {
    test('should throw if the tracker is not initialized', () {
      expect(
        () => MediaSession(
          type: MediaType.video,
          resource: matomoMediaResource,
          tracker: MatomoTracker(),
        ),
        throwsA(isA<UninitializedMatomoInstanceException>()),
      );
    });

    test('should track the impression', () {
      final session =
          createSession(path: '/movie', dimensions: {'dimension1': 'value'});

      final action = tracker.queue.single;
      expect(action['ma_id'], session.id);
      expect(action['ma_mt'], 'video');
      expect(action['ma_re'], matomoMediaResource);
      expect(action['ma_ti'], matomoMediaTitle);
      expect(action['ma_pn'], matomoMediaPlayerName);
      expect(action['ma_st'], '0');
      expect(action['url'], endsWith('/movie'));
      expect(action['dimension1'], 'value');
      expect(action, isNot(contains('ma_ttp')));
    });

    test('should use its id as pvId if there is no page view', () {
      final session = createSession();
      // A later page view does not change the session.
      tracker.trackPageViewWithName(actionName: 'other', path: '/other');
      watch(session, 1);

      expect(session.id, hasLength(6));
      expect(tracker.queue.first['pv_id'], session.id);
      expect(tracker.queue.last['pv_id'], session.id);
    });

    test('should send the title, referrer and a pvId from the contentId', () {
      MediaSession create() => MediaSession(
            type: MediaType.video,
            resource: matomoMediaResource,
            title: matomoMediaTitle,
            contentId: '42',
            referrer: matomoReferrer,
            tracker: tracker,
          );
      final a = create();
      final b = create();

      expect(a.pvId, hasLength(6));
      expect(b.pvId, a.pvId);
      // A replay is still a new playback.
      expect(b.id, isNot(a.id));
      expect(tracker.queue.last['pv_id'], a.pvId);
      expect(tracker.queue.last['action_name'], matomoMediaTitle);
      expect(tracker.queue.last['urlref'], matomoReferrer);

      tracker.trackPageViewWithName(actionName: 'movie', pvId: matomoPvId);
      expect(create().pvId, matomoPvId);
    });

    test('should stay on the page it was created on', () {
      tracker.trackPageViewWithName(
        actionName: 'movie',
        pvId: matomoPvId,
        path: '/movie',
      );
      final session = createSession();
      tracker.trackPageViewWithName(actionName: 'other', path: '/other');
      watch(session, 1);

      expect(tracker.queue.last['ma_st'], '1');
      expect(tracker.queue.last['pv_id'], matomoPvId);
      expect(tracker.queue.last['url'], endsWith('/movie'));
    });

    test('should track after 1 second, then every 10 played seconds', () {
      watch(createSession(), 25);

      expect(sent('ma_st'), ['0', '1', '11', '21']);
      expect(sent('ma_ps'), [null, '1', '11', '21']);
      expect(sent('ma_id').toSet(), hasLength(1));
    });

    test('should not count nor track while paused', () {
      final session = createSession();
      watch(session, 5);
      session.pause();
      elapse(60);
      session.update(position: const Duration(seconds: 5));
      session.pause();
      expect(sent('ma_st'), ['0', '1', '5']);

      watch(session, 3, from: 5);
      session.pause();
      expect(sent('ma_st').last, '8');
    });

    test('should not count while seeking', () {
      final session = createSession();
      watch(session, 2);
      session.seekStart();
      elapse(30);
      session.play();
      elapse(30);
      session.seekFinish();
      elapse(3);
      session.pause();

      expect(sent('ma_st').last, '5');
    });

    test('should stay paused after seeking while paused', () {
      final session = createSession();
      watch(session, 2);
      session.pause();
      session.seekStart();
      session.seekFinish();
      elapse(30);
      session.pause();

      expect(sent('ma_st').last, '2');
    });

    test('should keep the time until the first play', () {
      final session = createSession();
      elapse(4);
      watch(session, 2);
      session.pause();
      elapse(30);
      watch(session, 2);
      session.pause();

      expect(sent('ma_ttp'), [null, '4', '4', '4']);
    });

    test('should send each segment only once', () {
      final session = createSession();
      watch(session, 12);
      session.pause();
      // The user goes back to the start.
      watch(session, 12);
      session.pause();

      final segments = sent('ma_se').nonNulls.join(',').split(',');
      expect(segments, ['5', '10', '15']);
    });

    test('should finish at the full length and ignore later calls', () {
      final session = createSession();
      session.update(length: const Duration(seconds: 90));
      watch(session, 5, from: 84);
      session.finish();

      final last = tracker.queue.last;
      expect(last['ma_st'], '5');
      expect(last['ma_ps'], '90');
      expect(last['ma_le'], '90');

      final count = tracker.queue.length;
      watch(session, 20);
      session.pause();
      session.finish();
      expect(tracker.queue, hasLength(count));
    });

    test('should send the player state', () {
      final session = createSession();
      session.update(width: 640, height: 360, fullscreen: true);
      watch(session, 1);

      final last = tracker.queue.last;
      expect(last['ma_w'], '640');
      expect(last['ma_h'], '360');
      expect(last['ma_fs'], '1');
    });

    test('should accept negative values from the player', () {
      final session = createSession()..play();
      elapse(1);
      session.update(
        position: const Duration(seconds: -1),
        length: const Duration(seconds: -1),
      );

      expect(tracker.queue.last['ma_ps'], '0');
      expect(tracker.queue.last, isNot(contains('ma_le')));
    });

    test('should continue a playback after another media was played', () {
      final a = createSession();
      watch(a, 40);
      a.pause();

      final b = createSession();
      watch(b, 20);
      b.pause();

      watch(a, 5, from: 40);
      a.pause();

      expect(b.id, isNot(a.id));
      expect(tracker.queue.last['ma_id'], a.id);
      expect(tracker.queue.last['ma_st'], '45');
      expect(tracker.queue.last['ma_ps'], '45');
      expect(
        tracker.queue.lastWhere((action) => action['ma_id'] == b.id)['ma_st'],
        '20',
      );
    });

    group('when the player is closed and another media is finished', () {
      MediaSession finishAnother() {
        final b = createSession();
        watch(b, 20);
        return b..finish();
      }

      test('should merge into one playback if the session was kept', () {
        final a = createSession();
        watch(a, 30);
        a.pause();
        final b = finishAnother();
        elapse(600);
        watch(a, 15, from: 30);
        a.finish();

        final ofA = tracker.queue.where((action) => action['ma_id'] != b.id);
        expect(ofA.map((action) => action['ma_id']).toSet(), {a.id});
        expect(ofA.where((action) => action['ma_st'] == '0'), hasLength(1));
        expect(ofA.last['ma_st'], '45');
      });

      test('should be a second playback if a new session is created', () {
        final a = createSession();
        watch(a, 30);
        a.pause();
        finishAnother();
        final resumed = createSession();
        watch(resumed, 15, from: 30);
        resumed.finish();

        expect(resumed.id, isNot(a.id));
        expect(tracker.queue.last['ma_st'], '15');
        expect(tracker.queue.last['ma_ps'], '45');
      });
    });

    test('should not track while opted out', () async {
      await tracker.setOptOut(optOut: true);
      watch(createSession(), 20);

      expect(tracker.queue, isEmpty);
    });
  });
}

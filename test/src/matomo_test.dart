import 'package:flutter_test/flutter_test.dart';
import 'package:matomo_tracker/src/content.dart';
import 'package:matomo_tracker/src/dispatch_settings.dart';
import 'package:matomo_tracker/src/event_info.dart';
import 'package:matomo_tracker/src/exceptions.dart';
import 'package:matomo_tracker/src/matomo.dart';
import 'package:matomo_tracker/src/media_info.dart';
import 'package:mocktail/mocktail.dart';

import '../ressources/mock/data.dart';
import '../ressources/mock/mock.dart';
import '../ressources/utils/get_initialized_mamoto_tracker.dart';
import '../ressources/utils/matomo_tracker_initialization.dart';
import '../ressources/utils/matomo_tracker_setup.dart';
import '../ressources/utils/matomo_tracker_tracking.dart';
import '../ressources/utils/mock_platform_info.dart';
import '../ressources/utils/uninitialized_test_util.dart';

void main() {
  setUp(matomoTrackerSetup);

  // this test should be the first one to launch, because once the MatomoTracker
  // is initialized, it will not be possible reinitialize it
  test(
    'it should throw ArgumentError if we initialize with wrong visitorId',
    () async {
      await expectLater(
        () => getInitializedMatomoTracker(
          visitorId: matomoTrackerWrongVisitorId,
        ),
        throwsArgumentError,
      );
    },
  );

  group('initialize', () {
    // We need to setup matomo tracker mock on each tests because we clear some
    // of the mocks used in the matomo tracker
    setUp(matomoTrackerSetup);

    tearDown(() {
      // We reset shared preferences to avoid side effects between tests
      reset(mockLocalStorage);
    });

    testInitialization(
      'it should be able to initialize',
      [
        (tracker, _) => expect(tracker.url, matomoTrackerUrl),
        (tracker, _) => expect(tracker.siteId, matomoTrackerSiteId),
        (tracker, _) => expect(tracker.initialized, true),
        (tracker, _) => expect(tracker.dequeueTimer.isActive, true),
        (tracker, _) => expect(tracker.pingTimer?.isActive, true),
      ],
    );

    testInitialization(
      'it should be able to get add a given contentBaseUrl',
      [
        (tracker, _) =>
            expect(tracker.contentBase, matomoTrackerContentBaseUrl),
      ],
      contentBaseUrl: matomoTrackerContentBaseUrl,
    );

    testInitialization(
      'it should be able to set tokenAuth',
      [(tracker, _) => expect(tracker.authToken, matomoTrackerTokenAuth)],
      tokenAuth: matomoTrackerTokenAuth,
    );
  });

  group('OptOut', () {
    test('it should be able to set opt out', () async {
      final matomoTracker = await getInitializedMatomoTracker();
      await matomoTracker.setOptOut(optOut: true);

      verify(() => mockLocalStorage.setOptOut(optOut: true));
      expect(matomoTracker.optOut, true);
    });

    test('it should drop queued actions and record nothing while opted out',
        () async {
      final matomoTracker = await getInitializedMatomoTracker();
      matomoTracker.trackDimensions(dimensions: matomoTrackerDimensions);
      expect(matomoTracker.queue, isNotEmpty);

      await matomoTracker.setOptOut(optOut: true);
      matomoTracker.trackDimensions(dimensions: matomoTrackerDimensions);
      expect(matomoTracker.queue, isEmpty);

      await matomoTracker.setOptOut(optOut: false);
      matomoTracker.trackDimensions(dimensions: matomoTrackerDimensions);
      expect(matomoTracker.queue, hasLength(1));
    });

    test('it should drop restored actions if opted out at initialization',
        () async {
      when(mockLocalStorage.getOptOut).thenAnswer((_) async => true);
      when(mockLocalStorage.loadActions)
          .thenAnswer((_) async => '[{"action_name":"stored"}]');
      when(() => mockLocalStorage.storeActions(any())).thenAnswer((_) async {});
      final matomoTracker = MatomoTracker();
      await matomoTracker.initialize(
        siteId: matomoTrackerSiteId,
        url: matomoTrackerUrl,
        localStorage: mockLocalStorage,
        packageInfo: mockPackageInfo,
        dispatchSettings: const DispatchSettings.persistent(
          onLoad: DispatchSettings.takeAll,
        ),
      );

      expect(matomoTracker.queue, isEmpty);
      matomoTracker.trackDimensions(dimensions: matomoTrackerDimensions);
      expect(matomoTracker.queue, isEmpty);
    });

    test('it should be able to get optOut from local db', () async {
      final matomoTracker = await getInitializedMatomoTracker();
      matomoTracker.optOut;

      verify(mockLocalStorage.getOptOut);
    });
  });

  group('lifecycle', () {
    test('it should be able to dispose', () async {
      final matomoTracker = await getInitializedMatomoTracker();
      matomoTracker.dispose();

      expect(matomoTracker.dequeueTimer.isActive, false);
      expect(matomoTracker.pingTimer?.isActive, false);
    });

    test('it should be able to pause', () async {
      final matomoTracker = await getInitializedMatomoTracker();
      matomoTracker.pause();

      expect(matomoTracker.dequeueTimer.isActive, false);
      expect(matomoTracker.pingTimer?.isActive, false);
    });

    test('it should be able to resume', () async {
      final matomoTracker = await getInitializedMatomoTracker();
      matomoTracker
        ..pause()
        ..resume();
      expect(matomoTracker.dequeueTimer.isActive, true);
      expect(matomoTracker.pingTimer?.isActive, true);
    });

    test('it should be able to clear localData', () async {
      final matomoTracker = await getInitializedMatomoTracker();
      matomoTracker.clear();

      verify(mockLocalStorage.clear);
    });
  });

  test('it should be able to dispatchActions', () async {
    final matomoTracker = await getInitializedMatomoTracker();
    final queueLength = matomoTracker.queue.length;

    matomoTracker.trackDimensions(dimensions: matomoTrackerDimensions);
    expect(matomoTracker.queue.length, queueLength + 1);
    await matomoTracker.dispatchActions();
    expect(matomoTracker.queue.length, 0);
  });

  test('it should be able to dropActions', () async {
    final matomoTracker = await getInitializedMatomoTracker();
    final queueLength = matomoTracker.queue.length;

    matomoTracker.trackDimensions(dimensions: matomoTrackerDimensions);
    expect(matomoTracker.queue.length, queueLength + 1);
    matomoTracker.dropActions();
    expect(matomoTracker.queue.length, 0);
  });

  group('tracking', () {
    testTracking(
      'it should be able to trackPageView',
      (tracker) {
        when(() => mockBuildContext.widget).thenReturn(matomoTrackerMockWidget);

        tracker.trackPageView(context: mockBuildContext);
      },
    );

    group('trackPageViewWithName', () {
      uninitializedTest(
        (tracker) async {
          tracker.trackPageViewWithName(
            actionName: matomoTrackerMockWidget.toStringShort(),
          );
        },
      );

      testTracking('it should be able to trackPageViewWithName', (tracker) {
        tracker.trackPageViewWithName(
          actionName: matomoTrackerMockWidget.toStringShort(),
        );
      });

      test(
        'should throw ArgumentError if currentPvId lenght != 6 ',
        () async {
          final matomoTracker = await getInitializedMatomoTracker();

          await expectLater(
            () => matomoTracker.trackPageViewWithName(
              actionName: matomoTrackerMockWidget.toStringShort(),
              pvId: '',
            ),
            throwsArgumentError,
          );
        },
      );
    });

    testTracking('it should be able to trackGoal', (tracker) async {
      tracker.trackGoal(
        id: matomoTrackerGoalId,
      );
    });

    testTracking('it should be able to trackEvent', (tracker) async {
      tracker.trackEvent(
        eventInfo: EventInfo(
          category: matomoTrackerEventCategory,
          action: matomoTrackerAction,
        ),
      );
    });

    testTracking('it should be able to trackContentImpression',
        (tracker) async {
      tracker.trackContentImpression(
        content: Content(
          name: matomoContentName,
        ),
      );
    });

    testTracking('it should be able to trackContentInteraction',
        (tracker) async {
      tracker.trackContentInteraction(
        content: Content(
          name: matomoContentName,
        ),
        interaction: matomoContentInteraction,
      );
    });

    group('trackMedia', () {
      final mediaInfo = MediaInfo(
        id: matomoMediaId,
        type: MediaType.video,
        resource: matomoMediaResource,
      );

      uninitializedTest((t) async => t.trackMedia(mediaInfo: mediaInfo));

      testTracking(
        'it should be able to trackMedia',
        (tracker) => tracker.trackMedia(mediaInfo: mediaInfo),
        extraExpectations: (tracker) {
          final action = tracker.queue.last;
          for (final MapEntry(:key, :value) in wantedMediaMap.entries) {
            expect(action, containsPair(key, value));
          }
        },
      );

      test('it should generate a stable pvId without a page view', () async {
        final tracker = await getInitializedMatomoTracker();
        tracker
          ..trackMedia(mediaInfo: mediaInfo)
          ..trackMedia(mediaInfo: mediaInfo);

        expect(tracker.queue.first['pv_id'], hasLength(6));
        expect(tracker.queue.last['pv_id'], tracker.queue.first['pv_id']);
      });

      test('it should attach the last page view', () async {
        final tracker = await getInitializedMatomoTracker();
        tracker.trackPageViewWithName(
          actionName: matomoActionName,
          pvId: matomoPvId,
          path: matomoActionPath,
        );
        tracker.trackMedia(mediaInfo: mediaInfo);

        expect(tracker.queue.last['pv_id'], matomoPvId);
        expect(tracker.queue.last['url'], tracker.queue.first['url']);
      });

      test('it should reject invalid dimensions', () async {
        final tracker = await getInitializedMatomoTracker();

        expect(
          () => tracker.trackMedia(
            mediaInfo: mediaInfo,
            dimensions: {'invalid': 'value'},
          ),
          throwsArgumentError,
        );
      });
    });

    testTracking('it should be able to trackDimensions', (tracker) async {
      tracker.trackDimensions(
        dimensions: matomoTrackerDimensions,
      );
    });

    testTracking('it should be able to trackSearch', (tracker) async {
      tracker.trackSearch(
        searchKeyword: matomoTrackerSearchKeyword,
      );
    });

    testTracking('it should be able to trackCartUpdate', (tracker) async {
      tracker.trackCartUpdate();
    });

    testTracking('it should be able to trackOrder', (tracker) async {
      tracker.trackOrder(id: '', revenue: 0);
    });

    testTracking('it should be able to trackOutlink', (tracker) async {
      tracker.trackOutlink(link: '');
    });

    test('it should be able to handle new_visit', () async {
      final matomoTracker = await getInitializedMatomoTracker();

      matomoTracker.trackDimensions(dimensions: matomoTrackerDimensions);
      expect(matomoTracker.queue.first['new_visit'], '1');
      matomoTracker.trackDimensions(dimensions: matomoTrackerDimensions);
      expect(matomoTracker.queue.last.containsKey('new_visit'), false);
    });
  });

  group('setVisitorUserId', () {
    uninitializedTest((tracker) async => tracker.setVisitorUserId(uid));

    test('it should be able to set visitor userId', () async {
      final matomoTracker = await getInitializedMatomoTracker();
      matomoTracker.setVisitorUserId(uid);

      expect(matomoTracker.visitor.uid, uid);
    });
  });

  group('userAgent', () {
    setUpAll(() {
      // Web
      when(() => mockDeviceInfoPlugin.webBrowserInfo)
          .thenAnswer((_) => Future.value(mockWebBrowserInfo));
      when(() => mockWebBrowserInfo.userAgent).thenReturn(webBrowserUserAgent);

      // Android
      when(() => mockDeviceInfoPlugin.androidInfo)
          .thenAnswer((_) => Future.value(mockAndroidDeviceInfo));
      when(() => mockAndroidDeviceInfo.version)
          .thenReturn(mockAndroidBuildVersion);
      when(() => mockAndroidBuildVersion.release).thenReturn(androidRelease);
      when(() => mockAndroidBuildVersion.sdkInt).thenReturn(androidSdkInt);
      when(() => mockAndroidDeviceInfo.manufacturer)
          .thenReturn(androidManufacturer);
      when(() => mockAndroidDeviceInfo.model).thenReturn(androidModel);

      // iOS
      when(() => mockDeviceInfoPlugin.iosInfo)
          .thenAnswer((_) => Future.value(mockIosDeviceInfo));
      when(() => mockIosDeviceInfo.systemName).thenReturn(iosSystemName);
      when(() => mockIosDeviceInfo.systemVersion).thenReturn(iosSystemVersion);
      when(() => mockIosDeviceInfo.model).thenReturn(iosModel);
      when(() => mockIosDeviceInfo.utsname).thenReturn(mockIosUtsname);
      when(() => mockIosUtsname.machine).thenReturn(iosMachine);

      // Windows
      when(() => mockDeviceInfoPlugin.windowsInfo)
          .thenAnswer((_) => Future.value(mockWindowsDeviceInfo));
      when(() => mockWindowsDeviceInfo.releaseId).thenReturn(windowsReleaseId);
      when(() => mockWindowsDeviceInfo.buildNumber)
          .thenReturn(windowsBuildNumber);

      // MacOS
      when(() => mockDeviceInfoPlugin.macOsInfo)
          .thenAnswer((_) => Future.value(mockMacOsDeviceInfo));
      when(() => mockMacOsDeviceInfo.model).thenReturn(macOsModel);
      when(() => mockMacOsDeviceInfo.kernelVersion)
          .thenReturn(macOsKernelVersion);
      when(() => mockMacOsDeviceInfo.osRelease).thenReturn(macOsRelease);

      // Linux
      when(() => mockDeviceInfoPlugin.linuxInfo)
          .thenAnswer((_) => Future.value(mockLinuxDeviceInfo));
      when(() => mockLinuxDeviceInfo.prettyName).thenReturn(linuxPrettyName);
    });

    tearDown(() {
      reset(mockPlatformInfo);
    });

    test('it should be able to get userAgent for web platform', () async {
      setUpPlatformInfo(isWeb: true);

      final matomoTracker = await getInitializedMatomoTracker(
        platformInfo: mockPlatformInfo,
      );

      final userAgent = await matomoTracker.getUserAgent(
        deviceInfoPlugin: mockDeviceInfoPlugin,
      );

      expect(userAgent, webBrowserUserAgent);
    });

    test('it should be able to get userAgent for android platform', () async {
      setUpPlatformInfo(isAndroid: true);

      final matomoTracker = await getInitializedMatomoTracker(
        platformInfo: mockPlatformInfo,
      );

      final userAgent = await matomoTracker.getUserAgent(
        deviceInfoPlugin: mockDeviceInfoPlugin,
      );

      expect(
        userAgent,
        'Android $androidRelease (SDK $androidSdkInt), $androidManufacturer $androidModel',
      );
    });

    test('it should be able to get userAgent for iOS platform', () async {
      setUpPlatformInfo(isIOS: true);

      final matomoTracker = await getInitializedMatomoTracker(
        platformInfo: mockPlatformInfo,
      );

      final userAgent = await matomoTracker.getUserAgent(
        deviceInfoPlugin: mockDeviceInfoPlugin,
      );

      expect(
        userAgent,
        '$iosSystemName $iosSystemVersion, $iosModel $iosMachine',
      );
    });

    test('it should be able to get userAgent for Windows platform', () async {
      setUpPlatformInfo(isWindows: true);

      final matomoTracker = await getInitializedMatomoTracker(
        platformInfo: mockPlatformInfo,
      );

      final userAgent = await matomoTracker.getUserAgent(
        deviceInfoPlugin: mockDeviceInfoPlugin,
      );

      expect(
        userAgent,
        'Windows $windowsReleaseId.$windowsBuildNumber',
      );
    });

    test('it should be able to get userAgent for MacOs platform', () async {
      setUpPlatformInfo(isMacOS: true);

      final matomoTracker = await getInitializedMatomoTracker(
        platformInfo: mockPlatformInfo,
      );

      final userAgent = await matomoTracker.getUserAgent(
        deviceInfoPlugin: mockDeviceInfoPlugin,
      );

      expect(
        userAgent,
        '$macOsModel, $macOsKernelVersion, $macOsRelease',
      );
    });

    test('it should be able to get userAgent for Linux platform', () async {
      setUpPlatformInfo(isLinux: true);

      final matomoTracker = await getInitializedMatomoTracker(
        platformInfo: mockPlatformInfo,
      );

      final userAgent = await matomoTracker.getUserAgent(
        deviceInfoPlugin: mockDeviceInfoPlugin,
      );

      expect(
        userAgent,
        linuxPrettyName,
      );
    });
  });

  group('validateDimension', () {
    final tracker = MatomoTracker();

    test('should not do anything if dimensions is null', () {
      tracker.validateDimension(null);
    });

    test('should not do anything if dimension keys are valid', () {
      const dimensions = <String, String>{
        "dimension1": "value1",
        "dimension2": "value2",
      };

      tracker.validateDimension(dimensions);
    });

    test(
      'should throw an ArgumentError if one of the keys does not start with "dimension"',
      () {
        const dimensions = <String, String>{
          "dimension1": "value1",
          "dim2": "value2",
        };

        expect(
          () => tracker.validateDimension(dimensions),
          throwsArgumentError,
        );
      },
    );

    test(
      'should throw an ArgumentError if one of the keys index is invalid',
      () {
        const dimension = <String, String>{
          "dimension1": "value1",
          "dimension0": "value2",
        };

        expect(
          () => tracker.validateDimension(dimension),
          throwsArgumentError,
        );
      },
    );
  });

  group('last page view', () {
    test('should throw if not initialized', () {
      expect(
        () => MatomoTracker().lastPvId,
        throwsA(isA<UninitializedMatomoInstanceException>()),
      );
      expect(
        () => MatomoTracker().lastPath,
        throwsA(isA<UninitializedMatomoInstanceException>()),
      );
    });

    test('should be null without a page view, then the last one', () async {
      final tracker = await getInitializedMatomoTracker();
      expect(tracker.lastPvId, isNull);
      expect(tracker.lastPath, isNull);

      tracker.trackPageViewWithName(
        actionName: matomoActionName,
        pvId: matomoPvId,
        path: matomoActionPath,
      );
      expect(tracker.lastPvId, matomoPvId);
      expect(tracker.lastPath, matomoActionPath);
    });
  });

  group('url getter', () {
    test('should throw if not initialized', () {
      expect(
        () => MatomoTracker().url,
        throwsA(isA<UninitializedMatomoInstanceException>()),
      );
    });
  });

  group('setUrl', () {
    test('should throw if not initialized', () {
      expect(
        () => MatomoTracker().setUrl(''),
        throwsA(isA<UninitializedMatomoInstanceException>()),
      );
    });

    test('should set the new url and dispatcher', () async {
      const newUrl = 'https://test.com';
      final tracker = await getInitializedMatomoTracker();

      tracker.setUrl(newUrl);

      expect(tracker.url, newUrl);
      expect(tracker.dispatcher.baseUri.toString(), newUrl);
    });
  });

  group('uninitialized', () {
    final event = EventInfo(
      category: matomoTrackerEventCategory,
      action: matomoTrackerAction,
    );
    final content = Content(name: matomoContentName);
    final calls = <String, TrackerCallback>{
      'trackPageView': (t) async => t.trackPageView(context: mockBuildContext),
      'trackEvent': (t) async => t.trackEvent(eventInfo: event),
      'trackDimensions': (t) async =>
          t.trackDimensions(dimensions: matomoTrackerDimensions),
      'trackSearch': (t) async => t.trackSearch(searchKeyword: 'keyword'),
      'trackContentImpression': (t) async =>
          t.trackContentImpression(content: content),
      'trackContentInteraction': (t) async => t.trackContentInteraction(
            content: content,
            interaction: matomoContentInteraction,
          ),
    };
    for (final MapEntry(key: name, value: call) in calls.entries) {
      group(name, () => uninitializedTest(call));
    }
  });
}

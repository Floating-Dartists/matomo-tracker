# Matomo Tracker

<p align="center">
  <a href="https://github.com/Floating-Dartists" target="_blank">
    <img src="https://raw.githubusercontent.com/Floating-Dartists/fd_template/main/assets/Transparent-light.png" alt="Floating Dartists" width="600">
  </a>
</p>

[![Pub Version (including pre-releases)](https://img.shields.io/pub/v/matomo_tracker?include_prereleases)](https://pub.dev/packages/matomo_tracker)
[![Matomo Integrations](https://img.shields.io/badge/featured%20on-Matomo-blue)](https://matomo.org/integrate/)
[![GitHub license](https://img.shields.io/github/license/Floating-Dartists/matomo-tracker)](https://github.com/Floating-Dartists/matomo-tracker/blob/main/LICENSE)
[![Coverage Status](https://coveralls.io/repos/github/Floating-Dartists/matomo-tracker/badge.svg?branch=main)](https://coveralls.io/github/Floating-Dartists/matomo-tracker?branch=main)

Forked from the package [matomo](https://pub.dev/packages/matomo) by [poitch](https://github.com/poitch).

A fully cross-platform wrap of the Matomo tracking client for Flutter, using the [Matomo Tracking API](https://developer.matomo.org/api-reference/tracking-api).

# Summary

- [Documentation](#documentation)
  - [Supported Matomo Versions](#supported-matomo-versions)
  - [Getting Started](#getting-started)
  - [Using userId](#using-userid)
  - [Opting Out](#opting-out)
  - [Using Dimensions](#using-dimensions)
  - [Media Tracking](#media-tracking)
  - [Cookieless Tracking](#cookieless-tracking)
  - [Dispatching](#dispatching)
- [Migration Guide](#migration-guide)
    - [v6.0.0](#v600)
    - [v5.0.0](#v500)
    - [v4.0.0](#v400)
    - [v3.0.0](#v300)
- [Contributors](#contributors)

# Documentation

## Supported Matomo Versions

This package (matomo_tracker v5.0.0) currently supports Matomo 4.X up to Matomo 5.X.

## Getting Started

As early as possible in your application, you need to configure the Matomo Tracker to pass the URL endpoint of your instance and your Site ID.

```dart
await MatomoTracker.instance.initialize(
    siteId: siteId,
    url: 'https://example.com/matomo.php',
);
```

If you need to use your own Visitor ID, you can pass it at the initialization of MatomoTracker as is:

```dart
await MatomoTracker.instance.initialize(
    siteId: siteId,
    url: 'https://example.com/matomo.php',
    visitorId: '2589631479517535',
);
```
Note that this Visitor ID should not be confused with the User ID which is explained below!

## Navigator Observers

The package provides you with two ways to track views:

### `MatomoGlobalObserver`

To track views globally, you can add the `MatomoGlobalObserver` to your `navigatorObservers`:

```dart
MaterialApp(
    // ...
    navigatorObservers: [
        MatomoGlobalObserver(),
    ],
);
```

And your views will be tracked automatically for each route change.

### `TraceableClientMixin` & `TraceableWidget`

Those are used if you want to only track some specific widgets. First, you will have to add `matomoLocalObserver` to your `navigatorObservers`:

```dart
MaterialApp(
    // ...
    navigatorObservers: [
        matomoLocalObserver,
    ],
);
```

To track views on a `StatefulWidget` simply add `TraceableClientMixin` on your `State`:

```dart
class MyHomePage extends StatefulWidget {
  const MyHomePage({Key key, this.title}) : super(key: key);

  final String title;

  @override
  _MyHomePageState createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> with TraceableClientMixin {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
      ),
      body: Center(
        child: Text('Hello World!'),
      ),
    );
  }

  @override
  String get actionName => 'Created HomePage'; // optional

  @override
  String get path => '/home'; // optional
}
```

If you are in a `StatelessWidget` you can use the `TraceableWidget` widget:

```dart
class MyHomePage extends StatelessWidget {
  const MyHomePage({Key key, this.title}) : super(key: key);

  final String title;

  @override
  Widget build(BuildContext context) {
    return TraceableWidget(
      actionName: 'Created HomePage', // optional
      path: '/home', // optional
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
        ),
        body: Center(
          child: Text('Hello World!'),
        ),
      ),
    );
  }
}
```

You can also optionally call directly `trackPageView` or `trackPageViewWithName` to track a view.

For tracking goals and, events call `trackGoal` and `trackEvent` respectively.

A value can be passed for events:

```dart
MatomoTracker.instance.trackEvent(
    eventInfo: EventInfo(
        category: 'eventCategory',
        name: 'eventName',
        action: 'eventAction',
        value: 18,
    ),
);
```

## Using userId

If your application uses authentication and you wish to have your visitors including their specific identity to Matomo, you can use the Visitor property userId with any unique identifier from your back-end, by calling the setVisitorUserId() method. Here's an example on how to do it with Firebase:

```dart
  String userId = auth.currentUser?.email ?? auth.currentUser!.uid;
  MatomoTracker.instance.setVisitorUserId(userId);
```

## Opting Out

If you want to offer a way for the user to opt out of analytics, you can use the `setOptOut()` call.

```dart
MatomoTracker.instance.setOptOut(optout: true);
```

## Using Dimensions

If you want to track Visit or Action dimensions you can either use the `trackDimensions` (if 
it's a Visit level dimension) or provide data in the optional dimensions param of `trackEvent`
(if it's an Action level dimension):

```dart
MatomoTracker.instance.trackDimensions({
  'dimension1': '0.0.1'
});
```

```dart
MatomoTracker.instance.trackEvent(
    eventInfo: EventInfo(
        category: "eventCategory",
        action: "eventAction",
        name: "eventName",
        value: 18,
    ),
    dimensions: {'dimension2':'guest-user'}
);
```

You can similarly track dimensions on Screen views with:

```dart
MatomoTracker.instance.trackPageViewWithName(
    actionName: "Settings",
    path: "/settings",
    dimensions: {'dimension1': '0.0.1'}
);
```

The naming of the dimensions is important and explained in more detail in the documentation of [`trackDimensions`](https://pub.dev/documentation/matomo_tracker/latest/matomo_tracker/MatomoTracker/trackDimensions.html).

## Media Tracking

Track how videos and audios are played: impressions, plays, watched time and which parts were watched. It works with any player, since you forward the state of your player to a `MediaSession`.

> **Requirement:** the paid [Media Analytics](https://plugins.matomo.org/MediaAnalytics) plugin must be installed on your Matomo server.

### 1. Create a session

One `MediaSession` stands for one playback of one media. Creating it tracks the impression, so create it when the media is shown, after `MatomoTracker.instance.initialize()` has completed.

```dart
final session = MediaSession(
  type: MediaType.video, // or MediaType.audio
  resource: 'https://example.com/movie.mp4',
  title: 'My Movie',
  playerName: 'video_player',
);
```

### 2. Forward the state of your player

| Call | When |
|---|---|
| `play()` | The media starts or resumes. |
| `pause()` | The media is paused, **or the user leaves it before its end**. |
| `update(...)` | Regularly while playing, at least every 5 seconds. Takes the `position` and `length`, and optionally the `width`, `height` and `fullscreen` state of the player. |
| `seekStart()` / `seekFinish()` | Around seeking or buffering, so this time is not counted as watched. |
| `finish()` | The media was played until its end. |

All of them can be called repeatedly, for instance from a listener. The session measures the watched time and limits the requests: the first one is sent after 1 second of playback, then one every 10 seconds, and one on `pause()` and `finish()`.

For instance with `video_player`:

```dart
void trackPlayer(VideoPlayerController controller, MediaSession session) {
  controller.addListener(() {
    final value = controller.value;
    if (value.isCompleted) {
      session.finish();
      return;
    }
    value.isBuffering ? session.seekStart() : session.seekFinish();
    value.isPlaying ? session.play() : session.pause();
    session.update(position: value.position, length: value.duration);
  });
}
```

Call `session.pause()` when you dispose the player. Do not call `finish()` there, it would report the media as watched until its end.

### 3. Resume a media

If the user opens another media, or closes the player, and comes back later, continue with **the same session**. A new session is a new playback, and counts as a second play. Keep the sessions outside of the player widget so they are not lost when it is closed:

```dart
final sessions = <String, MediaSession>{};

MediaSession sessionFor(String id, String url, String title) =>
    sessions.putIfAbsent(
      id,
      () => MediaSession(
        type: MediaType.video,
        resource: url,
        title: title,
      ),
    );

/// Forgets the session, so that a replay is a new playback.
void onCompleted(String id) => sessions.remove(id)?.finish();
```

Sessions are only kept in memory: after a restart of the app, a resumed media is a new playback.

See [`example/lib/media_page.dart`](https://github.com/Floating-Dartists/matomo-tracker/blob/main/example/lib/media_page.dart) for a complete page which switches between videos.

### Linking the media to a page

You do not have to set anything. A session stays linked to the page it was created on, even if the media keeps playing while the user navigates, e.g. in a mini player:

| | `pvId` | `path` |
|---|---|---|
| You set it | yours (6 characters) | yours, or a full URL like `https://example.com/movies/1` |
| Not set, a page view was tracked | the one of the last page view | the one of the last page view |
| Not set, no page view was tracked | generated from the `contentId`, or the id of the session without one | none, the `contentBaseUrl` is used |

To set them, for instance in a `State` with `TraceableClientMixin`:

```dart
MediaSession createSession() => MediaSession(
      type: MediaType.video,
      resource: 'https://example.com/movie.mp4',
      pvId: pvId,
      path: path,
      contentId: '42', // optional, only used without a pvId and a page view
      referrer: 'https://example.com/home', // optional, a full URL
      dimensions: {'dimension1': 'premium'}, // optional
    );
```

### Do not lose data when the app is closed

The operating system can restrict the network or stop your app while it is in the background. Use a persistent queue so that pending requests are sent on the next launch, see [Dispatching](#dispatching).

### Without a session

`trackMedia` sends a single request, if you want to handle everything yourself. You then have to keep the `id` for the whole playback, measure `timeSpent` without the pauses, and send an update about every 10 seconds:

```dart
void trackProgress() => MatomoTracker.instance.trackMedia(
      mediaInfo: MediaInfo(
        id: 'a1B2c3', // unique per playback
        type: MediaType.video,
        resource: 'https://example.com/movie.mp4',
        title: 'My Movie',
        timeSpent: const Duration(seconds: 20), // total, zero for an impression
        position: const Duration(seconds: 35),
        length: const Duration(seconds: 90),
      ),
    );
```

It takes the same optional `pvId`, `path`, `referrer` and `dimensions` as a session. Without a `pvId` and a page view, the `pvId` is generated from the `id`.

### Good to know

* The watched time is real time: 10 minutes of video played at double speed are 5 minutes.
* For live streams, leave `length` to `null`. A zero or negative `length` from the player is not sent either.
* `MediaSession` does not send play or pause events. Use `trackEvent` with `pvId: session.pvId` if you need them.
* The `title` is also sent as the action name.
* The user is the one of the tracker, see [Using userId](#using-userid).

### Troubleshooting

| Problem | Check |
|---|---|
| No data in the Media reports | Is the Media Analytics plugin active? Are the requests sent? Initialize with `verbosityLevel: Level.all` and look for `ma_id`. Has the user opted out? A `200` response alone does not prove that the server recorded them, check the Visits Log. |
| Only impressions, no plays | Are `play()` **and** `update()` called while the media is playing? Is `seekFinish()` called after `seekStart()`? |
| One playback is counted several times | Is the session created again, e.g. in `build` or when the player is reopened? |
| Every media is reported as completed | Is `finish()` called when the player is closed? Use `pause()`. |
| `UninitializedMatomoInstanceException` | Was the session created before `initialize()` completed? |

## Cookieless Tracking

If you want to use cookieless tracking, you can use the `cookieless` property in the `initialize` method.

```dart
await MatomoTracker.instance.initialize(
    siteId: siteId,
    url: 'https://example.com/matomo.php',
    cookieless: true,
);
```

When using cookieless tracking, the user_id won't be sent or saved locally.

## Dispatching

Actions logged are not send to Matomo immediately, but are queued for a configurable duration (defaulting to 10 seconds) before beeing send in batch. A user could terminate your app while there are still undispatched actions in the queue, which by default would be lost. The queue can be configured to be persistent so that such actions would then be send on the next app launch. See the [`DispatchSettings`](https://pub.dev/documentation/matomo_tracker/latest/matomo_tracker/DispatchSettings-class.html) class for more configuration options.

```dart
await MatomoTracker.instance.initialize(
    siteId: siteId,
    url: 'https://example.com/matomo.php',
    dispatchSettings: const DispatchSettings.persistent(),
);
```

# Migration Guide

## v6.0.0

* `matomoObserver` has been deprecated and will be removed in the next major version. You should now use `matomoLocalObserver`.

### Before

```dart
MaterialApp(
    // ...
    navigatorObservers: [
        matomoObserver,
    ],
);
```

### After

```dart
MaterialApp(
    // ...
    navigatorObservers: [
        matomoLocalObserver,
    ],
);
```

## v5.0.0

* `Session` class and its related properties `firstVisit`, `lastVisit` and `visitCount` have been removed as they were not used since Matomo 4.0.0.
* `LocalStorage` methods `getFirstVisit`, `setFirstVisit`, `getVisitCount` and `setVisitCount` have been removed accordingly.
* `siteId` is now a `String` instead of an `int`

## v4.0.0

* `trackScreen` was renamed to `trackPageView` and `trackScreenWithName` to `trackPageViewWithName`.
* `screenId` and `widgetId` were renamed to `pvId`.
* `userId` was renamed to `uid`.
* `traceName` and `widgetName` were renamed to `actionName`.
* `traceTitle` was renamed to `eventName`.
* `forcedId` property has been removed as it was never used. You should rely on the user ID instead.
* An object of type `EventInfo` has been added, it has the following properties: `category`, `action`, `name` and `value`, use it instead of passing the event name, action and value as separate parameters.
* For `TraceableClientMixin` and `TraceableWidget` to work you will have to add the `matomoObserver` to your `MaterialApp` or `WidgetsApp`:
```dart
MaterialApp(
    // ...
    navigatorObservers: [
        matomoObserver,
    ],
);
```
* `MatomoEvent` has been renamed to `MatomoAction`
* `trackPageView` positional parameter `context` is now a named parameter
* `trackGoal` positional parameter `goalId` is now a named parameter: `id`
* `trackDimensions` positional parameter `dimensions` is now a named parameter
* `trackCartUpdate` positional parameters `trackingOrderItems`, `subTotal`, `taxAmount`, `shippingCost` and `discountAmount` are now named parameters
* `trackOrder` positional parameters `orderId` (now `id`), `trackingOrderItems`, `revenue` (also became a `double`), `subTotal`, `taxAmount`, `shippingCost` and `discountAmount` are now named parameters
* `trackOutlink` positional parameter `link` is now a named required parameter (also changed the type to `String`)

## v3.0.0

Now the `initialize()` method takes a `LocalStorage? localStorage` instead of a `SharedPreferences? prefs` as its parameter to override the persistent data implementation.

By default it will use an implementation of [shared_preferences](https://pub.dev/packages/shared_preferences) with the class `SharedPrefsStorage`, but you can provide your own implementation of `LocalStorage` to use a different package.

### Before

```dart
final myPrefs = await SharedPreferences.getInstance();

await MatomoTracker.instance.initialize(
    siteId: siteId,
    url: 'https://example.com/matomo.php',
    prefs: myPrefs,
);
```

### After

```dart
class MyLocalStorage implements LocalStorage {
    MyLocalStorage();

    // ...
}

final myStorage = MyLocalStorage();

await MatomoTracker.instance.initialize(
    siteId: siteId,
    url: 'https://example.com/matomo.php',
    localStorage: myStorage,
);
```

**Note that if you weren't using a custom instance of `SharedPreferences` before, you don't need to change anything. The default behavior still works.**

```dart
await MatomoTracker.instance.initialize(
    siteId: siteId,
    url: 'https://example.com/matomo.php',
);
```

# Contributors

<!-- readme: contributors -start -->
<table>
<tr>
    <td align="center">
        <a href="https://github.com/TesteurManiak">
            <img src="https://avatars.githubusercontent.com/u/14369698?v=4" width="100;" alt="TesteurManiak"/>
            <br />
            <sub><b>Guillaume Roux</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/EPNW-Eric">
            <img src="https://avatars.githubusercontent.com/u/123490368?v=4" width="100;" alt="EPNW-Eric"/>
            <br />
            <sub><b>Null</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/Pierre-Monier">
            <img src="https://avatars.githubusercontent.com/u/65488471?v=4" width="100;" alt="Pierre-Monier"/>
            <br />
            <sub><b>Pierre Monier</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/poitch">
            <img src="https://avatars.githubusercontent.com/u/80989?v=4" width="100;" alt="poitch"/>
            <br />
            <sub><b>Jêrôme Poichet</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/M123-dev">
            <img src="https://avatars.githubusercontent.com/u/39344769?v=4" width="100;" alt="M123-dev"/>
            <br />
            <sub><b>Marvin Möltgen</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/krille-chan">
            <img src="https://avatars.githubusercontent.com/u/24619905?v=4" width="100;" alt="krille-chan"/>
            <br />
            <sub><b>Krille-chan</b></sub>
        </a>
    </td></tr>
<tr>
    <td align="center">
        <a href="https://github.com/scolnet">
            <img src="https://avatars.githubusercontent.com/u/79212486?v=4" width="100;" alt="scolnet"/>
            <br />
            <sub><b>Scolnet</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/nikitachicherindev">
            <img src="https://avatars.githubusercontent.com/u/260088337?v=4" width="100;" alt="nikitachicherindev"/>
            <br />
            <sub><b>Nikita Chicherin</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/MeixDev">
            <img src="https://avatars.githubusercontent.com/u/14351291?v=4" width="100;" alt="MeixDev"/>
            <br />
            <sub><b>Meï</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/KawachenCofinpro">
            <img src="https://avatars.githubusercontent.com/u/56601057?v=4" width="100;" alt="KawachenCofinpro"/>
            <br />
            <sub><b>Null</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/stefan01">
            <img src="https://avatars.githubusercontent.com/u/1234184?v=4" width="100;" alt="stefan01"/>
            <br />
            <sub><b>Null</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/petcupaula">
            <img src="https://avatars.githubusercontent.com/u/12584735?v=4" width="100;" alt="petcupaula"/>
            <br />
            <sub><b>Paula Petcu</b></sub>
        </a>
    </td></tr>
<tr>
    <td align="center">
        <a href="https://github.com/stefangaller">
            <img src="https://avatars.githubusercontent.com/u/1914504?v=4" width="100;" alt="stefangaller"/>
            <br />
            <sub><b>Stefan Galler</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/luckyrat">
            <img src="https://avatars.githubusercontent.com/u/1211375?v=4" width="100;" alt="luckyrat"/>
            <br />
            <sub><b>Chris Tomlinson</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/CleverUnderDog">
            <img src="https://avatars.githubusercontent.com/u/37074703?v=4" width="100;" alt="CleverUnderDog"/>
            <br />
            <sub><b>Null</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/JohannSchramm">
            <img src="https://avatars.githubusercontent.com/u/43448334?v=4" width="100;" alt="JohannSchramm"/>
            <br />
            <sub><b>Johann Schramm</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/lsaudon">
            <img src="https://avatars.githubusercontent.com/u/25029876?v=4" width="100;" alt="lsaudon"/>
            <br />
            <sub><b>Lsaudon</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/kuhnroyal">
            <img src="https://avatars.githubusercontent.com/u/1260818?v=4" width="100;" alt="kuhnroyal"/>
            <br />
            <sub><b>Peter Leibiger</b></sub>
        </a>
    </td></tr>
<tr>
    <td align="center">
        <a href="https://github.com/zvikarp">
            <img src="https://avatars.githubusercontent.com/u/13397207?v=4" width="100;" alt="zvikarp"/>
            <br />
            <sub><b>Zvi Karp</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/tfreebern2">
            <img src="https://avatars.githubusercontent.com/u/20588863?v=4" width="100;" alt="tfreebern2"/>
            <br />
            <sub><b>Timothy Freebern II</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/Hyla96">
            <img src="https://avatars.githubusercontent.com/u/16517737?v=4" width="100;" alt="Hyla96"/>
            <br />
            <sub><b>Gabriel Costache</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/hpoul">
            <img src="https://avatars.githubusercontent.com/u/313066?v=4" width="100;" alt="hpoul"/>
            <br />
            <sub><b>Herbert Poul</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/jainhitesh9998">
            <img src="https://avatars.githubusercontent.com/u/16622965?v=4" width="100;" alt="jainhitesh9998"/>
            <br />
            <sub><b>Hitesh C</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/JulianBissekkou">
            <img src="https://avatars.githubusercontent.com/u/36447137?v=4" width="100;" alt="JulianBissekkou"/>
            <br />
            <sub><b>Julian Bissekkou</b></sub>
        </a>
    </td></tr>
<tr>
    <td align="center">
        <a href="https://github.com/krozett">
            <img src="https://avatars.githubusercontent.com/u/1661295?v=4" width="100;" alt="krozett"/>
            <br />
            <sub><b>Keith Rozett</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/lukaslihotzki">
            <img src="https://avatars.githubusercontent.com/u/10326063?v=4" width="100;" alt="lukaslihotzki"/>
            <br />
            <sub><b>Lukas Lihotzki</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/skiluk">
            <img src="https://avatars.githubusercontent.com/u/1120578?v=4" width="100;" alt="skiluk"/>
            <br />
            <sub><b>Sean Kiluk</b></sub>
        </a>
    </td>
    <td align="center">
        <a href="https://github.com/svprdga">
            <img src="https://avatars.githubusercontent.com/u/43069276?v=4" width="100;" alt="svprdga"/>
            <br />
            <sub><b>David Serrano Canales</b></sub>
        </a>
    </td></tr>
</table>
<!-- readme: contributors -end -->

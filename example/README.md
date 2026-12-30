# example

This example demonstrates how to use the matomo_tracker package.

To see how your tracking will be shown in a Matomo dashboard, you can easily run a preconfigured instance using docker. See the `docker` folder for more details.

The media page (`lib/media_page.dart`) tracks a video player with a `MediaSession`. To see its result in the dashboard, your Matomo server also needs the paid [Media Analytics](https://plugins.matomo.org/MediaAnalytics) plugin. The page plays on Android, iOS, macOS and web, the platforms supported by `video_player`.

<h1 align="center">SwiftUIBackgroundVideo</h1>

<p align="center">Loop a muted video behind your SwiftUI content on iOS.</p>

<p align="center">
  <a href="https://swiftpackageindex.com/ivan-magda/swiftui-background-video"><img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fivan-magda%2Fswiftui-background-video%2Fbadge%3Ftype%3Dswift-versions" alt="Swift versions"></a>
  <a href="https://swiftpackageindex.com/ivan-magda/swiftui-background-video"><img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fivan-magda%2Fswiftui-background-video%2Fbadge%3Ftype%3Dplatforms" alt="Platforms"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue?style=flat-square" alt="License"></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset=".github/demo/poster.png">
    <source type="image/avif" srcset=".github/demo/hero.avif">
    <img src=".github/demo/poster.png" width="480" alt="An iPhone switches from a peach-colored video background in light mode to blue and violet smoke in dark mode.">
  </picture>
</p>

## Installation

The package requires Swift 6 and supports iOS 13 and later. It has no third-party dependencies.

In Xcode, choose **File → Add Package Dependencies**, enter the URL below and add **SwiftUIBackgroundVideo** to your app target.

```text
https://github.com/ivan-magda/swiftui-background-video.git
```

For Swift Package Manager, add the package to `dependencies` in `Package.swift` and the product to your target.

```swift
.package(url: "https://github.com/ivan-magda/swiftui-background-video.git", from: "1.3.1")
```

```swift
.product(name: "SwiftUIBackgroundVideo", package: "swiftui-background-video")
```

## Usage

Add a video such as `day.mp4` to your app target. Put `BackgroundVideoView` first in a `ZStack` so your content appears above the video.

```swift
import SwiftUI
import SwiftUIBackgroundVideo

struct ContentView: View {
    var body: some View {
        ZStack {
            BackgroundVideoView(resourceName: "day", resourceType: "mp4")
                .edgesIgnoringSafeArea(.all)

            Image(systemName: "sun.max.fill")
                .font(.title)
                .foregroundColor(.white)
                .shadow(radius: 4)
        }
    }
}
```

The video plays without sound or controls. It fills the view and crops the edges to preserve the aspect ratio. For a smooth loop, choose a clip whose last frame flows into the first.

### Light and dark mode

Add `night.mp4` to the same target. Use `colorScheme` to choose between the two videos. When the name changes, the view fades to the new clip.

```swift
struct ThemedBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        BackgroundVideoView(
            resourceName: colorScheme == .dark ? "night" : "day",
            resourceType: "mp4"
        )
    }
}
```

### Other bundles

The view looks in `Bundle.main` by default. For a video in a Swift package target with resources, pass `bundle: .module`.

### Playback state

The optional `onStateChanged` closure runs on the main actor. Use it to handle loading errors.

```swift
BackgroundVideoView(resourceName: "day", resourceType: "mp4") { state in
    if case .failed(let error) = state {
        print("Could not load day.mp4", error)
    }
}
```

`VideoPlayerState` starts at `.idle` and moves through `.loading` to `.playing`. Check `state.isLoading` to show a progress indicator.

The player pauses (`.paused`) when the app enters the background and resumes when it returns to the foreground. After an audio interruption, playback resumes if the system recommends it.

`.failed(Error)` carries `VideoPlayerError.resourceNotFound` for a missing file, `.invalidResource` for an unplayable asset, or an error from AVFoundation.

## Documentation

See the [API reference](https://ivan-magda.github.io/swiftui-background-video/documentation/swiftuibackgroundvideo/) for the SwiftUI and UIKit views.

`BackgroundVideoView` wraps `BackgroundVideoUIView`, which uses `AVQueuePlayer` and `AVPlayerLooper` for gapless playback. The shared cache holds up to three `AVAsset` objects and clears them on a memory warning.

## Contributing

Issues and pull requests are welcome. Please open an issue before making a large change.

## License

[MIT](LICENSE) © [Ivan Magda](https://github.com/ivan-magda)

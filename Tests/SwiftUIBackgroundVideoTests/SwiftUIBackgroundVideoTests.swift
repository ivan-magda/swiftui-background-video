import Testing
@testable import SwiftUIBackgroundVideo
import AVFoundation

// MARK: - VideoPlayerState Equatable

@Suite("VideoPlayerState Equatable")
struct VideoPlayerStateTests {
    @Test("Each state equals itself", arguments: [
        VideoPlayerState.idle,
        VideoPlayerState.loading,
        VideoPlayerState.playing,
        VideoPlayerState.paused,
        VideoPlayerState.failed(VideoPlayerError.resourceNotFound)
    ])
    func equalsSelf(state: VideoPlayerState) {
        #expect(state == state)
    }

    @Test("Failed cases are equal regardless of error")
    func failedCasesAreAlwaysEqual() {
        let state1 = VideoPlayerState.failed(VideoPlayerError.resourceNotFound)
        let state2 = VideoPlayerState.failed(VideoPlayerError.invalidResource)
        #expect(state1 == state2)
    }

    @Test("Different states are not equal", arguments: zip(
        [VideoPlayerState.idle, .playing, .idle],
        [VideoPlayerState.loading, .paused, .failed(VideoPlayerError.resourceNotFound)]
    ))
    func notEqual(lhs: VideoPlayerState, rhs: VideoPlayerState) {
        #expect(lhs != rhs)
    }
}

// MARK: - VideoAssetCache

@MainActor
@Test("Cached assets stay separate until the cache is cleared")
func cacheKeepsAssetsSeparateUntilCleared() {
    let cache = VideoAssetCache.shared
    let assets = [
        "day.mp4": AVMutableComposition(),
        "night.mp4": AVMutableComposition(),
        "intro.mov": AVMutableComposition()
    ]
    for (key, asset) in assets {
        cache.set(asset: asset, forKey: key)
    }

    #expect(cache.asset(forKey: "unknown.mp4") == nil)
    for (key, asset) in assets {
        #expect(cache.asset(forKey: key) === asset)
    }

    cache.clearCache()
    for key in assets.keys {
        #expect(cache.asset(forKey: key) == nil)
    }
}

// MARK: - Player Behavior

@Suite("Player behavior")
@MainActor
struct PlayerBehaviorTests {
    @Test("A bundled file that cannot play throws invalidResource")
    func throwsInvalidResource() async {
        let view = BackgroundVideoUIView()
        // The library's bundle contains a real file that AVFoundation cannot play.
        let bundle = Bundle(for: BackgroundVideoUIView.self)
        await #expect(throws: VideoPlayerError.invalidResource) {
            _ = try await view.loadAsset(resourceName: "Info", resourceType: "plist", bundle: bundle)
        }
    }

    @Test("A missing resource reports its cause and can be retried")
    func failedLoadAllowsRetry() async {
        let view = BackgroundVideoUIView()
        // Both attempts must finish, even with exactly the same resource.
        for _ in 0..<2 {
            let states = await observeLoad(on: view) {
                view.prepareAndPlayVideo(with: "NonExistent", ofType: "mp4")
                #expect(view.playerState == .loading)
            }

            #expect(states == [.loading, .failed(VideoPlayerError.resourceNotFound)])
            // VideoPlayerState equality deliberately ignores the associated error.
            guard case .failed(let error) = view.playerState else {
                Issue.record("Expected a failed load, got \(view.playerState)")
                return
            }
            #expect(error as? VideoPlayerError == .resourceNotFound)
            #expect(view.currentResourceName == nil)
            #expect(view.currentResourceType == nil)
            #expect(view.currentBundle == nil)
        }
    }

    @Test("Cleanup allows the same or a different resource to load again", arguments: ["MissingFirst", "MissingSecond"])
    func restartAfterCancellation(resource: String) async {
        let view = BackgroundVideoUIView()
        let cancelled = await observeLoad(on: view) {
            view.prepareAndPlayVideo(with: "MissingFirst", ofType: "mp4")
            view.cleanupPlayer()
        }
        #expect(cancelled == [.loading, .idle])

        let restarted = await observeLoad(on: view) {
            view.prepareAndPlayVideo(with: resource, ofType: "mp4")
        }
        #expect(restarted == [.loading, .failed(VideoPlayerError.resourceNotFound)])
        guard case .failed(let error) = view.playerState else {
            Issue.record("Expected a failed load, got \(view.playerState)")
            return
        }
        #expect(error as? VideoPlayerError == .resourceNotFound)
    }

    @Test("A pending load does not retain a discarded view")
    func pendingLoadDoesNotRetainView() {
        weak var discarded: BackgroundVideoUIView?
        autoreleasepool {
            let view = BackgroundVideoUIView(resourceName: "NonExistent", resourceType: "mp4")
            #expect(view.playerState.isLoading)
            discarded = view
        }
        #expect(discarded == nil)
    }

    // The load task inherits this token. Its last release closes the stream
    // even when cancellation produces no callback.
    @TaskLocal private static var load: LoadLifetime?

    private final class LoadLifetime: Sendable {
        let events: AsyncStream<VideoPlayerState>.Continuation

        init(_ events: AsyncStream<VideoPlayerState>.Continuation) {
            self.events = events
        }

        deinit { events.finish() }
    }

    private func observeLoad(on view: BackgroundVideoUIView, _ start: () -> Void) async -> [VideoPlayerState] {
        let (states, events) = AsyncStream<VideoPlayerState>.makeStream()
        view.stateDidChange = { events.yield($0) }

        // Swift Testing's timeLimit requires iOS 16. Only a stuck load waits for this deadline.
        let timeout = Task {
            try await Task.sleep(nanoseconds: 10_000_000_000)
            Issue.record("Video load did not finish")
            events.finish()
        }
        defer {
            timeout.cancel()
            view.stateDidChange = nil
        }

        Self.$load.withValue(LoadLifetime(events), operation: start)
        var observed: [VideoPlayerState] = []
        for await state in states {
            observed.append(state)
        }
        return observed
    }
}

import AVFoundation
import SwiftUI
import UIKit

/// The backgrounds the app can show behind every surface: the drawn gradient, or one of
/// the videos bundled from `Resources/Backgrounds`.
enum Backgrounds {
    /// Where the choice is kept. Empty is the default, `still` the drawn gradient,
    /// `blend:` plus a file name that video blended over the gradient, and anything else
    /// a video's file name.
    static let key = "background"
    static let still = "still"
    static let blendPrefix = "blend:"

    /// What sits behind everything.
    enum Look: Equatable {
        /// The drawn gradient alone.
        case still
        /// A video alone.
        case video(URL)
        /// A video multiplied over the drawn gradient ("Dark Lines Mix"): the gradient's
        /// colour comes through the video's light parts, and its dark parts stay dark.
        case blend(URL)
    }

    /// The look for a stored choice. With nothing chosen, or a video that is no longer
    /// bundled, the first video is the default; with no videos at all, the gradient.
    /// A mix of a video that has none plays that video alone.
    static func look(for choice: String) -> Look {
        if choice == still { return .still }
        let blended = choice.hasPrefix(blendPrefix)
        let name = blended ? String(choice.dropFirst(blendPrefix.count)) : choice
        guard let video = videos.first(where: { $0.lastPathComponent == name }) ?? videos.first else { return .still }
        return blended && mixes.contains(video.lastPathComponent) ? .blend(video) : .video(video)
    }

    /// The choice to store for a look.
    static func choice(for look: Look) -> String {
        switch look {
        case .still: still
        case .video(let video): video.lastPathComponent
        case .blend(let video): blendPrefix + video.lastPathComponent
        }
    }

    /// The bundled videos, in file-name order.
    static let videos: [URL] = ["mp4", "mov", "m4v"]
        .flatMap { Bundle.main.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }

    /// Videos that carry a full-height shade over them, black at the top fading to nothing
    /// at the bottom, so the white type above stays strong.
    static let shaded: Set<String> = ["Dark Lines.mp4"]

    /// Videos that also come as a mix, multiplied over the drawn gradient.
    static let mixes: Set<String> = ["Dark Lines.mp4"]

    /// Videos shot wide. The others are upright, made for a phone.
    static let wide: Set<String> = ["Days Pass.mp4"]

    /// The background of the first page of first launch, whatever is chosen in Settings:
    /// this video when it is bundled, and otherwise the chosen one.
    static var signIn: String? {
        videos.contains { $0.lastPathComponent == "Days Pass.mp4" } ? "Days Pass.mp4" : nil
    }

    /// Videos shown at less than full strength, over black: opacity only, nothing blurred.
    static let opacity: [String: Double] = ["Days Pass.mp4": 0.6, "Dark Lines.mp4": 0.6]

    /// Where in a video its tile in Settings is taken from, when one second in shows nothing.
    private static let posterSeconds: [String: Double] = ["Days Pass.mp4": 2]

    /// What a background is like to read over. Nothing uses these yet; they are here so
    /// that pages with words straight on the background can calm it down to suit.
    struct Traits: Equatable {
        /// How much detail and contrast it has, from nothing to fight the words to a lot.
        enum Busy: Int, Comparable {
            case calm, busy, loud
            static func < (a: Busy, b: Busy) -> Bool { a.rawValue < b.rawValue }
        }

        var busy: Busy
        /// It plays.
        var moving: Bool
        /// It is dark overall, so the words over it are white.
        var dark: Bool
    }

    /// Each background's traits, tagged by eye. A video not listed here is taken as busy,
    /// moving and dark until it is tagged.
    static let traits: [String: Traits] = [
        "Dark Lines.mp4": Traits(busy: .busy, moving: true, dark: true),
        "Days Pass.mp4": Traits(busy: .calm, moving: true, dark: true),
    ]

    /// The drawn gradient: soft, still and dark.
    static let gradientTraits = Traits(busy: .calm, moving: false, dark: true)
    /// A mix keeps the video's fine detail and movement over the gradient.
    static let mixTraits = Traits(busy: .busy, moving: true, dark: true)

    /// The traits of a look.
    static func traits(of look: Look) -> Traits {
        switch look {
        case .still: gradientTraits
        case .video(let video): traits[video.lastPathComponent] ?? Traits(busy: .busy, moving: true, dark: true)
        case .blend: mixTraits
        }
    }

    /// A video's name as shown in Settings: its file name without the extension.
    static func name(of video: URL) -> String { video.deletingPathExtension().lastPathComponent }

    private static let posters = NSCache<NSURL, UIImage>()

    /// A still from one second into a video, small enough for a tile. Made once per video.
    static func poster(for video: URL) async -> UIImage? {
        if let hit = posters.object(forKey: video as NSURL) { return hit }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: video))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 600, height: 800)
        guard let still = try? await generator.image(at: CMTime(seconds: posterSeconds[video.lastPathComponent] ?? 1, preferredTimescale: 600)).image else { return nil }
        let image = UIImage(cgImage: still)
        posters.setObject(image, forKey: video as NSURL)
        return image
    }

}

/// A silent video that fills its frame and loops without a seam.
struct VideoBackground: UIViewRepresentable {
    let url: URL
    /// Multiplies the video over whatever is behind it instead of covering it.
    var mixed = false
    /// Holds on the current frame.
    var paused = false

    func makeUIView(context: Context) -> LoopingVideoView {
        let view = LoopingVideoView(url: url)
        view.mixed = mixed
        view.paused = paused
        return view
    }

    func updateUIView(_ view: LoopingVideoView, context: Context) {
        view.show(url)
        view.mixed = mixed
        view.paused = paused
    }
    static func dismantleUIView(_ view: LoopingVideoView, coordinator: ()) { view.stop() }
}

final class LoopingVideoView: UIView {
    override static var layerClass: AnyClass { AVPlayerLayer.self }

    /// Multiply blend against what is behind the view.
    var mixed = false {
        didSet { layer.compositingFilter = mixed ? "multiplyBlendMode" : nil }
    }

    /// Held on the current frame; playing again picks up from there.
    var paused = false {
        didSet {
            guard paused != oldValue else { return }
            if paused { player.pause() } else { player.play() }
        }
    }

    private let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private var url: URL?
    private var resume: NSObjectProtocol?

    init(url: URL) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        // Never takes over the phone's sound: whatever is playing keeps playing.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        player.isMuted = true
        player.allowsExternalPlayback = false
        player.preventsDisplaySleepDuringVideoPlayback = false
        if let layer = layer as? AVPlayerLayer {
            layer.videoGravity = .resizeAspectFill
            layer.player = player
        }
        show(url)
        // Playback stops when the app leaves the screen; pick it up on the way back.
        resume = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, !self.paused else { return }
            self.player.play()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func show(_ url: URL) {
        guard url != self.url else { return }
        self.url = url
        player.removeAllItems()
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        if !paused { player.play() }
    }

    func stop() {
        player.pause()
        looper = nil
        if let resume { NotificationCenter.default.removeObserver(resume) }
        resume = nil
    }
}

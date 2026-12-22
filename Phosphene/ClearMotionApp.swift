import AppKit
import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

/// The custom user interface, separate from the embedded wallpaper engine.
@MainActor
struct ClearMotionApp: App {
    @State private var manager = PhospheneManager()
    @State private var desktop = DesktopFallback()
    var body: some Scene {
        WindowGroup("Clear Motion") {
            ClearMotionHome(manager: manager, desktop: desktop)
                .onOpenURL { url in
                    guard url.scheme == "clearmotion" else { return }
                    if url.host == "add-video" { manager.openVideoChooser() }
                    NSApp.activate()
                }
        }
        .defaultSize(width: 960, height: 920)
        MenuBarExtra("Clear Motion", systemImage: "film") {
            Button("Open Wallpaper Settings") {
                manager.library.openWallpaperSettings()
            }
            Button("Import Video…") { manager.openVideoChooser() }
            if desktop.isRunning { Button("Stop desktop-only wallpaper") { desktop.stop() } }
            Divider()
            Button("Quit Clear Motion") { NSApp.terminate(nil) }
        }
    }
}

@MainActor
private struct ClearMotionHome: View {
    let manager: PhospheneManager
    let desktop: DesktopFallback
    @AppStorage("clearMotion.theme") private var theme = "Light"
    @AppStorage("clearMotion.startHue") private var startHue = 0.60
    @AppStorage("clearMotion.endHue") private var endHue = 0.12
    @AppStorage("clearMotion.opacity") private var opacity = 0.18
    @AppStorage("clearMotion.background") private var background = "Gradient"
    @State private var entries: [VideoDeploymentService.EntryInfo] = []
    @State private var selectedID: String?
    @State private var previewPlayer: AVPlayer?
    @State private var themeImage: NSImage?
    @State private var appearance = false
    @State private var failure: String?
    @State private var pendingDelete: VideoDeploymentService.EntryInfo?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var selected: VideoDeploymentService.EntryInfo? {
        entries.first { $0.id == selectedID }
    }
    private var scheme: ColorScheme? { theme == "Dark" ? .dark : .light }
    private var custom: Bool { theme == "Custom" }
    private var accent: Color { theme == "Dark" ? Color(red: 0.56, green: 0.76, blue: 1) : Color(red: 0.12, green: 0.39, blue: 0.78) }
    private var imageURL: URL {
        URL.applicationSupportDirectory.appendingPathComponent("ClearMotion", isDirectory: true).appendingPathComponent("appearance.png")
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            HStack(alignment: .top, spacing: 22) {
                libraryPanel
                    .frame(minWidth: 230, idealWidth: 280, maxWidth: 300)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        previewPanel
                        playbackControls
                        smoothMotionControls
                        compatibilityControls
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(3)
                }
                .scrollIndicators(.automatic)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            footer
        }
        .padding(26)
        .frame(minWidth: 820, minHeight: 660)
        .background {
            themeBackground
                .ignoresSafeArea()
        }
        .preferredColorScheme(scheme)
        .sheet(isPresented: $appearance) { themeSheet }
        .onAppear { reload(); themeImage = NSImage(contentsOf: imageURL) }
        .onDisappear { previewPlayer?.pause() }
        .onChange(of: selectedID) { _, _ in preparePreview() }
        .onReceive(NotificationCenter.default.publisher(for: VideoDeploymentService.libraryChangedNotification)) { _ in
            let before = selected?.variants
            let beforeFilename = selected?.filename
            reload()
            if before != selected?.variants || beforeFilename != selected?.filename { preparePreview() }
            manager.autoSmoothing.prepare()
        }
        .onChange(of: manager.prefsService.currentVideoID) { _, _ in manager.autoSmoothing.prepare() }
        .alert("Clear Motion", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
        .alert("Delete wallpaper?", isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), presenting: pendingDelete) { entry in
            Button("Cancel", role: .cancel) { pendingDelete = nil }
            Button("Move to Trash", role: .destructive) { deleteWallpaper(entry) }
        } message: { entry in
            Text("Remove “\(entry.name)” from Clear Motion? Its imported copy will move to Trash, and any generated smooth-motion copy will be removed automatically. The original video is untouched. If it is your active wallpaper, choose another in System Settings.")
        }
    }
    private var header: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .center, spacing: 13) {
                Image(systemName: "film.stack")
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 54, height: 54)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Clear Motion").font(.system(size: 31, weight: .semibold))
                    Text("Your space, in motion.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Appearance", systemImage: "paintbrush.pointed") { appearance.toggle() }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
            }
            GlassEffectContainer(spacing: 9) {
                HStack(spacing: 10) {
                    Button("Import video", systemImage: "plus") { manager.openVideoChooser() }
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.capsule)
                        .tint(accent)
                    Button("Set wallpaper", systemImage: "display") {
                        manager.autoSmoothing.prepare()
                        manager.library.openWallpaperSettings()
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .disabled(selected == nil)
                    Spacer()
                    Label("\(entries.count) videos", systemImage: "film")
                        .font(.callout.weight(.medium))
                        .padding(.horizontal, 13).padding(.vertical, 8)
                        .glassEffect(.regular, in: Capsule())
                }
                .controlSize(.large)
            }
            Text("Import a video, then choose it in macOS Wallpaper settings.")
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    private var libraryPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Library").font(.title3.weight(.semibold))
                Spacer()

            }
            ScrollView {
                GlassEffectContainer(spacing: 8) {
                    LazyVStack(spacing: 10) {
                        ForEach(entries, id: \.id) { item in
                            Button {
                                withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { selectedID = item.id }
                            } label: {
                                HStack(spacing: 11) {
                                    if let url = VideoDeploymentService.thumbnailURL(for: item.id),
                                       let thumbnail = NSImage(contentsOf: url) {
                                        Image(nsImage: thumbnail).resizable().scaledToFill()
                                            .frame(width: 84, height: 48).clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    } else {
                                        Image(systemName: "film")
                                            .frame(width: 84, height: 48).foregroundStyle(.secondary)
                                    }
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.name).font(.callout.weight(.medium)).lineLimit(1)
                                        Text("\(Int(item.resolution.width)) × \(Int(item.resolution.height))")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 2)
                                    if selectedID == item.id {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.body.weight(.semibold)).foregroundStyle(accent)
                                    }
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(RoundedRectangle(cornerRadius: 18))
                                .glassEffect(selectedID == item.id ? .regular.tint(accent.opacity(0.22)).interactive() : .regular.interactive(),
                                             in: RoundedRectangle(cornerRadius: 18))
                            }.buttonStyle(.plain)
                                .accessibilityAddTraits(selectedID == item.id ? .isSelected : [])
                                .contextMenu { Button("Delete wallpaper", role: .destructive) { pendingDelete = item } }
                        }
                        if entries.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "film").font(.system(size: 28)).foregroundStyle(.secondary)
                                Text("Your video library is empty.").font(.callout).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity).padding(24)
                        }
                    }.padding(3)
                }
            }
            .scrollIndicators(.automatic)
        }
    }

    private var previewPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Preview").font(.title3.weight(.semibold))
                Spacer()
                if let selected {
                    Text("\(Int(selected.resolution.width)) × \(Int(selected.resolution.height))")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .glassEffect(.regular, in: Capsule())
                }
            }
            // Let the video occupy the available detail width, rather than the
            // NSViewRepresentable's tiny intrinsic size. Glass floats above content.
            GeometryReader { geometry in
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 22).fill(Color.black)
                    if let player = previewPlayer {
                        NativeVideoPreview(player: player)
                            .frame(width: geometry.size.width, height: geometry.size.height)
                        GlassEffectContainer(spacing: 8) {
                            HStack(spacing: 8) {
                                Button("Play", systemImage: "play.fill") { player.play() }
                                Button("Pause", systemImage: "pause.fill") { player.pause() }
                                Button("Replay", systemImage: "arrow.counterclockwise") {
                                    player.seek(to: .zero); player.play()
                                }
                            }
                            .labelStyle(.iconOnly)
                            .controlSize(.large)
                            .buttonStyle(.glass)
                            .buttonBorderShape(.circle)
                            .environment(\.colorScheme, .dark)
                            .padding(12)
                        }
                    } else {
                        Image(systemName: "play.rectangle").font(.system(size: 42))
                            .foregroundStyle(.white.opacity(0.55))
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 22))
            }
            .frame(height: 218)
            HStack(spacing: 10) {
                Text(selected?.name ?? "Select a video to preview").font(.headline).lineLimit(1)
                Spacer(minLength: 4)
                Button("Delete", systemImage: "trash") { pendingDelete = selected }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .foregroundStyle(.red)
                    .disabled(selected == nil)
                    .help("Move the selected imported wallpaper to Trash")
            }
        }
    }

    private var compatibilityControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(desktop.isRunning ? "Stop desktop-only mode" : "Desktop-only compatibility mode", systemImage: "desktopcomputer") {
                if desktop.isRunning { desktop.stop() }
                else if let selected { desktop.start(url: VideoDeploymentService.videoURL(for: selected)) }
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .disabled(selected == nil && !desktop.isRunning)
            Text("Compatibility mode runs behind desktop icons while Clear Motion is open. It cannot animate the secure lock screen.")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Label(manager.prefsService.systemWallpaperIsOurs ? "Wallpaper active" : "No wallpaper selected",
                  systemImage: manager.prefsService.systemWallpaperIsOurs ? "checkmark.circle.fill" : "display")
                .font(.caption.weight(.medium))
                .foregroundStyle(manager.prefsService.systemWallpaperIsOurs ? accent : .secondary)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .glassEffect(.regular, in: Capsule())
            Spacer()
            Text("No accounts or watermark.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.top, 4)
    }

    @ViewBuilder private var themeBackground: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            if custom {
                if background == "Photo", let themeImage {
                    GeometryReader { geo in
                        Image(nsImage: themeImage).resizable().scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped().opacity(opacity)
                    }
                } else {
                    LinearGradient(colors: [Color(hue: startHue, saturation: 0.45, brightness: 1),
                                            Color(hue: background == "Solid" ? startHue : endHue, saturation: 0.45, brightness: 1)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing).opacity(opacity)
                }
            } else {
                RadialGradient(colors: [accent.opacity(theme == "Dark" ? 0.18 : 0.11), .clear],
                               center: .topTrailing, startRadius: 0, endRadius: 660)
            }
        }
    }

    private func deleteWallpaper(_ entry: VideoDeploymentService.EntryInfo) {
        pendingDelete = nil
        if selectedID == entry.id { previewPlayer?.pause(); previewPlayer = nil }
        if desktop.isRunning { desktop.stop() }
        manager.autoSmoothing.cancelForDeletion(entry.id)
        do {
            let cleaned = try VideoDeploymentService.trashVideo(entryID: entry.id)
            reload()
            preparePreview()
            if !cleaned { failure = "Wallpaper moved to Trash, but some generated files could not be cleared. They remain in its Trash folder." }
        } catch {
            failure = "Could not remove the wallpaper: \(error.localizedDescription)"
            preparePreview()
        }
    }
    private var playbackControls: some View {
        @Bindable var prefs = manager.prefsService
        return VStack(alignment: .leading, spacing: 12) {
            Label("Playback", systemImage: "play.circle")
                .font(.title3.weight(.semibold))
            Text("Animate on").font(.subheadline.weight(.medium))
            ClearGlassSelector(title: "Animate on", selection: Binding<String>(get: { prefs.animationScope }, set: { scope in
                prefs.setAnimationOptions(scope: scope, freeze: prefs.freezeOnUnlock)
            }), options: [("Both screens", "both"), ("Lock screen only", "lock"), ("Desktop only", "desktop")], accent: accent)
            Text("After unlock").font(.subheadline.weight(.medium))
            ClearGlassSelector(title: "After unlock", selection: Binding<Bool>(get: { prefs.alwaysPauseDesktop }, set: { freeze in
                prefs.setAnimationOptions(scope: prefs.animationScope, freeze: freeze)
            }), options: [("Play on unlock", false), ("Freeze on unlock", true)], accent: accent)
                .disabled(prefs.animationScope != "both" || prefs.userPaused)
                .help("Choose Both screens to change what happens after unlocking.")
            Text(prefs.userPaused ? "Wallpaper stays still on both screens." : prefs.animationScope == "desktop" ? "Animates on the desktop; holds still on the lock screen." : prefs.alwaysPauseDesktop ? "Animates while locked; gently slows to a still frame after unlock." : "Keeps playing after you unlock, on both screens.")
                .font(.caption).foregroundStyle(.secondary)
            Divider().opacity(0.55)
            glassSwitch("Pause all animation", isOn: $prefs.userPaused)
            glassSwitch("Pause when desktop is covered", isOn: $prefs.pauseWhenOccluded)
        }
        .padding(17)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24))
    }
    private func glassSwitch(_ title: String, isOn: Binding<Bool>) -> some View {
        ClearGlassToggle(title: title, isOn: isOn, accent: accent)
    }

    @ViewBuilder private var smoothMotionControls: some View {
        if let entry = selected {
            VStack(alignment: .leading, spacing: 6) {
                if manager.autoSmoothing.currentID == entry.id {
                    if manager.autoSmoothing.preparingCompatibility {
                        ProgressView().controlSize(.small)
                    } else {
                        ProgressView(value: manager.autoSmoothing.progress)
                    }
                    Text(manager.autoSmoothing.preparingCompatibility ? "Preparing compatible playback automatically…" : "Preparing smoother motion automatically…")
                        .font(.caption).foregroundStyle(.secondary)
                } else if let smooth = entry.variants?.first(where: { $0.motionInterpolated == true }) {
                    Label("Smooth motion · \(smooth.fps) fps", systemImage: "checkmark.circle.fill")
                        .font(.caption).foregroundStyle(.secondary)
                } else if manager.autoSmoothing.failedIDs.contains(entry.id) {
                    Text("Original playback · smoothing unavailable").font(.caption).foregroundStyle(.secondary)
                } else if manager.autoSmoothing.isEligible(entry) {
                    Text("Automatic smoothing · queued").font(.caption).foregroundStyle(.secondary)
                } else {
                    Label("Original playback", systemImage: "film").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 13).padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private var themeSheet: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: "paintbrush.pointed.fill").font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Appearance").font(.title2.weight(.semibold))
                    Text("Make Clear Motion yours.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            VStack(alignment: .leading, spacing: 14) {
                Text("Theme").font(.subheadline.weight(.medium))
                ClearGlassSelector(title: "Theme", selection: $theme,
                                   options: [("Light", "Light"), ("Dark", "Dark"), ("Custom", "Custom")], accent: accent)
                if custom {
                    Text("Background").font(.subheadline.weight(.medium))
                    ClearGlassSelector(title: "Background", selection: $background,
                                       options: [("Gradient", "Gradient"), ("Solid", "Solid"), ("Photo", "Photo")], accent: accent)
                    if background != "Photo" {
                        hueSlider("Start color", value: $startHue)
                        if background == "Gradient" { hueSlider("End color", value: $endHue) }
                    } else {
                        Button("Choose background image…", systemImage: "photo") { choosePhoto() }
                            .buttonStyle(.glass).buttonBorderShape(.capsule)
                    }
                    ClearGlassSlider(title: "Background intensity", value: $opacity, range: 0...0.45, accent: accent)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24))
            HStack {
                Spacer()
                Button("Done") { appearance = false }
                    .buttonStyle(.glassProminent).buttonBorderShape(.capsule)
                    .controlSize(.large).tint(accent).keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width: 460)
            .background { themeBackground }
    }

    private func hueSlider(_ title: String, value: Binding<Double>) -> some View {
        ClearGlassSlider(title: title, value: value, range: 0...1, accent: accent, rainbow: true)
    }
    private func choosePhoto() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let url = panel.url,
              let image = NSImage(contentsOf: url),
              let tiff = image.tiffRepresentation,
              let decoded = NSBitmapImageRep(data: tiff),
              let png = decoded.representation(using: .png, properties: [:]) else { return }
        do {
            try FileManager.default.createDirectory(at: imageURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try png.write(to: imageURL, options: .atomic)
            themeImage = image
        } catch { failure = error.localizedDescription }
    }
    private func reload() {
        entries = VideoDeploymentService.listEntries()
        if !entries.contains(where: { $0.id == selectedID }) { selectedID = entries.first?.id }
    }
    private func preparePreview() {
        previewPlayer?.pause()
        previewPlayer = selected.map { entry in
            let original = VideoDeploymentService.videoURL(for: entry)
            let smooth = entry.variants?.first(where: { $0.motionInterpolated == true })
            let url = smooth.map { original.deletingLastPathComponent().appendingPathComponent($0.filename) } ?? original
            return AVPlayer(url: FileManager.default.fileExists(atPath: url.path) ? url : original)
        }
        previewPlayer?.isMuted = true
    }
}


/// Public-API alternative when the private native extension is unavailable.
/// It creates noninteractive windows behind desktop icons; it never modifies
/// system wallpaper files or attempts to cover the secure lock screen.
@MainActor
@Observable
private final class DesktopFallback {
    private struct Session {
        let window: NSWindow
        let player: AVQueuePlayer
        let looper: AVPlayerLooper
    }
    private var sessions: [Session] = []
    var isRunning: Bool { !sessions.isEmpty }
    func start(url: URL) {
        stop()
        for screen in NSScreen.screens {
            let window = NSWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false, screen: screen)
            window.setFrame(screen.frame, display: true)
            window.isReleasedWhenClosed = false
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.ignoresMouseEvents = true
            window.hasShadow = false
            window.backgroundColor = .black
            let player = AVQueuePlayer()
            player.isMuted = true
            let looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
            let view = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
            view.wantsLayer = true
            let layer = AVPlayerLayer(player: player)
            layer.frame = view.bounds
            layer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            layer.videoGravity = .resizeAspectFill
            view.layer?.addSublayer(layer)
            window.contentView = view
            window.orderBack(nil)
            player.play()
            sessions.append(Session(window: window, player: player, looper: looper))
        }
    }
    func stop() {
        for session in sessions {
            session.player.pause()
            session.looper.disableLooping()
            session.window.orderOut(nil)
            session.window.close()
        }
        sessions.removeAll()
    }
}


/// The macOS 27.4 beta crashes inside the AVKit SwiftUI VideoPlayer bridge.
/// Render with AVFoundation's stable AppKit-compatible layer instead.
@MainActor
private struct NativeVideoPreview: NSViewRepresentable {
    let player: AVPlayer
    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        view.wantsLayer = true
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspect
        layer.backgroundColor = NSColor.black.cgColor
        view.layer = layer
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {
        guard let layer = view.layer as? AVPlayerLayer else { return }
        if layer.player !== player { layer.player = player }
    }
    static func dismantleNSView(_ view: NSView, coordinator: ()) {
        (view.layer as? AVPlayerLayer)?.player = nil
    }
}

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
        .defaultSize(width: 860, height: 760)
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
    @State private var smoothingTask: Task<Void, Never>?
    @State private var smoothingProgress = 0.0
    @State private var smoothingID: String?
    private var selected: VideoDeploymentService.EntryInfo? {
        entries.first { $0.id == selectedID }
    }
    private var scheme: ColorScheme? { theme == "Dark" ? .dark : .light }
    private var custom: Bool { theme == "Custom" }
    private var accent: Color { theme == "Dark" ? Color(red: 0.60, green: 0.76, blue: 1) : Color(red: 0.07, green: 0.26, blue: 0.53) }
    private var imageURL: URL {
        URL.applicationSupportDirectory.appendingPathComponent("ClearMotion", isDirectory: true).appendingPathComponent("appearance.png")
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Clear Motion").font(.system(size: 31, weight: .semibold))
                    Text("Your space, in motion.").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Appearance", systemImage: "paintbrush") { appearance.toggle() }
                    .buttonStyle(.borderless)
            }
            Divider()
            HStack(spacing: 14) {
                Button("Import video", systemImage: "plus") { manager.openVideoChooser() }
                    .buttonStyle(.borderedProminent).tint(accent)
                Button("Set wallpaper", systemImage: "display") {
                    manager.library.openWallpaperSettings()
                }
                Spacer()
                Text("\(entries.count) videos").foregroundStyle(.secondary)
            }
            Text("Import a video, preview it, then select it under Clear Motion in macOS Wallpaper settings.")
                .font(.callout).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 18) {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(entries, id: \.id) { item in
                            Button {
                                selectedID = item.id
                            } label: {
                                HStack {
                                    if let url = VideoDeploymentService.thumbnailURL(for: item.id),
                                       let thumbnail = NSImage(contentsOf: url) {
                                        Image(nsImage: thumbnail).resizable().scaledToFill()
                                            .frame(width: 88, height: 50).clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                    } else {
                                        Image(systemName: "film").frame(width: 88, height: 50)
                                    }
                                    VStack(alignment: .leading) {
                                        Text(item.name).lineLimit(1)
                                        Text("\(Int(item.resolution.width)) × \(Int(item.resolution.height))")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if selectedID == item.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(accent) }
                                }
                                .padding(7)
                                .background(selectedID == item.id ? accent.opacity(0.12) : .clear,
                                            in: RoundedRectangle(cornerRadius: 12))
                                .contentShape(Rectangle())
                            }.buttonStyle(.plain)
                                .contextMenu { Button("Delete wallpaper", role: .destructive) { pendingDelete = item } }
                        }
                        if entries.isEmpty { Text("Your video library is empty.").foregroundStyle(.secondary).padding() }
                    }
                }.frame(minWidth: 230, idealWidth: 280, maxWidth: 320)
                VStack(alignment: .leading, spacing: 12) {
                    if let player = previewPlayer {
                        NativeVideoPreview(player: player).aspectRatio(16/9, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        HStack(spacing: 12) {
                            Button("Play", systemImage: "play.fill") { player.play() }
                            Button("Pause", systemImage: "pause.fill") { player.pause() }
                            Button("Replay", systemImage: "arrow.counterclockwise") {
                                player.seek(to: .zero)
                                player.play()
                            }
                        }.buttonStyle(.borderless)
                    } else {
                        RoundedRectangle(cornerRadius: 16).fill(.secondary.opacity(0.10))
                            .aspectRatio(16/9, contentMode: .fit)
                            .overlay { Image(systemName: "play.rectangle").font(.system(size: 42)).foregroundStyle(.secondary) }
                    }
                    HStack {
                        Text(selected?.name ?? "Select a video to preview").font(.headline).lineLimit(1)
                        Spacer()
                        Button("Delete", systemImage: "trash") { pendingDelete = selected }
                            .buttonStyle(.borderless).foregroundStyle(.red)
                            .disabled(selected == nil || smoothingID == selectedID && smoothingID != nil)
                            .help("Move the selected imported wallpaper to Trash")
                    }
                    playbackControls
                    smoothMotionControls
                    Button(desktop.isRunning ? "Stop desktop-only mode" : "Desktop-only compatibility mode", systemImage: "desktopcomputer") {
                        if desktop.isRunning { desktop.stop() }
                        else if let selected { desktop.start(url: VideoDeploymentService.videoURL(for: selected)) }
                    }.disabled(selected == nil && !desktop.isRunning)
                    Text("Compatibility mode runs behind desktop icons while Clear Motion is open. It cannot animate the secure lock screen.")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text(manager.prefsService.systemWallpaperIsOurs ? "Clear Motion is selected in System Settings." : "No Clear Motion wallpaper is selected yet.")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
            }
            Spacer(minLength: 0)
            Divider()
            Text("No accounts or watermark. Native lock-screen animation depends on macOS compatibility.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(26)
        .frame(minWidth: 760, minHeight: 680)
        .background {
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
            }
        }
        .preferredColorScheme(scheme)
        .sheet(isPresented: $appearance) { themeSheet }
        .onAppear { reload(); themeImage = NSImage(contentsOf: imageURL) }
        .onDisappear { previewPlayer?.pause() }
        .onChange(of: selectedID) { _, _ in preparePreview() }
        .onReceive(NotificationCenter.default.publisher(for: VideoDeploymentService.libraryChangedNotification)) { _ in reload() }
        .alert("Clear Motion", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
        .alert("Delete wallpaper?", isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), presenting: pendingDelete) { entry in
            Button("Cancel", role: .cancel) { pendingDelete = nil }
            Button("Move to Trash", role: .destructive) { deleteWallpaper(entry) }
        } message: { entry in
            Text("Remove “\(entry.name)” from Clear Motion? Its imported copy will move to Trash. The original video is untouched. If it is your active wallpaper, choose another in System Settings.")
        }
    }
    private func deleteWallpaper(_ entry: VideoDeploymentService.EntryInfo) {
        pendingDelete = nil
        if selectedID == entry.id { previewPlayer?.pause(); previewPlayer = nil }
        if desktop.isRunning { desktop.stop() }
        do {
            try VideoDeploymentService.trashVideo(entryID: entry.id)
            reload()
            preparePreview()
        } catch {
            failure = "Could not remove the wallpaper: \(error.localizedDescription)"
            preparePreview()
        }
    }
    private var playbackControls: some View {
        @Bindable var prefs = manager.prefsService
        return VStack(alignment: .leading, spacing: 9) {
            Text("Animate on").font(.subheadline.weight(.semibold))
            Picker("Animate on", selection: Binding<String>(get: { prefs.animationScope }, set: { scope in
                prefs.setAnimationOptions(scope: scope, freeze: prefs.freezeOnUnlock)
            })) {
                Text("Both screens").tag("both")
                Text("Lock screen only").tag("lock")
                Text("Desktop only").tag("desktop")
            }.pickerStyle(.segmented).labelsHidden()
            Text("After unlock").font(.subheadline.weight(.semibold))
            Picker("After unlock", selection: Binding<Bool>(get: { prefs.alwaysPauseDesktop }, set: { freeze in
                prefs.setAnimationOptions(scope: prefs.animationScope, freeze: freeze)
            })) {
                Text("Play on unlock").tag(false)
                Text("Freeze on unlock").tag(true)
            }.pickerStyle(.segmented).labelsHidden()
                .disabled(prefs.animationScope != "both" || prefs.userPaused)
                .help("Choose Both screens to change what happens after unlocking.")
            Toggle("Pause all animation", isOn: $prefs.userPaused)
            Text(prefs.userPaused ? "Wallpaper stays still on both screens." : prefs.animationScope == "desktop" ? "Animates on the desktop; holds still on the lock screen." : prefs.alwaysPauseDesktop ? "Animates while locked; gently slows to a still frame after unlock." : "Keeps playing after you unlock, on both screens.")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Pause when desktop is covered", isOn: $prefs.pauseWhenOccluded)
        }
    }
    @ViewBuilder private var smoothMotionControls: some View {
        if let entry = selected {
            VStack(alignment: .leading, spacing: 5) {
                if smoothingID != nil {
                    HStack {
                        ProgressView(value: smoothingProgress)
                        Button("Cancel") { smoothingTask?.cancel() }
                    }
                    Text("Generating smoother motion locally…").font(.caption).foregroundStyle(.secondary)
                } else if let smooth = entry.variants?.first(where: { $0.motionInterpolated == true }) {
                    HStack {
                        Label("Smooth motion · \(smooth.fps) fps", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Remove smoothing") { removeSmoothing(entry) }.buttonStyle(.borderless)
                    }
                    Text("Extra frames reduce stutter during slowdown. Uses more storage and power.")
                        .font(.caption2).foregroundStyle(.secondary)
                } else {
                    Button("Smooth motion", systemImage: "sparkles.tv") { generateSmoothing(entry) }
                        .disabled(entry.sourceIsHDR != false || entry.duration > 120 || entry.fps < 23 || entry.fps > 61
                                  || entry.resolution.width * entry.resolution.height > 1920 * 1080)
                    Text("Generate up to 120 fps locally for smoother slowing and playback. Your original stays unchanged.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func generateSmoothing(_ entry: VideoDeploymentService.EntryInfo) {
        guard smoothingTask == nil else { return }
        smoothingID = entry.id
        smoothingProgress = 0
        smoothingTask = Task {
            let fm = FileManager.default
            let folder = fm.temporaryDirectory.appendingPathComponent("clear-motion-smooth-" + UUID().uuidString, isDirectory: true)
            defer {
                try? fm.removeItem(at: folder)
                smoothingTask = nil
                smoothingID = nil
                reload()
            }
            do {
                try fm.createDirectory(at: folder, withIntermediateDirectories: false)
                let source = VideoDeploymentService.videoURL(for: entry)
                guard let identity = FileIdentity(of: source) else { throw SmoothMotionService.Failure.reader }
                let output = folder.appendingPathComponent("motion_smooth_120fps.mp4")
                let result = try await SmoothMotionService.convert(source: source, destination: output) { progress in
                    smoothingProgress = progress
                }
                try Task.checkCancellation()
                guard let refreshed = VideoDeploymentService.listEntries().first(where: { $0.id == entry.id }),
                      FileIdentity(of: VideoDeploymentService.videoURL(for: refreshed)) == identity
                else { throw SmoothMotionService.Failure.reader }
                let retained = (refreshed.variants ?? []).filter { $0.motionInterpolated != true }.map {
                    (url: source.deletingLastPathComponent().appendingPathComponent($0.filename), variant: $0)
                }
                let variant = VideoVariant(filename: output.lastPathComponent, fps: result.fps, resolution: result.resolution, isHDR: false, motionInterpolated: true)
                try VideoDeploymentService.deployVariants(entryID: refreshed.id, source: identity, sourceIsHDR: false,
                                                          variants: retained + [(url: output, variant: variant)])
                reload()
                preparePreview()
            } catch is CancellationError {
                // The temporary copy is removed; the published source stays untouched.
            } catch {
                failure = "Could not smooth this video: \(error.localizedDescription)"
            }
        }
    }

    private func removeSmoothing(_ entry: VideoDeploymentService.EntryInfo) {
        do {
            let retained = (entry.variants ?? []).filter { $0.motionInterpolated != true }
            if retained.isEmpty {
                try VideoDeploymentService.removeVariants(entryID: entry.id)
            } else {
                let source = VideoDeploymentService.videoURL(for: entry)
                guard let identity = FileIdentity(of: source) else { throw SmoothMotionService.Failure.reader }
                try VideoDeploymentService.deployVariants(entryID: entry.id, source: identity, sourceIsHDR: false,
                    variants: retained.map { (url: source.deletingLastPathComponent().appendingPathComponent($0.filename), variant: $0) })
            }
            reload()
            preparePreview()
        } catch { failure = error.localizedDescription }
    }

    private var themeSheet: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("Appearance").font(.title2.weight(.semibold))
            Picker("Theme", selection: $theme) {
                ForEach(["Light", "Dark", "Custom"], id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.segmented)
            if custom {
                Picker("Background", selection: $background) {
                    Text("Gradient").tag("Gradient")
                    Text("Solid").tag("Solid")
                    Text("Photo").tag("Photo")
                }.pickerStyle(.segmented)
                if background != "Photo" {
                    hueSlider("Start color", value: $startHue)
                    if background == "Gradient" { hueSlider("End color", value: $endHue) }
                } else {
                    Button("Choose background image…") { choosePhoto() }
                }
                Slider(value: $opacity, in: 0...0.45) { Text("Background intensity") }
            }
            HStack { Spacer(); Button("Done") { appearance = false }.keyboardShortcut(.defaultAction) }
        }.padding(24).frame(width: 430)
    }
    private func hueSlider(_ title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading) {
            Text(title)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    LinearGradient(colors: (0...12).map { Color(hue: Double($0)/12, saturation: 1, brightness: 1) }, startPoint: .leading, endPoint: .trailing)
                        .clipShape(Capsule())
                    Circle().fill(.white).overlay { Circle().strokeBorder(.black.opacity(0.22), lineWidth: 1) }
                        .frame(width: 18, height: 18).offset(x: max(0, proxy.size.width - 18) * value.wrappedValue)
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    value.wrappedValue = min(max(drag.location.x / max(1, proxy.size.width), 0), 1)
                })
                .accessibilityHidden(true)
            }.frame(height: 20)
            Slider(value: value, in: 0...1) { Text(title) }
        }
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

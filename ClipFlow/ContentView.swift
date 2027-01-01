import PhotosUI
import SwiftUI
import UIKit

// MARK: - Design Tokens
private enum CFTheme {
    static let bg = Color(red: 6 / 255, green: 7 / 255, blue: 12 / 255)
    static let card = Color(red: 17 / 255, green: 20 / 255, blue: 31 / 255).opacity(0.76)
    static let cardSolid = Color(red: 18 / 255, green: 21 / 255, blue: 33 / 255)
    static let border = Color.white.opacity(0.11)
    static let cyan = Color(red: 37 / 255, green: 244 / 255, blue: 238 / 255)
    static let violet = Color(red: 139 / 255, green: 92 / 255, blue: 246 / 255)
    static let rose = Color(red: 254 / 255, green: 44 / 255, blue: 85 / 255)
    static let green = Color(red: 34 / 255, green: 197 / 255, blue: 94 / 255)
    static let amber = Color(red: 245 / 255, green: 158 / 255, blue: 11 / 255)
    static let textDim = Color(red: 154 / 255, green: 163 / 255, blue: 184 / 255)

    static let auroraGradient = LinearGradient(
        colors: [cyan, violet, rose],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let ctaGradient = LinearGradient(
        colors: [Color(red: 14 / 255, green: 165 / 255, blue: 233 / 255), violet, rose],
        startPoint: .leading,
        endPoint: .trailing
    )
}

// MARK: - Haptics
private enum Haptics {
    static func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}

// MARK: - Recent Session Item
private struct SessionDownload: Identifiable {
    let id = UUID()
    let title: String
    let platform: String
    let quality: String
    let destination: String
    let thumbnailURL: URL?
}

// MARK: - Tactile Spring Button
private struct SpringScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.70), value: configuration.isPressed)
    }
}

// MARK: - LIVE 60/120fps Aurora Canvas + Floating Orbs
private struct LiveAuroraBackground: View {
    private struct Orb {
        let xFrac: Double
        let speed: Double
        let size: Double
        let phase: Double
        let color: Color
    }

    private let orbs: [Orb] = [
        Orb(xFrac: 0.12, speed: 0.045, size: 4.5, phase: 0.1, color: CFTheme.cyan),
        Orb(xFrac: 0.27, speed: 0.032, size: 3.5, phase: 0.6, color: CFTheme.violet),
        Orb(xFrac: 0.44, speed: 0.055, size: 5.0, phase: 0.3, color: CFTheme.rose),
        Orb(xFrac: 0.58, speed: 0.038, size: 3.0, phase: 0.85, color: CFTheme.cyan),
        Orb(xFrac: 0.73, speed: 0.050, size: 4.2, phase: 0.22, color: CFTheme.violet),
        Orb(xFrac: 0.86, speed: 0.041, size: 3.8, phase: 0.72, color: CFTheme.rose),
        Orb(xFrac: 0.19, speed: 0.029, size: 3.0, phase: 0.48, color: .white),
        Orb(xFrac: 0.65, speed: 0.036, size: 3.2, phase: 0.15, color: .white),
        Orb(xFrac: 0.91, speed: 0.058, size: 4.0, phase: 0.93, color: CFTheme.cyan),
        Orb(xFrac: 0.35, speed: 0.044, size: 3.6, phase: 0.55, color: CFTheme.rose)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CFTheme.bg))

                // Flowing luminous aurora blobs
                let blob1 = CGPoint(
                    x: size.width * (0.20 + 0.18 * sin(t * 0.45)),
                    y: size.height * (0.14 + 0.08 * cos(t * 0.38))
                )
                let blob2 = CGPoint(
                    x: size.width * (0.82 + 0.16 * cos(t * 0.42)),
                    y: size.height * (0.22 + 0.10 * sin(t * 0.51))
                )
                let blob3 = CGPoint(
                    x: size.width * (0.52 + 0.22 * sin(t * 0.33 + 1.4)),
                    y: size.height * (0.78 + 0.12 * cos(t * 0.29))
                )

                drawGlow(context: &context, center: blob1, radius: 220, color: CFTheme.cyan.opacity(0.24))
                drawGlow(context: &context, center: blob2, radius: 210, color: CFTheme.rose.opacity(0.24))
                drawGlow(context: &context, center: blob3, radius: 260, color: CFTheme.violet.opacity(0.22))

                // Rising floating particle orbs
                for orb in orbs {
                    let progress = (t * orb.speed + orb.phase).truncatingRemainder(dividingBy: 1.0)
                    let y = size.height * (1.05 - progress * 1.15)
                    let x = size.width * orb.xFrac + sin(t * 1.1 + orb.phase * 12.0) * 16.0
                    let fade = sin(progress * .pi)
                    let rect = CGRect(x: x - orb.size / 2, y: y - orb.size / 2, width: orb.size, height: orb.size)
                    context.fill(Path(ellipseIn: rect), with: .color(orb.color.opacity(0.32 * fade)))
                }
            }
            .ignoresSafeArea()
        }
    }

    private func drawGlow(context: inout GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        let gradient = Gradient(colors: [color, color.opacity(0.0)])
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
            with: .radialGradient(gradient, center: center, startRadius: 0, endRadius: radius)
        )
    }
}

// MARK: - Live Equalizer Wave Bars
private struct LiveWaveBars: View {
    var color: Color = .white
    var barCount: Int = 5
    var maxHeight: CGFloat = 18

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 3) {
                ForEach(0..<barCount, id: \.self) { i in
                    let wave = (sin(t * 6.5 + Double(i) * 0.9) + 1.0) * 0.5
                    Capsule()
                        .fill(color)
                        .frame(width: 3, height: max(4, CGFloat(wave) * maxHeight))
                }
            }
            .frame(height: maxHeight)
        }
    }
}

// MARK: - Shimmer Text
private struct ShimmerText: View {
    let text: String
    let font: Font

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let phase = (timeline.date.timeIntervalSinceReferenceDate * 0.45).truncatingRemainder(dividingBy: 1.0)
            Text(text)
                .font(font)
                .foregroundStyle(
                    LinearGradient(
                        colors: [CFTheme.cyan, CFTheme.violet, CFTheme.rose, .white, CFTheme.cyan],
                        startPoint: UnitPoint(x: -0.6 + phase * 1.8, y: 0),
                        endPoint: UnitPoint(x: 0.6 + phase * 1.8, y: 1)
                    )
                )
        }
    }
}

// MARK: - Live Liquid Progress Wave Bar
private struct LiveWaveProgressBar: View {
    let progress: Double // 0..1

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let phase = (timeline.date.timeIntervalSinceReferenceDate * 1.4).truncatingRemainder(dividingBy: 1.0)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.09))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [CFTheme.cyan, CFTheme.violet, CFTheme.rose, CFTheme.cyan],
                                startPoint: UnitPoint(x: -0.5 + phase, y: 0.5),
                                endPoint: UnitPoint(x: 1.5 + phase, y: 0.5)
                            )
                        )
                        .frame(width: max(8, geo.size.width * CGFloat(max(0.02, min(1.0, progress)))))
                        .shadow(color: CFTheme.cyan.opacity(0.55), radius: 6)
                        .animation(.easeOut(duration: 0.2), value: progress)
                }
            }
            .frame(height: 8)
        }
    }
}

// MARK: - Shimmer Skeleton View
private struct ShimmerBlock: View {
    var height: CGFloat
    var cornerRadius: CGFloat = 12
    @State private var phase: CGFloat = -1

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color.white.opacity(0.06))
            .frame(height: height)
            .overlay(
                GeometryReader { geo in
                    LinearGradient(
                        colors: [Color.clear, Color.white.opacity(0.14), Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.65)
                    .offset(x: phase * geo.size.width)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .onAppear {
                withAnimation(.linear(duration: 1.15).repeatForever(autoreverses: false)) {
                    phase = 1.4
                }
            }
    }
}

// MARK: - Celebration Sparkle Burst
private struct SparkleBurst: View {
    @State private var expand = false

    var body: some View {
        ZStack {
            ForEach(0..<14, id: \.self) { i in
                let angle = Double(i) * (360.0 / 14.0)
                Circle()
                    .fill(i.isMultiple(of: 3) ? CFTheme.cyan : (i.isMultiple(of: 2) ? CFTheme.green : CFTheme.rose))
                    .frame(width: expand ? 3 : 7, height: expand ? 3 : 7)
                    .offset(y: expand ? -40 : -8)
                    .rotationEffect(.degrees(angle))
                    .opacity(expand ? 0 : 1)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.85)) {
                expand = true
            }
        }
    }
}

// MARK: - UIKit Share Sheet
private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Main Content View
struct ContentView: View {
    @AppStorage("clipflow_use_pc_server") private var usePCServer = false
    @AppStorage("clipflow_server_url") private var serverURL = "http://192.168.1.8:8765"

    @State private var activeTab = 0 // 0 = Download HD, 1 = Enhance & Share
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var pickedMovieURL: URL?
    @State private var pickedMovieName: String = ""
    @State private var enhancePreset: EnhancePreset = .uhd4k
    @State private var enhanceStrength: EnhanceStrength = .crisp
    @State private var enhanceFps: EnhanceFps = .fps120
    @State private var isEnhancing = false
    @State private var enhancePercent: Double = 0
    @State private var enhanceStage = ""
    @State private var enhanceError: String?
    @State private var enhanceResult: EnhanceResult?
    @State private var showShareSheet = false

    @State private var appear = false
    @State private var pulse = false
    @State private var iconFloat = false
    @State private var linkText = ""
    @FocusState private var isUrlFocused: Bool

    @State private var isFetching = false
    @State private var isDownloading = false
    @State private var statusText = ""
    @State private var speedText = ""
    @State private var etaText = ""
    @State private var progressPercent: Double = 0
    @State private var errorMessage: String?
    @State private var successMessage: String?
    @State private var showBurst = false
    @State private var checkBounce = false

    @State private var video: VideoInfoResponse?
    @State private var selectedOption: QualityOption?
    @State private var selectedContainer = "mp4"
    @State private var showSettingsSheet = false
    @State private var recentDownloads: [SessionDownload] = []

    @Namespace private var optionNS
    @Namespace private var containerNS
    @Namespace private var tabNS

    var body: some View {
        NavigationStack {
            ZStack {
                LiveAuroraBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        headerRow
                            .opacity(appear ? 1 : 0)
                            .offset(y: appear ? 0 : -14)

                        modeTabsRow
                            .opacity(appear ? 1 : 0)

                        if activeTab == 1 {
                            enhanceStudioView
                                .transition(.asymmetric(
                                    insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .opacity
                                ))
                        } else {
                            heroSection
                                .opacity(appear ? 1 : 0)
                                .offset(y: appear ? 0 : 16)

                            urlInputCard
                                .opacity(appear ? 1 : 0)
                                .scaleEffect(appear ? 1 : 0.95)

                            platformChipsRow
                                .opacity(appear ? 1 : 0)

                            if let err = errorMessage {
                                statusBanner(text: err, tint: CFTheme.rose, icon: "exclamationmark.triangle.fill")
                                    .transition(.move(edge: .top).combined(with: .opacity))
                            }

                            if isFetching {
                                fetchingSkeletonCard
                                    .transition(.scale(scale: 0.96).combined(with: .opacity))
                            } else if let v = video {
                                previewCard(v)
                                    .transition(.asymmetric(
                                        insertion: .move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.96)),
                                        removal: .opacity
                                    ))
                            }

                            if !recentDownloads.isEmpty {
                                recentSection
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                        }

                        footerNote
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 36)
                }
            }
            .onTapGesture { isUrlFocused = false }
            .sheet(isPresented: $showSettingsSheet) {
                settingsSheet
            }
            .sheet(isPresented: $showShareSheet) {
                if let res = enhanceResult {
                    ShareSheet(items: [res.outputURL])
                }
            }
            .onChange(of: selectedPhotoItem) { newItem in
                guard let newItem else { return }
                Task {
                    do {
                        if let movie = try await newItem.loadTransferable(type: PickedMovie.self) {
                            await MainActor.run {
                                Haptics.tap(.medium)
                                pickedMovieURL = movie.url
                                pickedMovieName = movie.url.lastPathComponent
                                enhanceResult = nil
                                enhanceError = nil
                            }
                        }
                    } catch {
                        await MainActor.run {
                            enhanceError = "Could not load video from Photos: \(error.localizedDescription)"
                        }
                    }
                }
            }
            .onAppear {
                withAnimation(.spring(response: 0.65, dampingFraction: 0.80)) {
                    appear = true
                }
                withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                    pulse = true
                }
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                    iconFloat = true
                }
            }
        }
    }

    // MARK: Mode Tabs
    private var modeTabsRow: some View {
        HStack(spacing: 4) {
            ForEach([(0, "Download HD", "arrow.down.circle"), (1, "Enhance & Share", "wand.and.stars")], id: \.0) { idx, label, icon in
                let isSel = activeTab == idx
                Button {
                    Haptics.tap(.light)
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                        activeTab = idx
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: icon)
                            .font(.system(size: 13.5, weight: .bold))
                        Text(label)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(isSel ? .white : CFTheme.textDim)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        ZStack {
                            if isSel {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(CFTheme.ctaGradient)
                                    .matchedGeometryEffect(id: "modeTabPill", in: tabNS)
                            }
                        }
                    )
                }
            }
        }
        .padding(4)
        .background(CFTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(CFTheme.border))
    }

    // MARK: Enhance & Share Studio (100% On-Device iPhone)
    private var enhanceStudioView: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Master Before")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                ShimmerText(
                    text: "You Upload.",
                    font: .system(size: 33, weight: .heavy, design: .rounded)
                )
                Text("Lanczos 2K/4K upscaling, anti-blur sharpening & 60/120fps encoding right on your iPhone — share straight to TikTok, WhatsApp Status, or AirDrop.")
                    .font(.subheadline)
                    .foregroundStyle(CFTheme.textDim)
            }

            PhotosPicker(selection: $selectedPhotoItem, matching: .videos) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(CFTheme.auroraGradient)
                            .frame(width: 48, height: 48)
                        Image(systemName: pickedMovieURL == nil ? "plus.circle.fill" : "film.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(pickedMovieURL == nil ? "Choose Video from Photos" : "Video Ready (Tap to Change)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                        Text(pickedMovieURL == nil ? "MP4 / MOV · Processed 100% on-device" : pickedMovieName)
                            .font(.caption)
                            .foregroundStyle(CFTheme.textDim)
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundStyle(CFTheme.textDim)
                }
                .padding(16)
                .background(CFTheme.card)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(pickedMovieURL != nil ? CFTheme.cyan.opacity(0.6) : CFTheme.border, lineWidth: 1.2)
                )
            }

            Text("PLATFORM PRESET")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(CFTheme.textDim)

            VStack(spacing: 9) {
                ForEach(EnhancePreset.allCases) { preset in
                    let isSel = enhancePreset == preset
                    Button {
                        Haptics.tap(.light)
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                            enhancePreset = preset
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(preset.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                Text(preset.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(CFTheme.textDim)
                            }
                            Spacer()
                            badge(
                                preset.badge,
                                color: preset == .whatsapp ? CFTheme.green : (preset == .qhd2k ? CFTheme.amber : (preset == .uhd4k ? CFTheme.violet : CFTheme.cyan))
                            )
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(Color.white.opacity(isSel ? 0.10 : 0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isSel ? AnyShapeStyle(CFTheme.auroraGradient) : AnyShapeStyle(CFTheme.border), lineWidth: isSel ? 1.5 : 1)
                        )
                    }
                    .buttonStyle(SpringScaleStyle())
                }
            }

            HStack {
                Text("STRENGTH")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(CFTheme.textDim)
                Spacer()
                HStack(spacing: 2) {
                    ForEach(EnhanceStrength.allCases) { st in
                        let isOn = enhanceStrength == st
                        Button {
                            Haptics.tap(.light)
                            enhanceStrength = st
                        } label: {
                            Text(st.label)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(isOn ? .white : CFTheme.textDim)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(isOn ? CFTheme.violet.opacity(0.7) : Color.clear)
                                .clipShape(Capsule())
                        }
                    }
                }
                .padding(3)
                .background(Color.black.opacity(0.38))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(CFTheme.border))
            }

            HStack {
                Text("FRAME RATE")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(CFTheme.textDim)
                Spacer()
                HStack(spacing: 2) {
                    ForEach(EnhanceFps.allCases) { fp in
                        let isOn = enhanceFps == fp
                        Button {
                            Haptics.tap(.light)
                            enhanceFps = fp
                        } label: {
                            Text(fp.label)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(isOn ? Color(red: 30 / 255, green: 18 / 255, blue: 0) : CFTheme.textDim)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(isOn ? CFTheme.amber : Color.clear)
                                .clipShape(Capsule())
                        }
                    }
                }
                .padding(3)
                .background(Color.black.opacity(0.38))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(CFTheme.border))
            }

            if let err = enhanceError {
                statusBanner(text: err, tint: CFTheme.rose, icon: "exclamationmark.triangle.fill")
            }

            if isEnhancing {
                HStack(spacing: 14) {
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.10), lineWidth: 5)
                        Circle()
                            .trim(from: 0, to: CGFloat(max(0.03, min(1.0, enhancePercent / 100.0))))
                            .stroke(CFTheme.auroraGradient, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Text("\(Int(enhancePercent))%")
                            .font(.system(size: 12, weight: .heavy).monospacedDigit())
                            .foregroundStyle(.white)
                    }
                    .frame(width: 54, height: 54)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text(enhanceStage)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                            LiveWaveBars(color: CFTheme.cyan, barCount: 4, maxHeight: 12)
                        }
                        LiveWaveProgressBar(progress: enhancePercent / 100.0)
                    }
                }
                .padding(14)
                .background(Color.black.opacity(0.38))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(CFTheme.cyan.opacity(0.35)))
            } else if let res = enhanceResult {
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        ZStack {
                            SparkleBurst()
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 30))
                                .foregroundStyle(CFTheme.green)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Enhanced (\(res.summaryLabel))!")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(CFTheme.green)
                            Text("\(res.originalSizeLabel) → \(res.outputSizeLabel) · Saved to \(res.savedDestination)")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.88))
                        }
                        Spacer()
                    }
                    Button {
                        Haptics.tap(.medium)
                        showShareSheet = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.up.fill")
                            Text("Share to TikTok / WhatsApp / Anywhere")
                                .fontWeight(.bold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(CFTheme.ctaGradient)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    .buttonStyle(SpringScaleStyle())
                }
                .padding(14)
                .background(CFTheme.green.opacity(0.11))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(CFTheme.green.opacity(0.35)))
            } else {
                Button {
                    guard let src = pickedMovieURL else { return }
                    Haptics.tap(.heavy)
                    Task { await runEnhance(sourceURL: src) }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "wand.and.stars")
                        Text("Enhance \(enhancePreset.badge) · \(enhanceFps.label)")
                            .fontWeight(.bold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(CFTheme.ctaGradient)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .opacity(pickedMovieURL == nil ? 0.55 : 1.0)
                }
                .buttonStyle(SpringScaleStyle())
                .disabled(pickedMovieURL == nil)
            }
        }
    }

    private func runEnhance(sourceURL: URL) async {
        enhanceError = nil
        enhanceResult = nil
        isEnhancing = true
        enhancePercent = 2
        enhanceStage = "Starting..."
        defer { isEnhancing = false }

        do {
            let res = try await IOSEnhancerEngine.enhanceVideo(
                sourceURL: sourceURL,
                preset: enhancePreset,
                strength: enhanceStrength,
                fpsChoice: enhanceFps
            ) { pct, stage in
                enhancePercent = pct
                enhanceStage = stage
            }
            Haptics.notify(.success)
            withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                enhanceResult = res
            }
        } catch {
            Haptics.notify(.error)
            enhanceError = error.localizedDescription
        }
    }

    // MARK: Header
    private var headerRow: some View {
        HStack(spacing: 12) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(CFTheme.auroraGradient)
                        .frame(width: 44, height: 44)
                        .shadow(color: CFTheme.violet.opacity(pulse ? 0.72 : 0.35), radius: pulse ? 16 : 8, y: 4)
                    Image(systemName: "arrow.down.to.line.compact")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                        .offset(y: iconFloat ? 1.5 : -1.5)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("ClipFlow")
                        .font(.system(size: 21, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text(usePCServer ? "PC SERVER MODE" : "STANDALONE · NO PC")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(usePCServer ? CFTheme.amber : CFTheme.cyan)
                }
            }

            Spacer()

            Button {
                Haptics.tap(.light)
                showSettingsSheet = true
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(usePCServer ? CFTheme.amber : CFTheme.green)
                        .frame(width: 7, height: 7)
                        .scaleEffect(pulse ? 1.25 : 0.85)
                    Text(usePCServer ? "PC" : "Direct")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 13))
                        .foregroundStyle(CFTheme.textDim)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(CFTheme.card)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(CFTheme.border, lineWidth: 1))
            }
            .buttonStyle(SpringScaleStyle())
        }
    }

    // MARK: Hero
    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Circle()
                    .fill(CFTheme.green)
                    .frame(width: 7, height: 7)
                    .scaleEffect(pulse ? 1.3 : 0.8)
                    .opacity(pulse ? 1.0 : 0.5)
                Text("Works Instantly · No Wi-Fi Host Needed")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.06))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.11)))

            VStack(alignment: .leading, spacing: 1) {
                Text("Download in")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                ShimmerText(
                    text: "Zero-Drop HD.",
                    font: .system(size: 35, weight: .heavy, design: .rounded)
                )
            }

            Text("Paste any public TikTok, Instagram Reel, or X video link — saves watermark-free directly to your iPhone Photos.")
                .font(.subheadline)
                .foregroundStyle(CFTheme.textDim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: URL Input Card (with live rotating gradient border!)
    private var urlInputCard: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let angle = (timeline.date.timeIntervalSinceReferenceDate * 65.0).truncatingRemainder(dividingBy: 360.0)
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "link")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(isUrlFocused ? CFTheme.cyan : CFTheme.textDim)

                    TextField("Paste TikTok, Instagram or X link...", text: $linkText)
                        .focused($isUrlFocused)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .submitLabel(.go)
                        .foregroundStyle(.white)
                        .onSubmit {
                            if !linkText.trimmingCharacters(in: .whitespaces).isEmpty {
                                Task { await fetchInfo() }
                            }
                        }

                    if !linkText.isEmpty {
                        Button {
                            Haptics.tap(.light)
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                linkText = ""
                                errorMessage = nil
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(CFTheme.textDim)
                        }
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
                .background(Color.black.opacity(0.45))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(
                            AngularGradient(
                                colors: [CFTheme.cyan, CFTheme.violet, CFTheme.rose, CFTheme.cyan],
                                center: .center,
                                angle: .degrees(angle)
                            ),
                            lineWidth: isUrlFocused ? 2.0 : 1.0
                        )
                        .opacity(isUrlFocused ? 1.0 : 0.45)
                )

                HStack(spacing: 10) {
                    Button {
                        Haptics.tap(.medium)
                        if let pasted = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                           !pasted.isEmpty {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                linkText = pasted
                            }
                            if pasted.lowercased().contains("http") {
                                isUrlFocused = false
                                Task { await fetchInfo() }
                            }
                        } else {
                            withAnimation { errorMessage = "Clipboard is empty — copy a video link first." }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.on.clipboard.fill")
                                .font(.system(size: 14))
                            Text("Paste")
                                .font(.subheadline.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.white.opacity(0.08))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(CFTheme.border))
                    }
                    .buttonStyle(SpringScaleStyle())

                    Button {
                        Haptics.tap(.medium)
                        isUrlFocused = false
                        Task { await fetchInfo() }
                    } label: {
                        HStack(spacing: 8) {
                            if isFetching {
                                LiveWaveBars(color: .white, barCount: 4, maxHeight: 15)
                            } else {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 14, weight: .bold))
                            }
                            Text(isFetching ? "Scanning..." : "Fetch Video")
                                .font(.subheadline.weight(.bold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(CFTheme.ctaGradient)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .shadow(color: CFTheme.rose.opacity(0.42), radius: 14, y: 6)
                    }
                    .buttonStyle(SpringScaleStyle())
                    .disabled(isFetching || linkText.trimmingCharacters(in: .whitespaces).isEmpty)
                    .opacity((isFetching || linkText.trimmingCharacters(in: .whitespaces).isEmpty) ? 0.65 : 1)
                }
            }
            .padding(14)
            .background(CFTheme.card)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.11)))
            .shadow(color: Color.black.opacity(0.45), radius: 26, y: 12)
        }
    }

    // MARK: Platform Chips
    private var platformChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("TikTok HD (No WM)", dot: CFTheme.cyan)
                chip("Instagram Reels", dot: CFTheme.rose)
                chip("X / Twitter", dot: CFTheme.amber)
                chip("MP3 Audio", dot: CFTheme.violet)
            }
        }
    }

    private func chip(_ title: String, dot: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(dot).frame(width: 6, height: 6)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(CFTheme.textDim)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.05))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(CFTheme.border))
    }

    // MARK: Fetching Skeleton
    private var fetchingSkeletonCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                LiveWaveBars(color: CFTheme.cyan, barCount: 5, maxHeight: 16)
                Text("Extracting original watermark-free stream...")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CFTheme.cyan)
            }
            HStack(spacing: 12) {
                ShimmerBlock(height: 118, cornerRadius: 14).frame(width: 90)
                VStack(alignment: .leading, spacing: 10) {
                    ShimmerBlock(height: 18, cornerRadius: 8).frame(width: 130)
                    ShimmerBlock(height: 20, cornerRadius: 8)
                    ShimmerBlock(height: 14, cornerRadius: 6).frame(width: 100)
                }
            }
            ShimmerBlock(height: 54, cornerRadius: 13)
            ShimmerBlock(height: 54, cornerRadius: 13)
        }
        .padding(16)
        .background(CFTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(CFTheme.border))
    }

    // MARK: Preview Card
    private func previewCard(_ v: VideoInfoResponse) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 13) {
                ZStack(alignment: .bottomTrailing) {
                    if let thumb = v.thumbnail,
                       let thumbURL = resolvedThumbnailURL(thumb) {
                        AsyncImage(url: thumbURL) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().scaledToFill()
                            default:
                                ShimmerBlock(height: 132, cornerRadius: 14)
                            }
                        }
                        .frame(width: 96, height: 132)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    } else {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.black.opacity(0.45))
                            .frame(width: 96, height: 132)
                            .overlay(Image(systemName: "play.fill").foregroundStyle(.white.opacity(0.5)))
                    }

                    if let dur = v.durationString, !dur.isEmpty {
                        Text(dur)
                            .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.75))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                            .padding(6)
                    }
                }
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.14)))
                .shadow(color: Color.black.opacity(0.45), radius: 12, y: 6)

                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        badge(v.platform, color: v.platform == "Instagram" ? CFTheme.rose : CFTheme.cyan)
                        if let res = v.streamSummary?.maxResolutionLabel, !res.isEmpty {
                            badge(res, color: CFTheme.violet)
                        }
                        if let fps = v.streamSummary?.maxFps {
                            badge("\(fps)fps", color: CFTheme.amber)
                        }
                    }

                    if v.watermarkFree == true {
                        badge("No Watermark", color: CFTheme.green, icon: "checkmark.seal.fill")
                    }

                    Text(v.title)
                        .font(.system(size: 15.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(2)

                    Text(v.uploader)
                        .font(.caption)
                        .foregroundStyle(CFTheme.textDim)
                }
            }

            if usePCServer {
                HStack {
                    Text("CONTAINER")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(CFTheme.textDim)
                    Spacer()
                    HStack(spacing: 2) {
                        ForEach([("mp4", "MP4"), ("auto", "Auto"), ("mkv", "MKV")], id: \.0) { id, label in
                            let isOn = selectedContainer == id
                            Button {
                                Haptics.tap(.light)
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                                    selectedContainer = id
                                }
                            } label: {
                                Text(label)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(isOn ? .white : CFTheme.textDim)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        ZStack {
                                            if isOn {
                                                Capsule()
                                                    .fill(CFTheme.violet.opacity(0.65))
                                                    .matchedGeometryEffect(id: "containerPill", in: containerNS)
                                            }
                                        }
                                    )
                            }
                        }
                    }
                    .padding(3)
                    .background(Color.black.opacity(0.38))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(CFTheme.border))
                }
            }

            // Quality Option Cards with gliding selection border
            VStack(spacing: 9) {
                ForEach(v.options) { opt in
                    let isSel = selectedOption?.id == opt.id
                    Button {
                        Haptics.tap(.light)
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.75)) {
                            selectedOption = opt
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: opt.type == "audio" ? "waveform" : "film.stack")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(isSel ? (opt.type == "audio" ? CFTheme.cyan : CFTheme.violet) : CFTheme.textDim)
                                .frame(width: 34, height: 34)
                                .background(Color.white.opacity(isSel ? 0.12 : 0.05))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(opt.label)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                Text(opt.detail)
                                    .font(.caption2)
                                    .foregroundStyle(CFTheme.textDim)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if !opt.badge.isEmpty {
                                badge(opt.badge, color: opt.type == "audio" ? CFTheme.violet : CFTheme.cyan)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .background(
                            ZStack {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.white.opacity(isSel ? 0.09 : 0.035))
                                if isSel {
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(CFTheme.auroraGradient, lineWidth: 1.6)
                                        .matchedGeometryEffect(id: "selectedOptBorder", in: optionNS)
                                } else {
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(CFTheme.border, lineWidth: 1)
                                }
                            }
                        )
                    }
                    .buttonStyle(SpringScaleStyle())
                }
            }

            if isDownloading {
                downloadingProgressCard
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            } else if let okMsg = successMessage {
                successCard(okMsg)
                    .transition(.scale(scale: 0.94).combined(with: .opacity))
            } else {
                Button {
                    Haptics.tap(.heavy)
                    Task { await runDownload(video: v) }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 19, weight: .bold))
                        Text("Download \(selectedOption?.label ?? "")")
                            .font(.system(size: 15.5, weight: .bold, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(CFTheme.ctaGradient)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: CFTheme.violet.opacity(0.48), radius: 16, y: 7)
                }
                .buttonStyle(SpringScaleStyle())
            }
        }
        .padding(16)
        .background(CFTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.12)))
        .shadow(color: Color.black.opacity(0.5), radius: 28, y: 14)
    }

    // MARK: Live Downloading Progress Ring + Liquid Wave Bar
    private var downloadingProgressCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: CGFloat(max(0.03, min(1.0, progressPercent / 100.0))))
                    .stroke(CFTheme.auroraGradient, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.2), value: progressPercent)
                Text("\(Int(progressPercent))%")
                    .font(.system(size: 12, weight: .heavy).monospacedDigit())
                    .foregroundStyle(.white)
            }
            .frame(width: 54, height: 54)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(statusText)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    LiveWaveBars(color: CFTheme.cyan, barCount: 4, maxHeight: 12)
                }
                let meta = [speedText, etaText.isEmpty ? "" : "ETA \(etaText)"]
                    .filter { !$0.isEmpty }
                    .joined(separator: " · ")
                Text(meta.isEmpty ? "Saving original stream directly..." : meta)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(CFTheme.textDim)
                LiveWaveProgressBar(progress: progressPercent / 100.0)
            }
        }
        .padding(14)
        .background(Color.black.opacity(0.38))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(CFTheme.cyan.opacity(0.35)))
    }

    // MARK: Success Celebration
    private func successCard(_ msg: String) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    if showBurst { SparkleBurst() }
                    Circle()
                        .fill(CFTheme.green.opacity(0.22))
                        .frame(width: 44, height: 44)
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(CFTheme.green)
                        .scaleEffect(checkBounce ? 1.0 : 0.35)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saved Successfully!")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(CFTheme.green)
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.88))
                }
                Spacer()
            }

            HStack(spacing: 10) {
                Button {
                    Haptics.tap(.light)
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        successMessage = nil
                        showBurst = false
                        video = nil
                        linkText = ""
                    }
                } label: {
                    Text("New Link")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Color.white.opacity(0.10))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(SpringScaleStyle())

                Button {
                    Haptics.tap(.light)
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        successMessage = nil
                        showBurst = false
                    }
                } label: {
                    Text("Another Format")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(CFTheme.green)
                        .foregroundStyle(Color(red: 5 / 255, green: 46 / 255, blue: 22 / 255))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(SpringScaleStyle())
            }
        }
        .padding(14)
        .background(CFTheme.green.opacity(0.11))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(CFTheme.green.opacity(0.35)))
    }

    // MARK: Recent Session Strip
    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("RECENT DOWNLOADS")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(CFTheme.textDim)

            ForEach(recentDownloads) { item in
                HStack(spacing: 12) {
                    if let t = item.thumbnailURL {
                        AsyncImage(url: t) { img in
                            img.resizable().scaledToFill()
                        } placeholder: {
                            Color.white.opacity(0.06)
                        }
                        .frame(width: 46, height: 46)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    } else {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                            .frame(width: 46, height: 46)
                            .overlay(Image(systemName: "play.fill").foregroundStyle(.white.opacity(0.6)))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("\(item.platform) · \(item.quality) · \(item.destination)")
                            .font(.caption2)
                            .foregroundStyle(CFTheme.textDim)
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(CFTheme.green)
                }
                .padding(10)
                .background(CFTheme.card)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(CFTheme.border))
            }
        }
    }

    // MARK: Settings Sheet
    private var settingsSheet: some View {
        NavigationStack {
            ZStack {
                CFTheme.bg.ignoresSafeArea()
                Form {
                    Section {
                        Toggle("Use Optional PC Server (Wi-Fi)", isOn: $usePCServer)
                            .tint(CFTheme.cyan)
                        if usePCServer {
                            TextField("http://192.168.1.8:8765", text: $serverURL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                        }
                    } header: {
                        Text("Download Engine")
                    } footer: {
                        Text(usePCServer
                             ? "PC mode connects to Start-Mobile.bat for YouTube 2K/4K/120fps and cookie-backed Instagram downloads."
                             : "Standalone mode works instantly on iPhone with ZERO PC or Wi-Fi hosting (TikTok HD no-watermark, X/Twitter, and public Instagram reels).")
                    }
                    .listRowBackground(CFTheme.cardSolid)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showSettingsSheet = false }
                        .fontWeight(.bold)
                        .foregroundStyle(CFTheme.cyan)
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: Helpers
    private var footerNote: some View {
        Text(usePCServer
             ? "Connected via Optional PC Server Mode. Videos save to iPhone Photos & Files → ClipFlow."
             : "100% Standalone · No PC needed. Videos save straight to iPhone Photos & MP3s to Files → ClipFlow.")
            .font(.caption2)
            .foregroundStyle(CFTheme.textDim.opacity(0.75))
            .frame(maxWidth: .infinity, alignment: .center)
            .multilineTextAlignment(.center)
            .padding(.top, 6)
    }

    private func resolvedThumbnailURL(_ raw: String) -> URL? {
        if raw.hasPrefix("http") { return URL(string: raw) }
        return URL(string: "\(ApiClient.normalizedBase(serverURL))\(raw)")
    }

    private func safeFilename(title: String, ext: String) -> String {
        let cleaned = title
            .replacingOccurrences(of: #"[^A-Za-z0-9 _\-]"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .prefix(48)
        let base = cleaned.isEmpty ? "ClipFlow_Video" : String(cleaned)
        let stamp = Int(Date().timeIntervalSince1970) % 100_000
        return "\(base)_\(stamp).\(ext)"
    }

    private func badge(_ text: String, color: Color, icon: String? = nil) -> some View {
        HStack(spacing: 4) {
            if let icon = icon {
                Image(systemName: icon).font(.system(size: 9.5))
            }
            Text(text).font(.system(size: 10, weight: .bold))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(color.opacity(0.16))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(color.opacity(0.34), lineWidth: 0.7))
    }

    private func statusBanner(text: String, tint: Color, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(text).font(.caption.weight(.medium)).foregroundStyle(.white)
            Spacer()
            Button {
                withAnimation { errorMessage = nil }
            } label: {
                Image(systemName: "xmark").font(.caption.bold()).foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(13)
        .background(tint.opacity(0.16))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(tint.opacity(0.4)))
    }

    // MARK: Actions
    private func fetchInfo() async {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
            errorMessage = nil
            successMessage = nil
            showBurst = false
            isFetching = true
            video = nil
        }
        do {
            let info: VideoInfoResponse
            if usePCServer {
                info = try await ApiClient.fetchInfo(serverBase: serverURL, videoURL: linkText)
            } else {
                info = try await DirectExtractor.extract(rawURL: linkText)
            }
            Haptics.notify(.success)
            withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) {
                isFetching = false
                video = info
                selectedOption = info.options.first
            }
        } catch {
            Haptics.notify(.error)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                isFetching = false
                errorMessage = error.localizedDescription
            }
        }
    }

    private func runDownload(video: VideoInfoResponse) async {
        guard let opt = selectedOption else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
            errorMessage = nil
            successMessage = nil
            showBurst = false
            checkBounce = false
            isDownloading = true
            progressPercent = 2
            statusText = "Starting..."
            speedText = ""
            etaText = ""
        }

        do {
            let localURL: URL
            if let directStr = opt.directURL, let remoteURL = URL(string: directStr) {
                let ext = opt.fileExt ?? (opt.type == "audio" ? "mp3" : "mp4")
                let fname = safeFilename(title: video.title, ext: ext)
                statusText = "Downloading..."
                let downloader = StreamDownloader()
                localURL = try await downloader.download(from: remoteURL, saveAs: fname) { pct, speed, eta in
                    progressPercent = pct
                    speedText = speed
                    etaText = eta
                }
            } else {
                // Optional PC server fallback path
                let jobId = try await ApiClient.startDownload(
                    serverBase: serverURL,
                    video: video,
                    option: opt,
                    container: selectedContainer
                )
                var downloadedLocal: URL?
                while true {
                    try await Task.sleep(nanoseconds: 450_000_000)
                    let job = try await ApiClient.pollProgress(serverBase: serverURL, jobId: jobId)
                    progressPercent = max(2, min(100, job.percent))
                    statusText = job.stage
                    speedText = job.speed ?? ""
                    etaText = job.eta ?? ""

                    if job.status == "error" {
                        throw ApiClient.ClientError.serverMessage(job.error ?? "Download failed.")
                    }
                    if job.status == "done", let dl = job.downloadUrl, let fname = job.filename {
                        statusText = "Saving to iPhone..."
                        downloadedLocal = try await ApiClient.downloadFile(
                            serverBase: serverURL,
                            relativeDownloadURL: dl,
                            filename: fname
                        )
                        break
                    }
                }
                guard let resolved = downloadedLocal else {
                    throw ApiClient.ClientError.invalidResponse
                }
                localURL = resolved
            }

            let savedPlace: String
            if opt.type == "video" && localURL.pathExtension.lowercased() == "mp4" {
                try await PhotosSaver.saveVideoToPhotos(fileURL: localURL)
                savedPlace = "Photos"
            } else {
                savedPlace = "Files → ClipFlow"
            }

            let thumbURL = video.thumbnail.flatMap { resolvedThumbnailURL($0) }
            Haptics.notify(.success)
            withAnimation(.spring(response: 0.45, dampingFraction: 0.68)) {
                isDownloading = false
                successMessage = "Saved to iPhone \(savedPlace)!"
                showBurst = true
                checkBounce = true
                recentDownloads.insert(
                    SessionDownload(
                        title: video.title,
                        platform: video.platform,
                        quality: opt.label,
                        destination: savedPlace,
                        thumbnailURL: thumbURL
                    ),
                    at: 0
                )
            }
        } catch {
            Haptics.notify(.error)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                isDownloading = false
                errorMessage = error.localizedDescription
            }
        }
    }
}

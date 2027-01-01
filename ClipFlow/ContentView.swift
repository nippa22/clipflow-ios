import SwiftUI
import UIKit

// MARK: - Design Tokens
private enum CFTheme {
    static let bg = Color(red: 6 / 255, green: 7 / 255, blue: 12 / 255)
    static let card = Color(red: 17 / 255, green: 20 / 255, blue: 31 / 255).opacity(0.78)
    static let cardSolid = Color(red: 18 / 255, green: 21 / 255, blue: 33 / 255)
    static let border = Color.white.opacity(0.10)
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

// MARK: - Recent Item
private struct SessionDownload: Identifiable {
    let id = UUID()
    let title: String
    let platform: String
    let quality: String
    let destination: String
    let thumbnailURL: URL?
}

// MARK: - Tactile Press Button Style
private struct SpringScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.955 : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

// MARK: - Animated Aurora Background
private struct AuroraBackgroundView: View {
    @State private var drift = false

    var body: some View {
        ZStack {
            CFTheme.bg.ignoresSafeArea()

            Circle()
                .fill(CFTheme.cyan.opacity(0.22))
                .frame(width: 340, height: 340)
                .blur(radius: 95)
                .offset(x: drift ? -90 : -150, y: drift ? -240 : -310)

            Circle()
                .fill(CFTheme.rose.opacity(0.22))
                .frame(width: 320, height: 320)
                .blur(radius: 95)
                .offset(x: drift ? 130 : 170, y: drift ? -190 : -260)

            Circle()
                .fill(CFTheme.violet.opacity(0.18))
                .frame(width: 380, height: 380)
                .blur(radius: 110)
                .offset(x: drift ? 40 : -60, y: drift ? 280 : 340)

            LinearGradient(
                colors: [Color.clear, CFTheme.bg.opacity(0.65)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 7.5).repeatForever(autoreverses: true)) {
                drift.toggle()
            }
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
                        colors: [Color.clear, Color.white.opacity(0.12), Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.65)
                    .offset(x: phase * geo.size.width)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .onAppear {
                withAnimation(.linear(duration: 1.25).repeatForever(autoreverses: false)) {
                    phase = 1.4
                }
            }
    }
}

// MARK: - Success Sparkle Burst
private struct SparkleBurst: View {
    @State private var expand = false

    var body: some View {
        ZStack {
            ForEach(0..<10, id: \.self) { i in
                let angle = Double(i) * (360.0 / 10.0)
                Circle()
                    .fill(i.isMultiple(of: 3) ? CFTheme.cyan : (i.isMultiple(of: 2) ? CFTheme.green : CFTheme.rose))
                    .frame(width: expand ? 3 : 7, height: expand ? 3 : 7)
                    .offset(y: expand ? -34 : -10)
                    .rotationEffect(.degrees(angle))
                    .opacity(expand ? 0 : 1)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.75)) {
                expand = true
            }
        }
    }
}

// MARK: - Main Content View
struct ContentView: View {
    @AppStorage("clipflow_server_url") private var serverURL = "http://192.168.1.8:8765"

    @State private var appear = false
    @State private var pulseDot = false
    @State private var shimmerAngle: Double = 0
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
    @State private var showServerSheet = false
    @State private var serverOnline: Bool?
    @State private var recentDownloads: [SessionDownload] = []

    @Namespace private var optionNS
    @Namespace private var containerNS

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackgroundView()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        headerRow
                            .opacity(appear ? 1 : 0)
                            .offset(y: appear ? 0 : -12)

                        heroSection
                            .opacity(appear ? 1 : 0)
                            .offset(y: appear ? 0 : 14)

                        urlInputCard
                            .opacity(appear ? 1 : 0)
                            .scaleEffect(appear ? 1 : 0.96)

                        platformChipsRow
                            .opacity(appear ? 1 : 0)

                        if let err = errorMessage {
                            statusBanner(text: err, tint: CFTheme.rose, icon: "exclamationmark.triangle.fill")
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }

                        if isFetching {
                            fetchingSkeletonCard
                                .transition(.scale(scale: 0.97).combined(with: .opacity))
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

                        footerNote
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 34)
                }
            }
            .onTapGesture { isUrlFocused = false }
            .sheet(isPresented: $showServerSheet, onDismiss: {
                Task { await checkServerHealth() }
            }) {
                serverSettingsSheet
            }
            .onAppear {
                withAnimation(.spring(response: 0.65, dampingFraction: 0.82)) {
                    appear = true
                }
                withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                    pulseDot = true
                }
                withAnimation(.linear(duration: 6).repeatForever(autoreverses: false)) {
                    shimmerAngle = 360
                }
                Task { await checkServerHealth() }
            }
        }
    }

    // MARK: Header
    private var headerRow: some View {
        HStack(spacing: 12) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(CFTheme.auroraGradient)
                        .frame(width: 42, height: 42)
                        .shadow(color: CFTheme.violet.opacity(0.55), radius: 12, y: 5)
                    Image(systemName: "arrow.down.to.line.compact")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("ClipFlow")
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text("PRO HD STUDIO")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(CFTheme.cyan)
                }
            }

            Spacer()

            Button {
                Haptics.tap(.light)
                showServerSheet = true
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(serverOnline == true ? CFTheme.green : (serverOnline == false ? CFTheme.rose : CFTheme.amber))
                        .frame(width: 7, height: 7)
                        .shadow(color: (serverOnline == true ? CFTheme.green : CFTheme.amber).opacity(0.9), radius: 5)
                    Text(serverOnline == true ? "PC Live" : "Server")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                    Image(systemName: "gearshape.fill")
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
                    .scaleEffect(pulseDot ? 1.25 : 0.85)
                    .opacity(pulseDot ? 1.0 : 0.55)
                Text("No Watermark · 2K / 4K · 60 / 120fps")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.88))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.06))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 1))

            VStack(alignment: .leading, spacing: 2) {
                Text("Download in")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                Text("Zero-Drop HD.")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(CFTheme.auroraGradient)
            }

            Text("Paste any public TikTok or Instagram link to save original untouched quality straight to your iPhone Photos.")
                .font(.subheadline)
                .foregroundStyle(CFTheme.textDim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: URL Input Card
    private var urlInputCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "link")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(isUrlFocused ? CFTheme.cyan : CFTheme.textDim)
                    .animation(.easeInOut(duration: 0.2), value: isUrlFocused)

                TextField("Paste TikTok or Instagram link...", text: $linkText)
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
            .background(Color.black.opacity(0.42))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(
                        isUrlFocused
                            ? AnyShapeStyle(AngularGradient(
                                colors: [CFTheme.cyan, CFTheme.violet, CFTheme.rose, CFTheme.cyan],
                                center: .center,
                                angle: .degrees(shimmerAngle)
                            ))
                            : AnyShapeStyle(CFTheme.border),
                        lineWidth: isUrlFocused ? 1.8 : 1
                    )
            )

            HStack(spacing: 10) {
                Button {
                    Haptics.tap(.medium)
                    if let pasted = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !pasted.isEmpty {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            linkText = pasted
                        }
                        if pasted.lowercased().hasPrefix("http") {
                            isUrlFocused = false
                            Task { await fetchInfo() }
                        }
                    } else {
                        withAnimation { errorMessage = "Your clipboard is empty." }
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
                            ProgressView().tint(.white).scaleEffect(0.9)
                        } else {
                            Image(systemName: "sparkles")
                                .font(.system(size: 14, weight: .bold))
                        }
                        Text(isFetching ? "Analyzing..." : "Fetch Video")
                            .font(.subheadline.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(CFTheme.ctaGradient)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .shadow(color: CFTheme.rose.opacity(0.38), radius: 14, y: 6)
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

    // MARK: Platform Chips
    private var platformChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("TikTok", dot: CFTheme.cyan)
                chip("Instagram Reels", dot: CFTheme.rose)
                chip("4K · 120fps", dot: CFTheme.amber)
                chip("MP3 320k", dot: CFTheme.violet)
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
        .background(Color.white.opacity(0.045))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(CFTheme.border))
    }

    // MARK: Fetching Skeleton
    private var fetchingSkeletonCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ShimmerBlock(height: 120, cornerRadius: 14).frame(width: 92)
                VStack(alignment: .leading, spacing: 10) {
                    ShimmerBlock(height: 18, cornerRadius: 8).frame(width: 130)
                    ShimmerBlock(height: 20, cornerRadius: 8)
                    ShimmerBlock(height: 14, cornerRadius: 6).frame(width: 100)
                }
            }
            ShimmerBlock(height: 52, cornerRadius: 13)
            ShimmerBlock(height: 52, cornerRadius: 13)
        }
        .padding(16)
        .background(CFTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(CFTheme.border))
    }

    // MARK: Preview Card
    private func previewCard(_ v: VideoInfoResponse) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // Thumbnail + Meta
            HStack(alignment: .top, spacing: 13) {
                ZStack(alignment: .bottomTrailing) {
                    if let thumb = v.thumbnail,
                       let thumbURL = URL(string: "\(ApiClient.normalizedBase(serverURL))\(thumb)") {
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

                    HStack(spacing: 6) {
                        if v.watermarkFree == true {
                            badge("No Watermark", color: CFTheme.green, icon: "checkmark.seal.fill")
                        }
                        if v.streamSummary?.isHdr == true {
                            badge("HDR", color: CFTheme.rose)
                        }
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

            // Container Switcher (sliding pill!)
            HStack {
                Text("QUALITY & FORMAT")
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

            // Quality Option Cards with gliding matchedGeometryEffect border
            VStack(spacing: 9) {
                ForEach(v.options) { opt in
                    let isSel = selectedOption?.id == opt.id
                    Button {
                        Haptics.tap(.light)
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.76)) {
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
                                        .stroke(CFTheme.auroraGradient, lineWidth: 1.5)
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

            // Live Progress OR Download CTA OR Success Celebration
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
                    HStack(spacing: 9) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 19, weight: .bold))
                        Text("Download \(selectedOption?.label ?? "")")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(CFTheme.ctaGradient)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: CFTheme.violet.opacity(0.45), radius: 16, y: 7)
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

    // MARK: Animated Progress Ring Card
    private var downloadingProgressCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: CGFloat(max(0.03, min(1.0, progressPercent / 100.0))))
                    .stroke(CFTheme.auroraGradient, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.3), value: progressPercent)
                Text("\(Int(progressPercent))%")
                    .font(.system(size: 12, weight: .heavy).monospacedDigit())
                    .foregroundStyle(.white)
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 5) {
                Text(statusText)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                let meta = [speedText, etaText.isEmpty ? "" : "ETA \(etaText)"]
                    .filter { !$0.isEmpty }
                    .joined(separator: " · ")
                Text(meta.isEmpty ? "Zero-drop stream transfer..." : meta)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(CFTheme.textDim)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.09))
                        Capsule()
                            .fill(CFTheme.ctaGradient)
                            .frame(width: geo.size.width * CGFloat(max(0.02, min(1.0, progressPercent / 100.0))))
                            .animation(.easeOut(duration: 0.3), value: progressPercent)
                    }
                }
                .frame(height: 6)
            }
        }
        .padding(14)
        .background(Color.black.opacity(0.36))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(CFTheme.violet.opacity(0.35)))
    }

    // MARK: Success Celebration Card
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
                        .scaleEffect(checkBounce ? 1.0 : 0.4)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saved Successfully!")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(CFTheme.green)
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.85))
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
                    Text("New Video")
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
            Text("RECENT IN THIS SESSION")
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

    // MARK: Helpers
    private var footerNote: some View {
        Text("Keep Start-Mobile.bat running on your PC over the same Wi-Fi. Videos save straight to iPhone Photos & Files → ClipFlow.")
            .font(.caption2)
            .foregroundStyle(CFTheme.textDim.opacity(0.75))
            .frame(maxWidth: .infinity, alignment: .center)
            .multilineTextAlignment(.center)
            .padding(.top, 6)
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
        .overlay(Capsule().stroke(color.opacity(0.32), lineWidth: 0.7))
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

    // MARK: Settings Sheet
    private var serverSettingsSheet: some View {
        NavigationStack {
            ZStack {
                CFTheme.bg.ignoresSafeArea()
                Form {
                    Section {
                        TextField("http://192.168.1.8:8765", text: $serverURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                        HStack {
                            Circle()
                                .fill(serverOnline == true ? CFTheme.green : CFTheme.rose)
                                .frame(width: 8, height: 8)
                            Text(serverOnline == true ? "Connected to ClipFlow PC!" : "Server not reachable on Wi-Fi")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } header: {
                        Text("ClipFlow PC Server URL")
                    } footer: {
                        Text("Run Start-Mobile.bat on your Windows PC and enter the Wi-Fi URL shown in the window (same Wi-Fi network).")
                    }
                    .listRowBackground(CFTheme.cardSolid)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Connection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showServerSheet = false }
                        .fontWeight(.bold)
                        .foregroundStyle(CFTheme.cyan)
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: Actions
    private func checkServerHealth() async {
        guard let url = URL(string: "\(ApiClient.normalizedBase(serverURL))/api/status") else {
            serverOnline = false
            return
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 3
        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            let ok = (resp as? HTTPURLResponse).map { (200...299).contains($0.statusCode) } ?? false
            withAnimation { serverOnline = ok }
        } catch {
            withAnimation { serverOnline = false }
        }
    }

    private func fetchInfo() async {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
            errorMessage = nil
            successMessage = nil
            showBurst = false
            isFetching = true
            video = nil
        }
        do {
            let info = try await ApiClient.fetchInfo(serverBase: serverURL, videoURL: linkText)
            Haptics.notify(.success)
            withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) {
                isFetching = false
                video = info
                selectedOption = info.options.first
                serverOnline = true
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
            let jobId = try await ApiClient.startDownload(
                serverBase: serverURL,
                video: video,
                option: opt,
                container: selectedContainer
            )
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
                    let localURL = try await ApiClient.downloadFile(
                        serverBase: serverURL,
                        relativeDownloadURL: dl,
                        filename: fname
                    )
                    let savedPlace: String
                    if opt.type == "video" && localURL.pathExtension.lowercased() == "mp4" {
                        try await PhotosSaver.saveVideoToPhotos(fileURL: localURL)
                        savedPlace = "Photos"
                    } else {
                        savedPlace = "Files → ClipFlow"
                    }

                    let thumbURL = video.thumbnail.flatMap { URL(string: "\(ApiClient.normalizedBase(serverURL))\($0)") }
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
                    break
                }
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

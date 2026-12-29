import Foundation
import SwiftUI
import Combine

enum TextColorPreset: String, CaseIterable, Identifiable {
    case white
    case warmCream
    case amber
    case mint

    var id: String { rawValue }

    var label: String {
        switch self {
        case .white: return "Beyaz"
        case .warmCream: return "Krem"
        case .amber: return "Sarı"
        case .mint: return "Yeşil"
        }
    }

    var color: Color {
        switch self {
        case .white: return .white
        case .warmCream: return Color(red: 1.0, green: 0.96, blue: 0.87)
        case .amber: return Color(red: 1.0, green: 0.84, blue: 0.36)
        case .mint: return Color(red: 0.65, green: 0.98, blue: 0.82)
        }
    }
}

@MainActor
final class PrompterState: ObservableObject {
    static let defaultScript = """
    Merhaba! Bu gizli prompter şu an Google Meet ekran paylaşımında ve ekran kayıtlarında görünmüyor.

    Kameranın hemen altında durduğu için göz temasını koruyarak metnini rahatça okuyabilirsin.

    Hızlı Başlangıç:
    • Alt çubuktaki "Kilitle (⌃⇧L)" düğmesine tıklayarak Hayalet Modu aç. Böylece tıklamaların doğrudan arkadaki uygulamalara geçer.
    • Şeffaflığı ayarlayarak arkadaki ekranı net bir şekilde görmeye devam edebilirsin.
    • Metni değiştirmek için "Metin ve Ayarlar" düğmesine ya da ⌃⇧E kısayoluna bas.

    Önemli Kısayollar:
    • ⌃⇧Space — Başlat / Duraklat
    • ⌃⇧↑ / ⌃⇧↓ — Hızı Artır / Azalt
    • ⌃⇧← / ⌃⇧→ — Geri / İleri Sar
    • ⌃⇧[ / ⌃⇧] — Arka Plan Şeffaflığı
    • ⌃⇧L — Hayalet Mod (Tıklama Kilidi)
    • ⌃⇧H — Gizle / Göster
    • ⌃⇧R — Başa Sar
    • ⌃⇧C — Kameraya Hizala

    Kayıt öncesi küçük bir test: ⌘⇧4 ile ekran görüntüsü almayı dene — bu pencere görüntüde çıkmayacak. İyi çekimler!
    """

    private enum Keys {
        static let scriptText = "prompter.scriptText"
        static let scrollSpeed = "prompter.scrollSpeed"
        static let fontSize = "prompter.fontSize"
        static let lineSpacing = "prompter.lineSpacing"
        static let horizontalPadding = "prompter.horizontalPadding"
        static let backgroundOpacity = "prompter.backgroundOpacity"
        static let textOpacity = "prompter.textOpacity"
        static let textColorPreset = "prompter.textColorPreset"
        static let showReadingGuide = "prompter.showReadingGuide"
        static let isMirrored = "prompter.isMirrored"
        static let isInvisibleToCapture = "prompter.isInvisibleToCapture"
    }

    private let defaults = UserDefaults.standard
    private var scrollTimer: Timer?
    private var lastTick: Date?
    private var toastWorkItem: DispatchWorkItem?

    var onWindowConfigChanged: (() -> Void)?
    var onSnapToCamera: (() -> Void)?
    var onOpenEditor: (() -> Void)?

    @Published var scriptText: String {
        didSet {
            defaults.set(scriptText, forKey: Keys.scriptText)
        }
    }

    @Published var isPlaying: Bool = false {
        didSet {
            if isPlaying {
                startScrollTimer()
            } else {
                stopScrollTimer()
            }
        }
    }

    @Published var scrollOffset: CGFloat = 0
    @Published var contentHeight: CGFloat = 0
    @Published var viewportHeight: CGFloat = 200

    var maxScrollOffset: CGFloat {
        max(0, contentHeight - viewportHeight * 0.35)
    }

    var scrollProgress: Double {
        let maxOffset = maxScrollOffset
        guard maxOffset > 1 else { return 0 }
        return min(1, max(0, Double(scrollOffset / maxOffset)))
    }

    @Published var scrollSpeed: Double {
        didSet {
            let clamped = min(200, max(10, scrollSpeed))
            if scrollSpeed != clamped {
                scrollSpeed = clamped
                return
            }
            defaults.set(scrollSpeed, forKey: Keys.scrollSpeed)
        }
    }

    @Published var fontSize: Double {
        didSet {
            let clamped = min(60, max(16, fontSize))
            if fontSize != clamped {
                fontSize = clamped
                return
            }
            defaults.set(fontSize, forKey: Keys.fontSize)
        }
    }

    @Published var lineSpacing: Double {
        didSet {
            let clamped = min(30, max(2, lineSpacing))
            if lineSpacing != clamped {
                lineSpacing = clamped
                return
            }
            defaults.set(lineSpacing, forKey: Keys.lineSpacing)
        }
    }

    @Published var horizontalPadding: Double {
        didSet {
            let clamped = min(72, max(12, horizontalPadding))
            if horizontalPadding != clamped {
                horizontalPadding = clamped
                return
            }
            defaults.set(horizontalPadding, forKey: Keys.horizontalPadding)
        }
    }

    @Published var backgroundOpacity: Double {
        didSet {
            let clamped = min(0.90, max(0.0, backgroundOpacity))
            if backgroundOpacity != clamped {
                backgroundOpacity = clamped
                return
            }
            defaults.set(backgroundOpacity, forKey: Keys.backgroundOpacity)
        }
    }

    @Published var textOpacity: Double {
        didSet {
            let clamped = min(1.0, max(0.25, textOpacity))
            if textOpacity != clamped {
                textOpacity = clamped
                return
            }
            defaults.set(textOpacity, forKey: Keys.textOpacity)
        }
    }

    @Published var textColorPreset: TextColorPreset {
        didSet {
            defaults.set(textColorPreset.rawValue, forKey: Keys.textColorPreset)
        }
    }

    @Published var showReadingGuide: Bool {
        didSet {
            defaults.set(showReadingGuide, forKey: Keys.showReadingGuide)
        }
    }

    @Published var isMirrored: Bool {
        didSet {
            defaults.set(isMirrored, forKey: Keys.isMirrored)
        }
    }

    @Published var isInvisibleToCapture: Bool {
        didSet {
            defaults.set(isInvisibleToCapture, forKey: Keys.isInvisibleToCapture)
            onWindowConfigChanged?()
        }
    }

    @Published var isClickThrough: Bool = false {
        didSet {
            onWindowConfigChanged?()
        }
    }

    @Published var isOverlayVisible: Bool = true {
        didSet {
            onWindowConfigChanged?()
        }
    }

    @Published var toastMessage: String?

    var wordCount: Int {
        scriptText
            .split { $0.isWhitespace || $0.isNewline }
            .count
    }

    var estimatedReadingDurationText: String {
        let remaining = max(0, Double(maxScrollOffset - scrollOffset))
        guard scrollSpeed > 0 else { return "0:00" }
        let seconds = Int((remaining / scrollSpeed).rounded())
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", mins, secs)
    }

    init() {
        self.scriptText = defaults.string(forKey: Keys.scriptText) ?? Self.defaultScript
        self.scrollSpeed = defaults.object(forKey: Keys.scrollSpeed) as? Double ?? 42
        self.fontSize = defaults.object(forKey: Keys.fontSize) as? Double ?? 28
        self.lineSpacing = defaults.object(forKey: Keys.lineSpacing) as? Double ?? 10
        self.horizontalPadding = defaults.object(forKey: Keys.horizontalPadding) as? Double ?? 26
        self.backgroundOpacity = defaults.object(forKey: Keys.backgroundOpacity) as? Double ?? 0.42
        self.textOpacity = defaults.object(forKey: Keys.textOpacity) as? Double ?? 0.95
        if let rawPreset = defaults.string(forKey: Keys.textColorPreset),
           let preset = TextColorPreset(rawValue: rawPreset) {
            self.textColorPreset = preset
        } else {
            self.textColorPreset = .white
        }
        self.showReadingGuide = defaults.object(forKey: Keys.showReadingGuide) as? Bool ?? true
        self.isMirrored = defaults.object(forKey: Keys.isMirrored) as? Bool ?? false
        self.isInvisibleToCapture = defaults.object(forKey: Keys.isInvisibleToCapture) as? Bool ?? true
    }

    private func startScrollTimer() {
        stopScrollTimer()
        if maxScrollOffset > 0 && scrollOffset >= maxScrollOffset {
            scrollOffset = 0
        }
        lastTick = Date()
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tickScroll()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        scrollTimer = timer
    }

    private func stopScrollTimer() {
        scrollTimer?.invalidate()
        scrollTimer = nil
        lastTick = nil
    }

    private func tickScroll() {
        guard isPlaying else { return }
        let now = Date()
        let rawDt = lastTick.map { now.timeIntervalSince($0) } ?? (1.0 / 60.0)
        lastTick = now
        let dt = min(0.1, max(0, rawDt))

        let next = scrollOffset + CGFloat(scrollSpeed * dt)
        let maxOffset = maxScrollOffset
        if maxOffset > 0 && next >= maxOffset {
            scrollOffset = maxOffset
            isPlaying = false
            showToast("Metin sona ulaştı")
        } else {
            scrollOffset = next
        }
    }

    func togglePlay() {
        isPlaying.toggle()
        showToast(isPlaying ? "▶ Akış başladı" : "⏸ Duraklatıldı")
    }

    func resetToTop() {
        scrollOffset = 0
        showToast("↺ Başa sarıldı")
    }

    func adjustSpeed(by delta: Double) {
        let updated = min(200, max(10, scrollSpeed + delta))
        scrollSpeed = updated
        showToast("Hız: \(Int(updated.rounded())) px/sn")
    }

    func nudgeScroll(by delta: CGFloat) {
        let maxOffset = maxScrollOffset
        let target = scrollOffset + delta
        scrollOffset = min(max(0, maxOffset), max(0, target))
    }

    func adjustOpacity(by delta: Double) {
        let updated = min(0.90, max(0.0, (backgroundOpacity + delta).rounded(toPlaces: 2)))
        backgroundOpacity = updated
        showToast("Arka plan: %\(Int((updated * 100).rounded()))")
    }

    func setOpacity(_ value: Double) {
        let updated = min(0.90, max(0.0, value))
        backgroundOpacity = updated
        showToast("Arka plan: %\(Int((updated * 100).rounded()))")
    }

    func toggleClickThrough() {
        isClickThrough.toggle()
        if isClickThrough {
            showToast("👻 Hayalet Mod AÇIK (⌃⇧L ile aç)")
        } else {
            showToast("🔓 Kontrol Modu AÇIK")
        }
    }

    func toggleVisibility() {
        isOverlayVisible.toggle()
        if isOverlayVisible {
            showToast("Prompter gösterildi")
        }
    }

    func toggleInvisibleToCapture() {
        isInvisibleToCapture.toggle()
        showToast(isInvisibleToCapture ? "Ekran paylaşımında GİZLİ" : "⚠ Ekran paylaşımında GÖRÜNÜR")
    }

    func showToast(_ message: String) {
        toastWorkItem?.cancel()
        toastMessage = message
        let workItem = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in
                if self?.toastMessage == message {
                    self?.toastMessage = nil
                }
            }
        }
        toastWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3, execute: workItem)
    }

    func loadDefaultScript() {
        scriptText = Self.defaultScript
        scrollOffset = 0
        showToast("Örnek metin yüklendi")
    }
}

private extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let factor = pow(10.0, Double(places))
        return (self * factor).rounded() / factor
    }
}

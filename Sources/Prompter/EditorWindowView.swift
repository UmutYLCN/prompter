import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct EditorWindowView: View {
    @ObservedObject var state: PrompterState

    var body: some View {
        HSplitView {
            // Left Pane: Script Editor
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Konuşma Metni", systemImage: "doc.text")
                        .font(.headline)
                    Spacer()
                    Text("\(state.wordCount) kelime · ~\(state.estimatedReadingDurationText)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                TextEditor(text: $state.scriptText)
                    .font(.system(size: 14, design: .default))
                    .lineSpacing(4)
                    .padding(6)
                    .background(Color(nsColor: .textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1)
                    )

                HStack(spacing: 8) {
                    Button {
                        loadScriptFromFile()
                    } label: {
                        Label("Dosya Yükle (.txt/.md)", systemImage: "folder")
                    }

                    Button("Örnek Metin") {
                        state.loadDefaultScript()
                    }

                    Spacer()

                    Button("Temizle", role: .destructive) {
                        state.scriptText = ""
                        state.scrollOffset = 0
                    }
                }
            }
            .padding(16)
            .frame(minWidth: 360, idealWidth: 440)

            // Right Pane: Settings & Shortcuts
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Görünüm & Şeffaflık
                    settingsSection(title: "Görünüm & Şeffaflık", icon: "slider.horizontal.3") {
                        labeledSlider(
                            title: "Arka Plan Şeffaflığı",
                            valueText: "%\(Int((state.backgroundOpacity * 100).rounded()))",
                            value: $state.backgroundOpacity,
                            range: 0.0...0.90
                        )
                        labeledSlider(
                            title: "Yazı Şeffaflığı",
                            valueText: "%\(Int((state.textOpacity * 100).rounded()))",
                            value: $state.textOpacity,
                            range: 0.25...1.0
                        )
                        labeledSlider(
                            title: "Yazı Boyutu",
                            valueText: "\(Int(state.fontSize.rounded())) pt",
                            value: $state.fontSize,
                            range: 16...60
                        )
                        labeledSlider(
                            title: "Satır Aralığı",
                            valueText: "\(Int(state.lineSpacing.rounded())) px",
                            value: $state.lineSpacing,
                            range: 2...30
                        )

                        HStack {
                            Text("Yazı Rengi")
                                .font(.subheadline)
                            Spacer()
                            Picker("", selection: $state.textColorPreset) {
                                ForEach(TextColorPreset.allCases) { preset in
                                    Text(preset.label).tag(preset)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(maxWidth: 210)
                        }
                    }

                    // Akış & Konum
                    settingsSection(title: "Akış & Konum", icon: "play.rectangle") {
                        labeledSlider(
                            title: "Kaydırma Hızı",
                            valueText: "\(Int(state.scrollSpeed.rounded())) px/sn",
                            value: $state.scrollSpeed,
                            range: 10...200
                        )

                        Toggle("Okuma Çizgisini Göster", isOn: $state.showReadingGuide)
                        Toggle("Ayna Modu (Cam / Teleprompter)", isOn: $state.isMirrored)
                        Toggle("Hayalet Mod (Tıklama Geçirgen)", isOn: $state.isClickThrough)

                        HStack(spacing: 8) {
                            Button {
                                state.onSnapToCamera?()
                            } label: {
                                Label("Kameraya Hizala", systemImage: "camera.viewfinder")
                            }

                            Button {
                                state.resetToTop()
                            } label: {
                                Label("Başa Sar", systemImage: "arrow.counterclockwise")
                            }
                        }
                        .padding(.top, 2)

                        Text("Kilit açıkken prompteri üst tutamaçtan veya metin alanından tutup ekranın istediğin yerine sürükleyebilirsin.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // Gizlilik (Google Meet)
                    settingsSection(title: "Gizlilik (Google Meet)", icon: "eye.slash") {
                        Toggle("Ekran Kaydı / Paylaşımdan Gizle", isOn: $state.isInvisibleToCapture)
                            .fontWeight(.medium)

                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: state.isInvisibleToCapture ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(state.isInvisibleToCapture ? Color.green : Color.orange)
                                .font(.system(size: 14))
                                .padding(.top, 1)

                            Text(
                                state.isInvisibleToCapture
                                    ? "Bu pencere ve prompter katmanı NSWindow.sharingType = .none ile korunuyor. Kontrol etmek için ⌘⇧4 ile ekran görüntüsü alın veya Google Meet önizlemesine bakın — prompter görünmeyecektir."
                                    : "Dikkat: Gizlilik kapalı! Şu an ekran paylaşımında prompter izleyenler tarafından görülebilir."
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill((state.isInvisibleToCapture ? Color.green : Color.orange).opacity(0.10))
                        )
                    }

                    // Kısayollar Kartı
                    settingsSection(title: "Global Kısayollar (Hayalet Modda da Çalışır)", icon: "keyboard") {
                        VStack(spacing: 5) {
                            shortcutRow("⌃⇧Space", "Oynat / Duraklat")
                            shortcutRow("⌃⇧↑ / ⌃⇧↓", "Hızı Artır / Azalt (±8)")
                            shortcutRow("⌃⇧← / ⌃⇧→", "Geri / İleri Sar (±90 px)")
                            shortcutRow("⌃⇧L", "Hayalet Mod (Tıklama Kilidi)")
                            shortcutRow("⌃⇧H", "Prompterı Gizle / Göster")
                            shortcutRow("⌃⇧R", "Başa Sar")
                            shortcutRow("⌃⇧[ / ⌃⇧]", "Arka Plan Şeffaflığı (±%10)")
                            shortcutRow("⌃⇧E", "Metin Düzenleyici & Ayarlar")
                            shortcutRow("⌃⇧C", "Kameraya Hizala")
                        }
                    }
                }
                .padding(16)
            }
            .frame(minWidth: 320, idealWidth: 340)
        }
        .frame(minWidth: 780, minHeight: 540)
    }

    @ViewBuilder
    private func settingsSection<Content: View>(
        title: String,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
            VStack(alignment: .leading, spacing: 8) {
                content()
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.secondary.opacity(0.18), lineWidth: 0.75)
            )
        }
    }

    private func labeledSlider(
        title: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>
    ) -> some View {
        VStack(spacing: 3) {
            HStack {
                Text(title)
                    .font(.subheadline)
                Spacer()
                Text(valueText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
                .controlSize(.small)
        }
    }

    private func shortcutRow(_ keys: String, _ desc: String) -> some View {
        HStack {
            Text(keys)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.secondary.opacity(0.15))
                )
            Spacer()
            Text(desc)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func loadScriptFromFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.plainText, .text]
        panel.prompt = "Yükle"

        if panel.runModal() == .OK, let url = panel.url {
            if let text = try? String(contentsOf: url, encoding: .utf8) {
                state.scriptText = text
                state.scrollOffset = 0
                state.showToast("Dosya yüklendi: \(url.lastPathComponent)")
            } else if let text = try? String(contentsOf: url) {
                state.scriptText = text
                state.scrollOffset = 0
                state.showToast("Dosya yüklendi: \(url.lastPathComponent)")
            }
        }
    }
}

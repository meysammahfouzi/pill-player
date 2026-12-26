import AppKit
import PlayerCore
import SwiftUI

struct PillView: View {
    static let width: CGFloat = 220
    static func height(minimized: Bool) -> CGFloat { minimized ? 36 : 88 }
    static let minimizedKey = "minimized"

    @ObservedObject var model: PlayerModel
    let onHeightChange: (CGFloat) -> Void
    let onThemeChange: (Theme) -> Void

    @AppStorage(PillView.minimizedKey) private var minimized = false
    @AppStorage(Theme.key) private var theme = Theme.gloss

    init(model: PlayerModel, onHeightChange: @escaping (CGFloat) -> Void,
         onThemeChange: @escaping (Theme) -> Void) {
        _model = ObservedObject(wrappedValue: model)
        self.onHeightChange = onHeightChange
        self.onThemeChange = onThemeChange
    }

    var body: some View {
        VStack(spacing: 4) {
            if minimized { minimizedContent } else { fullContent }
        }
        .frame(width: Self.width, height: Self.height(minimized: minimized))
        .background(DragHandle())
        .background(Rectangle().fill(theme.backgroundFill).allowsHitTesting(false))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(GlassShine(theme: theme))
        .foregroundStyle(theme.text)
        .tint(theme.accent)
        .font(.system(size: 11))
        .buttonStyle(.plain)
        .onChange(of: minimized) { _, value in onHeightChange(Self.height(minimized: value)) }
        .onChange(of: theme, initial: true) { _, value in onThemeChange(value) }
        .contextMenu {
            Button("Open…") { model.chooseFiles() }
            Picker("Theme", selection: $theme) {
                ForEach(Theme.allCases) { Text($0.name).tag($0) }
            }
            Button("Quit") { NSApp.terminate(nil) }
        }
    }

    private var minimizedContent: some View {
        HStack(spacing: 8) {
            playButton
            if let error = model.error {
                errorText(error)
            } else {
                waveform
            }
            HStack(spacing: 0) {
                icon("chevron.down", "Expand", width: 18) { minimized = false }
                CloseButton()
            }
        }
        .padding(.leading, 4)
        .padding(.trailing, 6)
    }

    @ViewBuilder private var fullContent: some View {
        HStack(spacing: 4) {
            Text(model.title).lineLimit(1).truncationMode(.middle).allowsHitTesting(false)
                .frame(maxWidth: .infinity, alignment: .leading)
            Slider(value: $model.volume, in: 0...1)
                .controlSize(.mini)
                .frame(width: 44)
                .accessibilityLabel("Volume")
            HStack(spacing: 0) {
                icon("chevron.up", "Shrink", width: 18) { minimized = true }
                CloseButton()
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        Group {
            if let error = model.error { errorText(error) } else { waveform }
        }
        .padding(.horizontal, 12)
        .frame(height: 20)
        // Equal side groups keep play/pause exactly in the middle.
        HStack(spacing: 4) {
            HStack(spacing: 4) {
                icon(model.repeatMode == .one ? "repeat.1" : "repeat", "Repeat") { model.cycleRepeat() }
                    .foregroundStyle(model.repeatMode == .off ? theme.text : theme.accent)
                Button { model.cycleSpeed() } label: { chip(String(format: "%g×", model.speed)) }
                    .accessibilityLabel("Playback speed")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            icon("backward.end.fill", "Previous") { model.previous() }
            playButton
            icon("forward.end.fill", "Next") { model.next() }
            // The group stays when empty, so that play/pause stays centred.
            HStack(spacing: 0) {
                if model.isMIDI { instrumentMenu }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 8)
    }

    private var playButton: some View {
        Button { model.togglePlay() } label: {
            Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                .foregroundStyle(theme.playSymbol)
                .frame(width: 28, height: 28)
                .background(theme.playFill, in: Circle())
                .overlay(Circle().strokeBorder(
                    LinearGradient(colors: [.white.opacity(theme.isGlossy ? 0.9 : 0), .clear],
                                   startPoint: .top, endPoint: .center),
                    lineWidth: 1))
                .shadow(color: .black.opacity(theme.isGlossy ? 0.45 : 0), radius: 1.5, y: 1)
        }
        .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
    }

    private var waveform: some View {
        WaveformView(peaks: model.peaks, theme: theme, progress: model.progress) { model.seek(fraction: $0) }
    }

    private var instrumentMenu: some View {
        Menu {
            Button("As written") { model.setProgram(nil) }
            ForEach(0..<16, id: \.self) { family in
                Menu(Instruments.families[family]) {
                    ForEach(family * 8..<family * 8 + 8, id: \.self) { number in
                        Button((model.program == UInt8(number) ? "✓ " : "") + Instruments.names[number]) {
                            model.setProgram(UInt8(number))
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "pianokeys")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: 22)
        .accessibilityLabel("MIDI instrument")
    }

    private func errorText(_ error: String) -> some View {
        Text(error).foregroundStyle(theme.error).lineLimit(1).help(error)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func icon(_ symbol: String, _ name: String, width: CGFloat = 22, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: width, height: 24).contentShape(Rectangle())
        }
        .accessibilityLabel(name)
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .frame(minWidth: 28, minHeight: 20)
            .background(theme.chip, in: Capsule())
    }
}

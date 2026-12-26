import SwiftUI

struct WaveformView: View {
    let peaks: [Float]
    let theme: Theme
    @ObservedObject var progress: PlaybackProgress
    let seek: (Double) -> Void

    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                let count = 40
                let step = size.width / CGFloat(count)
                for i in 0..<count {
                    let peak = i < peaks.count ? CGFloat(peaks[i]) : 0
                    let height = max(2, peak * size.height)
                    let rect = CGRect(x: CGFloat(i) * step + 0.5, y: (size.height - height) / 2,
                                      width: 2, height: height)
                    let played = Double(i) / Double(count) < progress.value
                    context.fill(Path(rect), with: .color(played ? theme.accent : theme.dim))
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                seek(value.location.x / geometry.size.width)
            })
        }
        .frame(height: 20)
        .accessibilityLabel("Waveform and seek bar")
    }
}

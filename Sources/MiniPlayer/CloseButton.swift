import AppKit
import SwiftUI

/// A red × that quits the player.
struct CloseButton: View {
    var body: some View {
        Button { NSApp.terminate(nil) } label: {
            Image(systemName: "xmark")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(Color.black.opacity(0.65))
                .frame(width: 13, height: 13)
                .background(Color(hex: 0xff5f57), in: Circle())
                .frame(width: 18, height: 24)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Close")
    }
}

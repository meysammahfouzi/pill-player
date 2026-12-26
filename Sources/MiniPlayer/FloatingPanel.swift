import AppKit
import SwiftUI

final class FloatingPanel: NSPanel {
    init(size: NSSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless], backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { true }

    /// Where the user left the top edge. Expanding near the Dock must not lose it.
    var restingTop: CGFloat?
    private(set) var isResizing = false

    /// Grows downwards from the top edge, or upwards if there is no room below.
    func setHeight(_ height: CGFloat) {
        var next = frame
        let top = restingTop ?? next.maxY
        let floor = screen?.visibleFrame.minY ?? -.greatestFiniteMagnitude
        next.origin.y = max(top - height, floor)
        next.size.height = height
        isResizing = true
        setFrame(next, display: true)
        isResizing = false
        invalidateShadow()
    }
}

final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Sits behind the controls so that only the background drags the window.
struct DragHandle: NSViewRepresentable {
    final class Handle: NSView {
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    func makeNSView(context: Context) -> Handle { Handle() }
    func updateNSView(_ view: Handle, context: Context) {}
}

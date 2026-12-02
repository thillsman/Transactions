// Created by Tyler Hillsman on 12/02/26.
import AppKit
import SwiftUI

struct PopoverDragArea: NSViewRepresentable {
    let beginDrag: (NSEvent) -> Void
    func makeNSView(context: Context) -> NSView {
        let view = DragView(); view.beginDrag = beginDrag; return view
    }
    func updateNSView(_ view: NSView, context: Context) { (view as? DragView)?.beginDrag = beginDrag }
    private final class DragView: NSView {
        var beginDrag: (NSEvent) -> Void = { _ in }
        private var initialEvent: NSEvent?
        override var mouseDownCanMoveWindow: Bool { false }
        override func mouseDown(with event: NSEvent) { initialEvent = event }
        override func mouseUp(with event: NSEvent) { initialEvent = nil }
        override func mouseDragged(with event: NSEvent) {
            guard let initialEvent else { return }
            self.initialEvent = nil
            beginDrag(initialEvent)
        }
    }
}

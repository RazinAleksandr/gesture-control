import AppKit
import CoreGraphics
import QuartzCore

/// Moves the system mouse cursor and clicks (cursor mode). Posting events needs the Accessibility permission.
/// The engine sends positions normalized to one display (0...1, top-left origin): the display that held
/// the mouse when pointing started. A small click-through ring follows the cursor and fills before a click.
@MainActor final class CursorControl {
    private var display: CGRect = .zero          // global Quartz coords (top-left of the main display)
    private let ring = CursorRing()
    private(set) var active = false
    /// Where pointing last left the cursor; cleared when something else (the window picker) changes the scene.
    var placed: CGPoint?

    /// The cursor is still where the user put it by pointing (so scrolling should go there, not to the focused window).
    var isWherePointingLeftIt: Bool {
        guard let p = placed, let m = CGEvent(source: nil)?.location else { return false }
        return hypot(m.x - p.x, m.y - p.y) < 3
    }

    func begin() {
        let mouse = CGEvent(source: nil)?.location ?? .zero
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        var n: UInt32 = 0
        let id = CGGetDisplaysWithPoint(mouse, 8, &ids, &n) == .success && n > 0 ? ids[0] : CGMainDisplayID()
        display = CGDisplayBounds(id)
        active = true
        ring.show(at: mouse)
    }

    func end() {
        guard active else { return }
        active = false
        ring.hide()
    }

    func point(_ p: CGPoint) -> CGPoint {
        CGPoint(x: display.minX + p.x * (display.width - 1), y: display.minY + p.y * (display.height - 1))
    }

    func move(to p: CGPoint) {
        guard active else { return }
        let pt = point(p)
        // a real mouse-moved event (not a warp), so apps see hover and the cursor shape updates
        let type: CGEventType = leftDown ? .leftMouseDragged : .mouseMoved
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: pt, mouseButton: .left)?
            .post(tap: .cghidEventTap)
        ring.move(to: pt)
        placed = pt
    }

    func setProgress(_ v: CGFloat) { if active { ring.setProgress(v) } }

    private var leftDown = false

    func click(at p: CGPoint) {
        guard active else { return }
        let pt = point(p)
        let src = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(mouseEventSource: src, mouseType: .leftMouseDown, mouseCursorPosition: pt, mouseButton: .left)
        let up = CGEvent(mouseEventSource: src, mouseType: .leftMouseUp, mouseCursorPosition: pt, mouseButton: .left)
        down?.setIntegerValueField(.mouseEventClickState, value: 1)
        up?.setIntegerValueField(.mouseEventClickState, value: 1)
        leftDown = true
        down?.post(tap: .cghidEventTap)
        // some apps ignore a click whose up arrives in the same instant as its down
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self] in
            MainActor.assumeIsolated {
                up?.post(tap: .cghidEventTap)
                self?.leftDown = false
            }
        }
        ring.pulse()
    }
}

/// Click-through ring around the cursor: a faint track while pointing, an accent arc for the dwell, a pulse on click.
@MainActor final class CursorRing {
    private static let size: CGFloat = 46
    private var panel: NSPanel?
    private let track = CAShapeLayer()
    private let arc = CAShapeLayer()
    private let gradient = Theme.accentGradientLayer()
    private var progress: CGFloat = -1

    func show(at quartz: CGPoint) {
        let p = panel ?? makePanel()
        panel = p
        setProgress(0)
        move(to: quartz)
        p.alphaValue = 1
        p.orderFrontRegardless()
    }

    func hide() { panel?.orderOut(nil) }

    func move(to quartz: CGPoint) {
        guard let p = panel, let primary = NSScreen.screens.first else { return }
        // Quartz (top-left of the main display, y down) → Cocoa (bottom-left, y up)
        let s = CursorRing.size
        p.setFrameOrigin(CGPoint(x: quartz.x - s / 2, y: primary.frame.height - quartz.y - s / 2))
    }

    func setProgress(_ v: CGFloat) {
        let v = max(0, min(1, v))
        guard v != progress else { return }
        progress = v
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        arc.strokeEnd = v
        track.opacity = v > 0 ? 0.55 : 0.32
        CATransaction.commit()
    }

    func pulse() {
        let a = CABasicAnimation(keyPath: "transform.scale")
        a.fromValue = 1.0
        a.toValue = 1.35
        a.duration = 0.18
        a.autoreverses = true
        container.add(a, forKey: "pulse")
    }

    private let container = CALayer()

    /// Debug/README: the ring over a gray square, `progress` filled.
    static func renderPNG(to url: URL, progress: CGFloat) {
        let r = CursorRing()
        let p = r.makePanel()
        r.setProgress(progress)
        let scale: CGFloat = 4, s = CursorRing.size
        let bmp = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(s * scale), pixelsHigh: Int(s * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let ctx = NSGraphicsContext(bitmapImageRep: bmp)!.cgContext
        ctx.setFillColor(NSColor(white: 0.85, alpha: 1).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: s * scale, height: s * scale))
        ctx.scaleBy(x: scale, y: scale)
        r.container.render(in: ctx)
        try? bmp.representation(using: .png, properties: [:])?.write(to: url)
        _ = p
    }

    private func makePanel() -> NSPanel {
        let s = CursorRing.size
        let p = NSPanel(contentRect: CGRect(x: 0, y: 0, width: s, height: s),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .screenSaver
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let v = NSView(frame: CGRect(x: 0, y: 0, width: s, height: s))
        v.wantsLayer = true
        let bounds = v.bounds
        container.frame = bounds                       // sublayer: scales around its center for the pulse
        let r = s / 2 - 6
        let center = CGPoint(x: s / 2, y: s / 2)
        track.path = CGPath(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r), transform: nil)
        track.fillColor = nil
        track.strokeColor = NSColor.white.cgColor
        track.lineWidth = 2.5
        track.opacity = 0.32
        track.shadowColor = NSColor.black.cgColor
        track.shadowOpacity = 0.6
        track.shadowRadius = 2
        track.shadowOffset = .zero
        // from 12 o'clock, clockwise (layer coords are y-up here)
        let arcPath = CGMutablePath()
        arcPath.addArc(center: center, radius: r, startAngle: .pi / 2, endAngle: .pi / 2 - 2 * .pi, clockwise: true)
        arc.path = arcPath
        arc.frame = bounds
        arc.fillColor = nil
        arc.strokeColor = NSColor.white.cgColor
        arc.lineWidth = 4.5
        arc.lineCap = .round
        arc.strokeEnd = 0
        gradient.frame = bounds
        gradient.mask = arc
        container.addSublayer(track)
        container.addSublayer(gradient)
        v.layer?.addSublayer(container)
        p.contentView = v
        return p
    }
}

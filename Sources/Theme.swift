import AppKit

/// Shared visual language: dark "glass" surfaces, hairline borders, SF Pro Rounded,
/// and the blue → violet → magenta accent gradient from the app icon.
enum Theme {
    // accent gradient (same as the app icon)
    static let accentA = NSColor(srgbRed: 0.20, green: 0.42, blue: 1.00, alpha: 1)
    static let accentB = NSColor(srgbRed: 0.47, green: 0.27, blue: 0.95, alpha: 1)
    static let accentC = NSColor(srgbRed: 0.80, green: 0.25, blue: 0.75, alpha: 1)
    static var accentGradient: [CGColor] { [accentA.cgColor, accentB.cgColor, accentC.cgColor] }

    static let danger = NSColor(srgbRed: 1.00, green: 0.38, blue: 0.42, alpha: 1)
    static let scrollTint = NSColor(srgbRed: 0.35, green: 0.80, blue: 1.00, alpha: 1)
    static let cursorTint = NSColor(srgbRed: 0.40, green: 0.92, blue: 0.62, alpha: 1)
    static let textPrimary = NSColor(white: 1, alpha: 0.95)
    static let textSecondary = NSColor(white: 1, alpha: 0.62)
    static let hairline = NSColor(white: 1, alpha: 0.14)
    static let surface = NSColor(white: 1, alpha: 0.08)        // cards on glass
    static let surfaceHover = NSColor(white: 1, alpha: 0.16)

    static let panelRadius: CGFloat = 20
    static let glassTint: CGFloat = 0.74          // darkness of the tint over the blurred background
    static let cardRadius: CGFloat = 16

    /// SF Pro Rounded.
    static func font(_ size: CGFloat, _ weight: NSFont.Weight = .regular) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        guard let d = base.fontDescriptor.withDesign(.rounded) else { return base }
        return NSFont(descriptor: d, size: size) ?? base
    }

    static func modeColor(_ m: GestureMode) -> NSColor {
        switch m {
        case .idle: return NSColor(white: 1, alpha: 0.9)
        case .scroll: return scrollTint
        case .picker: return accentB
        case .cursor: return cursorTint
        case .cooldown: return NSColor(white: 1, alpha: 0.45)
        case .paused: return NSColor(white: 1, alpha: 0.35)
        }
    }

    static func modeName(_ m: GestureMode) -> String {
        switch m {
        case .idle: return tr("Ready", "Готов", "就绪")
        case .scroll: return tr("Scrolling", "Прокрутка", "滚动")
        case .picker: return tr("Windows", "Выбор окна", "选择窗口")
        case .cursor: return tr("Cursor", "Курсор", "光标")
        case .cooldown: return tr("Pause", "Пауза", "暂停")
        case .paused: return tr("Off", "Выключено", "已关闭")
        }
    }

    /// Dark frosted-glass view with rounded corners and a hairline border.
    static func glass(cornerRadius: CGFloat = panelRadius) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        v.appearance = NSAppearance(named: .darkAqua)
        v.wantsLayer = true
        v.layer?.cornerRadius = cornerRadius
        v.layer?.cornerCurve = .continuous
        v.layer?.masksToBounds = true
        v.layer?.borderWidth = 1
        v.layer?.borderColor = hairline.cgColor
        // dark tint: the glass would otherwise turn light grey over light windows
        let tint = NSView(frame: v.bounds)
        tint.wantsLayer = true
        tint.layer?.backgroundColor = NSColor(white: 0.05, alpha: glassTint).cgColor
        tint.autoresizingMask = [.width, .height]
        v.addSubview(tint)
        return v
    }

    /// Gradient layer with the accent colors (diagonal).
    static func accentGradientLayer() -> CAGradientLayer {
        let g = CAGradientLayer()
        g.colors = accentGradient
        g.startPoint = CGPoint(x: 0, y: 1)
        g.endPoint = CGPoint(x: 1, y: 0)
        return g
    }
}

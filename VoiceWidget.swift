#!/usr/bin/env swift

/*
 * Voice Widget — On-device transcription. Zero bloat.
 * Punk ear floats on your desktop. Click to record. Click to stop.
 * Text appears. Copy it. Ear comes back.
 * Whisper. Local only. Audio never saved. Sovereign.
 */

import Cocoa
import AVFoundation

// ── Paths ───────────────────────────────────────────────────────

let bundle = Bundle.main
let WHISPER_CLI = bundle.path(forResource: "whisper-cli", ofType: nil)
    ?? "/opt/homebrew/Cellar/whisper-cpp/1.8.4/bin/whisper-cli"
let WHISPER_MODEL = bundle.path(forResource: "ggml-base.en", ofType: "bin")
    ?? NSString("~/.local/share/whisper-models/ggml-base.en.bin").expandingTildeInPath

// ── Colors ──────────────────────────────────────────────────────

let earYellow  = NSColor(red: 1.0,  green: 0.85, blue: 0.1,  alpha: 1)    // bright punk yellow
let earOutline = NSColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1)    // near-black
let brassGold  = NSColor(red: 0.72, green: 0.58, blue: 0.2,  alpha: 1)    // brass zipper
let brassDark  = NSColor(red: 0.5,  green: 0.38, blue: 0.12, alpha: 1)    // brass shadow
let punkPink   = NSColor(red: 0.95, green: 0.2,  blue: 0.45, alpha: 1)    // earring accent
let funYellow  = NSColor(red: 1.0,  green: 0.92, blue: 0.3,  alpha: 0.08) // text bg tint

// ── Punk Ear Icon ───────────────────────────────────────────────

func drawPunkEar(size: CGFloat, recording: Bool = false) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()
    let s = size

    // ── Outer ear shape — bold cartoon ──
    let ear = NSBezierPath()
    ear.move(to: NSPoint(x: s * 0.52, y: s * 0.04))
    ear.curve(to: NSPoint(x: s * 0.12, y: s * 0.32),
              controlPoint1: NSPoint(x: s * 0.28, y: s * 0.02),
              controlPoint2: NSPoint(x: s * 0.1,  y: s * 0.14))
    ear.curve(to: NSPoint(x: s * 0.08, y: s * 0.68),
              controlPoint1: NSPoint(x: s * 0.12, y: s * 0.46),
              controlPoint2: NSPoint(x: s * 0.04, y: s * 0.56))
    ear.curve(to: NSPoint(x: s * 0.35, y: s * 0.94),
              controlPoint1: NSPoint(x: s * 0.12, y: s * 0.82),
              controlPoint2: NSPoint(x: s * 0.22, y: s * 0.92))
    ear.curve(to: NSPoint(x: s * 0.62, y: s * 0.85),
              controlPoint1: NSPoint(x: s * 0.46, y: s * 0.96),
              controlPoint2: NSPoint(x: s * 0.58, y: s * 0.93))
    ear.curve(to: NSPoint(x: s * 0.7,  y: s * 0.7),
              controlPoint1: NSPoint(x: s * 0.66, y: s * 0.8),
              controlPoint2: NSPoint(x: s * 0.72, y: s * 0.76))
    ear.curve(to: NSPoint(x: s * 0.55, y: s * 0.52),
              controlPoint1: NSPoint(x: s * 0.68, y: s * 0.62),
              controlPoint2: NSPoint(x: s * 0.6,  y: s * 0.56))
    ear.curve(to: NSPoint(x: s * 0.5,  y: s * 0.42),
              controlPoint1: NSPoint(x: s * 0.5,  y: s * 0.48),
              controlPoint2: NSPoint(x: s * 0.46, y: s * 0.45))
    ear.curve(to: NSPoint(x: s * 0.62, y: s * 0.28),
              controlPoint1: NSPoint(x: s * 0.54, y: s * 0.38),
              controlPoint2: NSPoint(x: s * 0.6,  y: s * 0.33))
    ear.curve(to: NSPoint(x: s * 0.52, y: s * 0.04),
              controlPoint1: NSPoint(x: s * 0.68, y: s * 0.18),
              controlPoint2: NSPoint(x: s * 0.66, y: s * 0.08))
    ear.close()

    // Fill
    (recording ? punkPink : earYellow).setFill()
    ear.fill()

    // Bold black outline
    earOutline.setStroke()
    ear.lineWidth = s * 0.04
    ear.lineJoinStyle = .round
    ear.stroke()

    // ── Inner ear ridges — cartoon detail lines ──
    let ridge1 = NSBezierPath()
    ridge1.move(to: NSPoint(x: s * 0.22, y: s * 0.38))
    ridge1.curve(to: NSPoint(x: s * 0.2,  y: s * 0.65),
                 controlPoint1: NSPoint(x: s * 0.18, y: s * 0.48),
                 controlPoint2: NSPoint(x: s * 0.15, y: s * 0.58))
    ridge1.curve(to: NSPoint(x: s * 0.38, y: s * 0.8),
                 controlPoint1: NSPoint(x: s * 0.24, y: s * 0.72),
                 controlPoint2: NSPoint(x: s * 0.3,  y: s * 0.78))
    earOutline.setStroke()
    ridge1.lineWidth = s * 0.025
    ridge1.lineCapStyle = .round
    ridge1.stroke()

    // Inner canal
    let canal = NSBezierPath()
    canal.move(to: NSPoint(x: s * 0.36, y: s * 0.48))
    canal.curve(to: NSPoint(x: s * 0.32, y: s * 0.62),
                controlPoint1: NSPoint(x: s * 0.3,  y: s * 0.52),
                controlPoint2: NSPoint(x: s * 0.28, y: s * 0.58))
    canal.curve(to: NSPoint(x: s * 0.48, y: s * 0.7),
                controlPoint1: NSPoint(x: s * 0.36, y: s * 0.66),
                controlPoint2: NSPoint(x: s * 0.42, y: s * 0.7))
    canal.curve(to: NSPoint(x: s * 0.52, y: s * 0.56),
                controlPoint1: NSPoint(x: s * 0.54, y: s * 0.68),
                controlPoint2: NSPoint(x: s * 0.56, y: s * 0.6))
    canal.close()
    earOutline.withAlphaComponent(0.3).setFill()
    canal.fill()
    earOutline.setStroke()
    canal.lineWidth = s * 0.02
    canal.stroke()

    // ── Earlobe detail ──
    let lobe = NSBezierPath()
    lobe.move(to: NSPoint(x: s * 0.42, y: s * 0.12))
    lobe.curve(to: NSPoint(x: s * 0.35, y: s * 0.2),
               controlPoint1: NSPoint(x: s * 0.36, y: s * 0.12),
               controlPoint2: NSPoint(x: s * 0.32, y: s * 0.16))
    earOutline.setStroke()
    lobe.lineWidth = s * 0.02
    lobe.lineCapStyle = .round
    lobe.stroke()

    // ── Safety pin earring — punk ──
    let pinX = s * 0.38
    let pinY = s * 0.06

    // Pin loop
    let pin = NSBezierPath()
    pin.move(to: NSPoint(x: pinX, y: pinY + s * 0.12))
    pin.curve(to: NSPoint(x: pinX - s * 0.06, y: pinY + s * 0.06),
              controlPoint1: NSPoint(x: pinX - s * 0.08, y: pinY + s * 0.12),
              controlPoint2: NSPoint(x: pinX - s * 0.08, y: pinY + s * 0.08))
    pin.line(to: NSPoint(x: pinX + s * 0.06, y: pinY - s * 0.06))
    pin.line(to: NSPoint(x: pinX + s * 0.06, y: pinY + s * 0.02))
    pin.line(to: NSPoint(x: pinX, y: pinY + s * 0.12))

    NSColor.white.withAlphaComponent(0.9).setStroke()
    pin.lineWidth = s * 0.02
    pin.lineCapStyle = .round
    pin.stroke()

    // ── Brass zipper across lower ear — KISS style ──
    let zipY = s * 0.28
    let zipL = s * 0.2
    let zipR = s * 0.58

    // Zipper tape (two parallel lines)
    let tape1 = NSBezierPath()
    tape1.move(to: NSPoint(x: zipL, y: zipY + s * 0.015))
    tape1.line(to: NSPoint(x: zipR, y: zipY + s * 0.015))
    tape1.lineWidth = s * 0.025
    brassDark.setStroke()
    tape1.stroke()

    let tape2 = NSBezierPath()
    tape2.move(to: NSPoint(x: zipL, y: zipY - s * 0.015))
    tape2.line(to: NSPoint(x: zipR, y: zipY - s * 0.015))
    tape2.lineWidth = s * 0.025
    brassDark.setStroke()
    tape2.stroke()

    // Center seam
    let seam = NSBezierPath()
    seam.move(to: NSPoint(x: zipL, y: zipY))
    seam.line(to: NSPoint(x: zipR, y: zipY))
    seam.lineWidth = s * 0.01
    earOutline.setStroke()
    seam.stroke()

    // Interlocking teeth — alternating up/down brass
    let teeth = 8
    let sp = (zipR - zipL) / CGFloat(teeth + 1)
    for i in 1...teeth {
        let tx = zipL + sp * CGFloat(i)
        let up = i % 2 == 0
        let tooth = NSBezierPath()
        let tH = s * 0.035
        if up {
            tooth.move(to: NSPoint(x: tx - s * 0.012, y: zipY))
            tooth.line(to: NSPoint(x: tx, y: zipY + tH))
            tooth.line(to: NSPoint(x: tx + s * 0.012, y: zipY))
        } else {
            tooth.move(to: NSPoint(x: tx - s * 0.012, y: zipY))
            tooth.line(to: NSPoint(x: tx, y: zipY - tH))
            tooth.line(to: NSPoint(x: tx + s * 0.012, y: zipY))
        }
        tooth.close()
        brassGold.setFill()
        tooth.fill()
        earOutline.withAlphaComponent(0.5).setStroke()
        tooth.lineWidth = s * 0.008
        tooth.stroke()
    }

    // Zipper pull — brass rectangle dangling off right end
    let pullW = s * 0.07
    let pullH = s * 0.1
    let pullRect = NSRect(x: zipR - s * 0.01, y: zipY - pullH / 2, width: pullW, height: pullH)
    let pull = NSBezierPath(roundedRect: pullRect, xRadius: s * 0.015, yRadius: s * 0.015)
    brassGold.setFill()
    pull.fill()
    earOutline.setStroke()
    pull.lineWidth = s * 0.02
    pull.stroke()

    // Pull hole
    let holeRect = NSRect(x: zipR + s * 0.005, y: zipY - s * 0.02, width: s * 0.03, height: s * 0.04)
    let hole = NSBezierPath(ovalIn: holeRect)
    earOutline.withAlphaComponent(0.4).setFill()
    hole.fill()

    img.unlockFocus()
    return img
}

// ── Punk Lips Icon (done state — mouth speaks what ear heard) ───

func drawPunkLips(size: CGFloat) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()
    let s = size

    // Upper lip
    let upper = NSBezierPath()
    upper.move(to: NSPoint(x: s * 0.1,  y: s * 0.48))
    upper.curve(to: NSPoint(x: s * 0.35, y: s * 0.72),
                controlPoint1: NSPoint(x: s * 0.12, y: s * 0.62),
                controlPoint2: NSPoint(x: s * 0.22, y: s * 0.72))
    // Cupid's bow
    upper.curve(to: NSPoint(x: s * 0.5,  y: s * 0.65),
                controlPoint1: NSPoint(x: s * 0.42, y: s * 0.72),
                controlPoint2: NSPoint(x: s * 0.48, y: s * 0.66))
    upper.curve(to: NSPoint(x: s * 0.65, y: s * 0.72),
                controlPoint1: NSPoint(x: s * 0.52, y: s * 0.66),
                controlPoint2: NSPoint(x: s * 0.58, y: s * 0.72))
    upper.curve(to: NSPoint(x: s * 0.9,  y: s * 0.48),
                controlPoint1: NSPoint(x: s * 0.78, y: s * 0.72),
                controlPoint2: NSPoint(x: s * 0.88, y: s * 0.62))
    // Mouth line
    upper.curve(to: NSPoint(x: s * 0.5,  y: s * 0.46),
                controlPoint1: NSPoint(x: s * 0.78, y: s * 0.5),
                controlPoint2: NSPoint(x: s * 0.65, y: s * 0.48))
    upper.curve(to: NSPoint(x: s * 0.1,  y: s * 0.48),
                controlPoint1: NSPoint(x: s * 0.35, y: s * 0.48),
                controlPoint2: NSPoint(x: s * 0.22, y: s * 0.5))
    upper.close()
    punkPink.setFill()
    upper.fill()
    earOutline.setStroke()
    upper.lineWidth = s * 0.035
    upper.lineJoinStyle = .round
    upper.stroke()

    // Lower lip
    let lower = NSBezierPath()
    lower.move(to: NSPoint(x: s * 0.1,  y: s * 0.48))
    lower.curve(to: NSPoint(x: s * 0.5,  y: s * 0.46),
                controlPoint1: NSPoint(x: s * 0.22, y: s * 0.5),
                controlPoint2: NSPoint(x: s * 0.35, y: s * 0.48))
    lower.curve(to: NSPoint(x: s * 0.9,  y: s * 0.48),
                controlPoint1: NSPoint(x: s * 0.65, y: s * 0.48),
                controlPoint2: NSPoint(x: s * 0.78, y: s * 0.5))
    lower.curve(to: NSPoint(x: s * 0.65, y: s * 0.28),
                controlPoint1: NSPoint(x: s * 0.88, y: s * 0.36),
                controlPoint2: NSPoint(x: s * 0.78, y: s * 0.26))
    lower.curve(to: NSPoint(x: s * 0.5,  y: s * 0.3),
                controlPoint1: NSPoint(x: s * 0.58, y: s * 0.29),
                controlPoint2: NSPoint(x: s * 0.54, y: s * 0.3))
    lower.curve(to: NSPoint(x: s * 0.35, y: s * 0.28),
                controlPoint1: NSPoint(x: s * 0.46, y: s * 0.3),
                controlPoint2: NSPoint(x: s * 0.42, y: s * 0.29))
    lower.curve(to: NSPoint(x: s * 0.1,  y: s * 0.48),
                controlPoint1: NSPoint(x: s * 0.22, y: s * 0.26),
                controlPoint2: NSPoint(x: s * 0.12, y: s * 0.36))
    lower.close()
    // Slightly darker pink for lower
    NSColor(red: 0.85, green: 0.15, blue: 0.38, alpha: 1).setFill()
    lower.fill()
    earOutline.setStroke()
    lower.lineWidth = s * 0.035
    lower.lineJoinStyle = .round
    lower.stroke()

    // Lip shine — highlight on upper lip
    let shine = NSBezierPath()
    shine.move(to: NSPoint(x: s * 0.3,  y: s * 0.62))
    shine.curve(to: NSPoint(x: s * 0.45, y: s * 0.66),
                controlPoint1: NSPoint(x: s * 0.35, y: s * 0.65),
                controlPoint2: NSPoint(x: s * 0.4,  y: s * 0.67))
    shine.lineWidth = s * 0.02
    shine.lineCapStyle = .round
    NSColor.white.withAlphaComponent(0.35).setStroke()
    shine.stroke()

    // Lip ring piercing — left side
    let ringX = s * 0.22
    let ringY = s * 0.42
    let ringR = s * 0.04
    let piercing = NSBezierPath(ovalIn: NSRect(x: ringX - ringR, y: ringY - ringR, width: ringR * 2, height: ringR * 2))
    NSColor(red: 0.75, green: 0.75, blue: 0.78, alpha: 1).setStroke() // silver
    piercing.lineWidth = s * 0.02
    piercing.stroke()
    // Ball on ring
    let ballSz = s * 0.025
    let ball = NSBezierPath(ovalIn: NSRect(x: ringX - ballSz, y: ringY - ringR - ballSz, width: ballSz * 2, height: ballSz * 2))
    NSColor(red: 0.75, green: 0.75, blue: 0.78, alpha: 1).setFill()
    ball.fill()

    img.unlockFocus()
    return img
}

// ── Grain Layer ─────────────────────────────────────────────────

class GrainLayer: CALayer {
    override func draw(in ctx: CGContext) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let w = Int(bounds.width.rounded(.up))
        let h = Int(bounds.height.rounded(.up))
        let count = w * h * 4
        var data = [UInt8](repeating: 0, count: count)
        for i in stride(from: 0, to: count, by: 4) {
            let v = UInt8.random(in: 0...255)
            data[i] = v; data[i+1] = v; data[i+2] = v; data[i+3] = 10
        }
        guard let provider = CGDataProvider(data: Data(data) as CFData),
              let img = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32,
                                bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                provider: provider, decode: nil, shouldInterpolate: false,
                                intent: .defaultIntent)
        else { return }
        ctx.draw(img, in: bounds)
    }
}

// ── Window ──────────────────────────────────────────────────────

class PillWindow: NSPanel {
    override var canBecomeKey: Bool { true }

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        becomesKeyOnlyIfNeeded = true
        isMovableByWindowBackground = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .stationary]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
    }
}

// ── App ─────────────────────────────────────────────────────────

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var window: PillWindow!
    var view: PillView!

    func applicationDidFinishLaunching(_ n: Notification) {
        AVCaptureDevice.requestAccess(for: .audio) { _ in }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let b = statusItem.button {
            let icon = drawPunkEar(size: 18)
            icon.isTemplate = true
            b.image = icon
            b.action = #selector(toggle)
            b.target = self
            b.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        view = PillView()
        window = PillWindow()
        window.contentView = view

        if let s = NSScreen.main {
            let f = s.visibleFrame
            let sz = view.currentSize
            window.setFrame(
                NSRect(x: f.maxX - sz.width - 16, y: f.minY + 16, width: sz.width, height: sz.height),
                display: true
            )
        }
        window.makeKeyAndOrderFront(nil)
    }

    @objc func toggle() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let m = NSMenu()
            m.addItem(NSMenuItem(title: "Quit", action: #selector(NSApp.terminate), keyEquivalent: "q"))
            statusItem.menu = m
            statusItem.button?.performClick(nil)
            DispatchQueue.main.async { self.statusItem.menu = nil }
            return
        }
        window.isVisible ? window.orderOut(nil) : window.makeKeyAndOrderFront(nil)
    }
}

// ── View ────────────────────────────────────────────────────────

class PillView: NSView {

    enum Mode { case idle, recording, done }
    private(set) var mode: Mode = .idle
    private var transcribing = false

    // Background layers (hidden in idle — just the ear)
    private var vibrancy: NSVisualEffectView!
    private var tintLayer: CALayer!
    private var grain: GrainLayer!
    private var maskLayer: CAShapeLayer!

    // UI
    private var earIcon: NSImageView!
    private var ring: CAShapeLayer!
    private var timerLabel: NSTextField!
    private var scrollView: NSScrollView!
    private var textView: NSTextView!
    private var textBg: CALayer!
    private var copyBtn: NSView!
    private var copyLabel: NSTextField!
    private var xBtn: NSView!
    private var xLabel: NSTextField!
    private var divider: CALayer!

    // Audio
    private var engine = AVAudioEngine()
    private var audioFile: AVAudioFile?
    private var tempURL: URL?
    private var recStart: Date?
    private var tick: Timer?

    // Geometry
    private let S0 = NSSize(width: 40, height: 40)
    private let S1 = NSSize(width: 130, height: 40)
    private let S2 = NSSize(width: 280, height: 200)

    var currentSize: NSSize {
        switch mode {
        case .idle: return S0
        case .recording: return S1
        case .done: return S2
        }
    }

    override init(frame: NSRect) {
        super.init(frame: NSRect(origin: .zero, size: NSSize(width: 40, height: 40)))
        wantsLayer = true

        // Vibrancy — only visible in recording + done
        vibrancy = NSVisualEffectView()
        vibrancy.material = .hudWindow
        vibrancy.blendingMode = .behindWindow
        vibrancy.state = .active
        vibrancy.appearance = NSAppearance(named: .vibrantDark)
        vibrancy.wantsLayer = true
        vibrancy.alphaValue = 0
        addSubview(vibrancy, positioned: .below, relativeTo: nil)

        tintLayer = CALayer()
        tintLayer.backgroundColor = NSColor(white: 0.04, alpha: 0.55).cgColor
        vibrancy.layer?.addSublayer(tintLayer)

        grain = GrainLayer()
        grain.needsDisplayOnBoundsChange = true
        grain.contentsScale = NSScreen.main?.backingScaleFactor ?? 2
        vibrancy.layer?.addSublayer(grain)

        maskLayer = CAShapeLayer()
        layer?.mask = maskLayer

        setupUI()
        applyLayout(animate: false)
    }
    required init?(coder: NSCoder) { fatalError() }

    private func setupUI() {
        // The ear — the whole icon, no backing
        earIcon = NSImageView()
        earIcon.image = drawPunkEar(size: 128)
        earIcon.imageScaling = .scaleProportionallyUpOrDown
        addSubview(earIcon)

        // Ring pulse around ear during recording
        ring = CAShapeLayer()
        ring.fillColor = nil
        ring.strokeColor = punkPink.cgColor
        ring.lineWidth = 1.5
        ring.opacity = 0
        layer?.addSublayer(ring)

        // Timer
        timerLabel = NSTextField(labelWithString: "")
        timerLabel.font = NSFont(name: "Copperplate", size: 10) ?? NSFont.monospacedSystemFont(ofSize: 10, weight: .regular)
        timerLabel.textColor = NSColor.white.withAlphaComponent(0.45)
        timerLabel.alphaValue = 0
        addSubview(timerLabel)

        // Divider
        divider = CALayer()
        divider.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        divider.opacity = 0
        layer?.addSublayer(divider)

        // Yellow-tinted text background
        textBg = CALayer()
        textBg.backgroundColor = funYellow.cgColor
        textBg.cornerRadius = 8
        textBg.opacity = 0
        layer?.addSublayer(textBg)

        // Text
        scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.scrollerStyle = .overlay
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        scrollView.alphaValue = 0
        addSubview(scrollView)

        textView = NSTextView()
        textView.isEditable = true
        textView.isSelectable = true
        textView.font = NSFont(name: "American Typewriter", size: 12.5) ?? NSFont.systemFont(ofSize: 12)
        textView.textColor = NSColor(red: 0.88, green: 0.84, blue: 0.78, alpha: 0.9)
        textView.backgroundColor = .clear
        textView.drawsBackground = false
        textView.insertionPointColor = NSColor(red: 0.88, green: 0.84, blue: 0.78, alpha: 0.5)
        textView.textContainerInset = NSSize(width: 6, height: 6)
        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 3
        style.alignment = .center
        textView.defaultParagraphStyle = style
        textView.alignment = .center
        textView.typingAttributes = [
            .font: textView.font!,
            .foregroundColor: textView.textColor!,
            .paragraphStyle: style
        ]
        scrollView.documentView = textView

        // Copy pill — centered bottom
        copyBtn = NSView()
        copyBtn.wantsLayer = true
        copyBtn.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        copyBtn.layer?.cornerRadius = 14
        copyBtn.alphaValue = 0
        addSubview(copyBtn)

        copyLabel = NSTextField(labelWithString: "")
        copyLabel.alignment = .center
        copyLabel.attributedStringValue = styledCopy("COPY", alpha: 0.55)
        copyBtn.addSubview(copyLabel)

        let track = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        copyBtn.addTrackingArea(track)

        // Close
        xBtn = NSView()
        xBtn.wantsLayer = true
        xBtn.alphaValue = 0
        addSubview(xBtn)

        xLabel = NSTextField(labelWithString: "\u{00D7}")
        xLabel.font = NSFont(name: "Copperplate-Light", size: 12) ?? NSFont.systemFont(ofSize: 12, weight: .ultraLight)
        xLabel.textColor = NSColor.white.withAlphaComponent(0.25)
        xBtn.addSubview(xLabel)
    }

    // ── Styled copy label ───────────────────────────────────────

    private func styledCopy(_ text: String, alpha: CGFloat, kern: CGFloat = 3.0) -> NSAttributedString {
        let font = NSFont(name: "Copperplate", size: 10) ?? NSFont.systemFont(ofSize: 10, weight: .semibold)
        let str = NSMutableAttributedString(string: text)
        let range = NSRange(location: 0, length: str.length)
        str.addAttribute(.kern, value: kern, range: range)
        str.addAttribute(.font, value: font, range: range)
        str.addAttribute(.foregroundColor, value: NSColor.white.withAlphaComponent(alpha), range: range)
        return str
    }

    // ── Layout ──────────────────────────────────────────────────

    private func applyLayout(animate: Bool) {
        let sz = currentSize
        let dur = animate ? 0.25 : 0.0
        let isIdle = mode == .idle

        // Window
        if let w = self.window {
            let old = w.frame
            let anchor = NSPoint(x: old.maxX, y: old.minY)
            let nf = NSRect(x: anchor.x - sz.width, y: anchor.y, width: sz.width, height: sz.height)
            if animate {
                NSAnimationContext.runAnimationGroup { c in
                    c.duration = dur
                    c.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    w.animator().setFrame(nf, display: true)
                }
            } else {
                w.setFrame(nf, display: true)
            }
        }
        setFrameSize(sz)

        // Background — hidden in idle (just floating ear), visible otherwise
        let r: CGFloat = isIdle ? sz.height / 2 : (mode == .done ? 14 : sz.height / 2)
        vibrancy.frame = bounds
        tintLayer.frame = bounds
        grain.frame = bounds
        vibrancy.layer?.cornerRadius = r
        vibrancy.layer?.masksToBounds = true

        let path = CGPath(roundedRect: bounds, cornerWidth: r, cornerHeight: r, transform: nil)
        maskLayer.path = path

        NSAnimationContext.runAnimationGroup { c in
            c.duration = dur
            vibrancy.animator().alphaValue = isIdle ? 0 : 1
        }

        // Ear icon
        let earSz: CGFloat = isIdle ? 38 : (mode == .recording ? 22 : 14)
        let earX: CGFloat = isIdle ? (sz.width - earSz) / 2 : (mode == .recording ? 8 : 10)
        let earY: CGFloat = isIdle ? (sz.height - earSz) / 2 : (mode == .recording ? (sz.height - earSz) / 2 : sz.height - earSz - 8)
        earIcon.frame = NSRect(x: earX, y: earY, width: earSz, height: earSz)

        // Icon state — ear listens, lips speak
        switch mode {
        case .idle:      earIcon.image = drawPunkEar(size: 128)
        case .recording: earIcon.image = drawPunkEar(size: 128, recording: true)
        case .done:      earIcon.image = drawPunkLips(size: 128)
        }

        // Ring around ear
        let rr = earIcon.frame.insetBy(dx: -3, dy: -3)
        ring.path = CGPath(ellipseIn: rr, transform: nil)

        // Timer
        timerLabel.frame = NSRect(x: 36, y: (sz.height - 14) / 2, width: 70, height: 14)

        NSAnimationContext.runAnimationGroup { c in
            c.duration = dur
            timerLabel.animator().alphaValue = mode == .recording ? 1 : 0
            ring.opacity = mode == .recording ? 1 : 0
            scrollView.animator().alphaValue = mode == .done ? 1 : 0
            copyBtn.animator().alphaValue = mode == .done ? 1 : 0
            xBtn.animator().alphaValue = mode == .done ? 1 : 0
            divider.opacity = mode == .done ? 1 : 0
            textBg.opacity = mode == .done ? 1 : 0
        }

        // Done layout
        if mode == .done {
            let m: CGFloat = 12
            let copyH: CGFloat = 28
            let copyW: CGFloat = 80

            xBtn.frame = NSRect(x: sz.width - 24, y: sz.height - 22, width: 16, height: 16)
            xLabel.frame = NSRect(x: 0, y: -1, width: 16, height: 16)

            let textTop = sz.height - 30
            let textBot = copyH + m * 2 + 4
            let textFrame = NSRect(x: m, y: textBot, width: sz.width - m * 2, height: textTop - textBot)
            scrollView.frame = textFrame
            textBg.frame = CGRect(x: m - 2, y: textBot - 2, width: sz.width - m * 2 + 4, height: textTop - textBot + 4)
            textView.setFrameSize(NSSize(width: scrollView.frame.width, height: max(scrollView.frame.height, 40)))

            divider.frame = CGRect(x: m, y: textBot - 6, width: sz.width - m * 2, height: 0.5)

            // Copy pill — centered
            let copyX = (sz.width - copyW) / 2
            let copyY = m
            copyBtn.frame = NSRect(x: copyX, y: copyY, width: copyW, height: copyH)
            // Center label vertically — Copperplate sits low, nudge up
            let labelH: CGFloat = 14
            copyLabel.frame = NSRect(x: 0, y: (copyH - labelH) / 2, width: copyW, height: labelH)
        }

        if mode == .recording { startPulse() } else { stopPulse() }
    }

    private func startPulse() {
        guard ring.animation(forKey: "p") == nil else { return }
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = 0.8; a.toValue = 0.1
        a.duration = 0.8; a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        ring.add(a, forKey: "p")
    }

    private func stopPulse() { ring.removeAnimation(forKey: "p") }

    // ── Hover ───────────────────────────────────────────────────

    override func mouseEntered(with event: NSEvent) {
        guard mode == .done else { return }
        copyBtn.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.12).cgColor
        copyLabel.attributedStringValue = styledCopy(copyLabel.stringValue, alpha: 0.85)
    }

    override func mouseExited(with event: NSEvent) {
        guard mode == .done else { return }
        copyBtn.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        copyLabel.attributedStringValue = styledCopy(copyLabel.stringValue, alpha: 0.55)
    }

    // ── Click ───────────────────────────────────────────────────

    private var mouseDownOrigin: NSPoint = .zero

    override func mouseDown(with event: NSEvent) {
        mouseDownOrigin = NSEvent.mouseLocation
        super.mouseDown(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        guard !transcribing else { return }
        let now = NSEvent.mouseLocation
        let dx = now.x - mouseDownOrigin.x, dy = now.y - mouseDownOrigin.y
        guard dx * dx + dy * dy < 16 else { return }

        let p = convert(event.locationInWindow, from: nil)
        switch mode {
        case .idle:      startRec()
        case .recording: stopRec()
        case .done:
            if copyBtn.frame.contains(p)         { doCopy() }
            else if xBtn.frame.contains(p)       { doClose() }
            else if earIcon.frame.contains(p)    { reset(); startRec() } // click lips → re-record
            else if scrollView.frame.contains(p) { super.mouseUp(with: event) }
        }
    }

    // ── Keys ────────────────────────────────────────────────────

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard !transcribing else { return }
        switch event.keyCode {
        case 49, 36:
            if mode == .idle { startRec() } else if mode == .recording { stopRec() }
        case 8 where event.modifierFlags.contains(.command):
            if mode == .done { doCopy() }
        case 53: doClose()
        default: super.keyDown(with: event)
        }
    }

    // ── Actions ─────────────────────────────────────────────────

    private func startRec() {
        recStart = Date()
        captureStart()
        mode = .recording
        applyLayout(animate: true)
        startTick()
    }

    private func stopRec() {
        captureStop()
        tick?.invalidate()
        transcribing = true

        earIcon.image = drawPunkEar(size: 128)
        earIcon.alphaValue = 0.3
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.toValue = Double.pi * 2; spin.duration = 0.6; spin.repeatCount = .infinity
        ring.strokeColor = NSColor.white.withAlphaComponent(0.2).cgColor
        ring.opacity = 0.5; ring.add(spin, forKey: "spin")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self, let url = self.tempURL else { return }
            let txt = self.whisper(url)
            try? FileManager.default.removeItem(at: url)
            self.tempURL = nil
            DispatchQueue.main.async {
                self.ring.removeAnimation(forKey: "spin")
                self.ring.strokeColor = punkPink.cgColor
                self.earIcon.alphaValue = 1
                self.transcribing = false
                if !txt.isEmpty { self.textView.string = txt }
                self.mode = .done
                self.applyLayout(animate: true)
                self.window?.makeFirstResponder(self)
            }
        }
    }

    private func doCopy() {
        let t = textView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(t, forType: .string)
        copyLabel.attributedStringValue = styledCopy("COPIED", alpha: 0.9, kern: 3.5)
        copyBtn.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.15).cgColor
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.reset() }
    }

    private func doClose() {
        if mode == .recording { captureStop(); tick?.invalidate() }
        reset()
    }

    private func reset() {
        textView.string = ""
        recStart = nil
        tick?.invalidate()
        timerLabel.stringValue = ""
        copyLabel.attributedStringValue = styledCopy("COPY", alpha: 0.55)
        copyBtn.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        mode = .idle
        applyLayout(animate: true)
    }

    // ── Timer ───────────────────────────────────────────────────

    private func startTick() {
        tick?.invalidate()
        tick = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self, let s = self.recStart else { return }
            let e = Date().timeIntervalSince(s)
            self.timerLabel.stringValue = String(format: "%d:%02d", Int(e) / 60, Int(e) % 60)
            if e >= 600 { self.stopRec() }
        }
    }

    // ── Audio ───────────────────────────────────────────────────

    private func captureStart() {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("vw_\(ProcessInfo.processInfo.globallyUniqueString).wav")
        tempURL = url
        let node = engine.inputNode
        let fmt = node.outputFormat(forBus: 0)
        do { audioFile = try AVAudioFile(forWriting: url, settings: fmt.settings) } catch { return }
        node.installTap(onBus: 0, bufferSize: 4096, format: fmt) { [weak self] b, _ in
            try? self?.audioFile?.write(from: b)
        }
        engine.prepare()
        do { try engine.start() } catch {}
    }

    private func captureStop() {
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        audioFile = nil
    }

    private func whisper(_ url: URL) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: WHISPER_CLI)
        p.arguments = ["-m", WHISPER_MODEL, "-f", url.path, "-l", "en", "-t", "4", "--no-timestamps", "-np"]
        let pipe = Pipe()
        p.standardOutput = pipe; p.standardError = FileHandle.nullDevice
        do { try p.run(); p.waitUntilExit() } catch { return "" }
        return (String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "")
            .replacingOccurrences(of: "[BLANK_AUDIO]", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// ── Launch ──────────────────────────────────────────────────────

let app = NSApplication.shared
let d = AppDelegate()
app.delegate = d
app.setActivationPolicy(.accessory)
app.run()

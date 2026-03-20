#!/usr/bin/env swift

/*
 * Voice Widget — On-device transcription. Zero bloat.
 * Zipped lips float on your desktop. Click to unzip. Speak.
 * Ear listens. Lips speak your words back. Auto-copied.
 * Whisper. Local only. Audio never saved. Sovereign.
 */

import Cocoa
import AVFoundation

// ── Paths ───────────────────────────────────────────────────────

let bundle = Bundle.main
// Use homebrew whisper-cli directly — bundled copy has broken @rpath for libwhisper
let WHISPER_CLI = "/opt/homebrew/bin/whisper-cli"
let WHISPER_MODEL = bundle.path(forResource: "ggml-base.en", ofType: "bin")
    ?? NSString("~/.local/share/whisper-models/ggml-base.en.bin").expandingTildeInPath

// ── Colors ──────────────────────────────────────────────────────

let earYellow  = NSColor(red: 1.0,  green: 0.85, blue: 0.1,  alpha: 1)    // pulse ring
let brassGold  = NSColor(red: 0.72, green: 0.58, blue: 0.2,  alpha: 1)    // confirm flash
let punkPink   = NSColor(red: 0.95, green: 0.2,  blue: 0.45, alpha: 1)    // timer warning
let funYellow  = NSColor(red: 1.0,  green: 0.92, blue: 0.3,  alpha: 0.08) // text bg tint

// ── Lip Icon Loading ────────────────────────────────────────────

/// Load the hand-drawn lips PNG from bundle or fallback path
func loadLipsImage() -> NSImage {
    if let path = Bundle.main.path(forResource: "lips", ofType: "png"),
       let img = NSImage(contentsOfFile: path) { return img }
    if let img = NSImage(contentsOfFile: NSString("~/repos/voice-widget/lips.png").expandingTildeInPath) { return img }
    // Fallback: empty image (shouldn't happen)
    return NSImage(size: NSSize(width: 128, height: 128))
}

/// Tint an image with a color overlay (multiply-style)
func tintImage(_ image: NSImage, color: NSColor, alpha: CGFloat = 1.0) -> NSImage {
    let result = NSImage(size: image.size)
    result.lockFocus()
    image.draw(in: NSRect(origin: .zero, size: image.size),
               from: .zero, operation: .sourceOver, fraction: alpha)
    color.withAlphaComponent(0.5).set()
    NSRect(origin: .zero, size: image.size).fill(using: .sourceAtop)
    result.unlockFocus()
    return result
}

/// Load the spray paint X overlay
func loadXOverlay() -> NSImage {
    if let path = Bundle.main.path(forResource: "x_overlay", ofType: "png"),
       let img = NSImage(contentsOfFile: path) { return img }
    if let img = NSImage(contentsOfFile: NSString("~/repos/voice-widget/x_overlay.png").expandingTildeInPath) { return img }
    return NSImage(size: NSSize(width: 128, height: 128))
}

let xOverlay = loadXOverlay()

/// Composite spray paint X over lips — zipProgress controls opacity/scale
func addXToImage(_ image: NSImage, zipProgress: CGFloat) -> NSImage {
    let result = NSImage(size: image.size)
    result.lockFocus()
    image.draw(in: NSRect(origin: .zero, size: image.size))

    let zp = max(0, min(1, zipProgress))
    if zp > 0.05 {
        let w = image.size.width
        let h = image.size.height
        // Center the X over the mouth area, scale with progress
        let xSize = w * 0.7 * zp
        let xH = xSize * (CGFloat(xOverlay.size.height) / CGFloat(xOverlay.size.width))
        let xX = (w - xSize) / 2
        let xY = (h - xH) / 2 - h * 0.05  // slightly below center (mouth area)
        xOverlay.draw(in: NSRect(x: xX, y: xY, width: xSize, height: xH),
                      from: .zero, operation: .sourceOver, fraction: min(1.0, zp * 1.2))
    }

    result.unlockFocus()
    return result
}

// ── Ear Icon Loading ────────────────────────────────────────────

func loadEarImage() -> NSImage {
    if let path = Bundle.main.path(forResource: "ear", ofType: "png"),
       let img = NSImage(contentsOfFile: path) { return img }
    if let img = NSImage(contentsOfFile: NSString("~/repos/voice-widget/ear.png").expandingTildeInPath) { return img }
    return NSImage(size: NSSize(width: 128, height: 128))
}

/// Colorize the ear: tint lines to mint green, gold piercings
func colorizeEar(_ lineArt: NSImage) -> NSImage {
    let result = NSImage(size: lineArt.size)
    result.lockFocus()
    let rect = NSRect(origin: .zero, size: lineArt.size)

    // Draw line art at full strength
    lineArt.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)

    // Tint all lines mint green (sourceAtop only affects non-transparent pixels)
    NSColor(red: 0.3, green: 0.85, blue: 0.6, alpha: 1.0).set()
    rect.fill(using: .sourceAtop)

    result.unlockFocus()
    return result
}

// Cached lip images — built once at launch
let lipsBase = loadLipsImage()
let lipsOpen = lipsBase
let lipsMuted = tintImage(lipsBase, color: NSColor(red: 0.4, green: 0.25, blue: 0.3, alpha: 1), alpha: 0.7)

// Cached ear image — colorized once at launch
let earBase = loadEarImage()
let earColored = colorizeEar(earBase)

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
        // Preflight mic permission
        AVCaptureDevice.requestAccess(for: .audio) { _ in }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let b = statusItem.button {
            // Scale ear line art to menu bar size
            let icon = NSImage(size: NSSize(width: 18, height: 18))
            icon.lockFocus()
            // Ear is taller than wide — fit to height, center horizontally
            let aspect = earBase.size.width / earBase.size.height
            let drawH: CGFloat = 16
            let drawW = drawH * aspect
            let drawX = (18 - drawW) / 2
            earBase.draw(in: NSRect(x: drawX, y: 1, width: drawW, height: drawH))
            icon.unlockFocus()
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
            m.addItem(NSMenuItem(title: "Show / Hide", action: #selector(toggleWindow), keyEquivalent: ""))
            m.addItem(NSMenuItem.separator())
            m.addItem(NSMenuItem(title: "Restart", action: #selector(doRestart), keyEquivalent: "r"))
            m.addItem(NSMenuItem(title: "Force Quit", action: #selector(NSApp.terminate), keyEquivalent: "q"))
            statusItem.menu = m
            statusItem.button?.performClick(nil)
            DispatchQueue.main.async { self.statusItem.menu = nil }
            return
        }
        toggleWindow()
    }

    @objc func toggleWindow() {
        window.isVisible ? window.orderOut(nil) : window.makeKeyAndOrderFront(nil)
    }

    @objc func doRestart() {
        let url = Bundle.main.bundleURL
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = [url.path]
        try? task.run()
        NSApp.terminate(nil)
    }
}

// ── View ────────────────────────────────────────────────────────

class PillView: NSView {

    enum Mode { case idle, recording, transcribing, result, empty, error }
    private(set) var mode: Mode = .idle

    // Background layers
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
    private var statusLabel: NSTextField!

    // Audio — fresh engine per session
    private var activeEngine: AVAudioEngine?
    private var audioFile: AVAudioFile?
    private var tempURL: URL?
    private var recStart: Date?
    private var tick: Timer?
    private var whisperProcess: Process?

    // Timers
    private var zipTimer: Timer?
    private var autoDismiss: Timer?
    private var editing = false

    // Geometry
    private let S_IDLE       = NSSize(width: 48, height: 48)
    private let S_RECORDING  = NSSize(width: 140, height: 44)
    private let S_RESULT     = NSSize(width: 280, height: 200)
    private let S_STATUS     = NSSize(width: 140, height: 44)

    var currentSize: NSSize {
        switch mode {
        case .idle:                          return S_IDLE
        case .recording, .transcribing:      return S_RECORDING
        case .result:                        return S_RESULT
        case .empty, .error:                 return S_STATUS
        }
    }

    override init(frame: NSRect) {
        super.init(frame: NSRect(origin: .zero, size: NSSize(width: 48, height: 48)))
        wantsLayer = true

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
        // Icon — zipped lips when idle
        earIcon = NSImageView()
        earIcon.image = addXToImage(lipsMuted, zipProgress: 1.0)
        earIcon.imageScaling = .scaleProportionallyUpOrDown
        addSubview(earIcon)

        // Ring pulse
        ring = CAShapeLayer()
        ring.fillColor = nil
        ring.strokeColor = earYellow.cgColor
        ring.lineWidth = 1.5
        ring.opacity = 0
        layer?.addSublayer(ring)

        // Timer
        timerLabel = NSTextField(labelWithString: "")
        timerLabel.font = NSFont(name: "Copperplate", size: 11) ?? NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        timerLabel.textColor = NSColor.white.withAlphaComponent(0.65)
        timerLabel.alphaValue = 0
        addSubview(timerLabel)

        // Status label (for empty/error states)
        statusLabel = NSTextField(labelWithString: "")
        statusLabel.font = NSFont(name: "Copperplate", size: 10) ?? NSFont.systemFont(ofSize: 10, weight: .medium)
        statusLabel.textColor = NSColor.white.withAlphaComponent(0.5)
        statusLabel.alphaValue = 0
        statusLabel.alignment = .center
        addSubview(statusLabel)

        // Divider
        divider = CALayer()
        divider.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        divider.opacity = 0
        layer?.addSublayer(divider)

        // Text bg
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

        // Copy pill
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
        // Window resize — anchor bottom-right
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

        // Background
        let r: CGFloat = isIdle ? sz.height / 2 : (mode == .result ? 14 : sz.height / 2)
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

        // Icon sizing per state
        let earSz: CGFloat
        let earX: CGFloat
        let earY: CGFloat

        switch mode {
        case .idle:
            earSz = 44
            earX = (sz.width - earSz) / 2
            earY = (sz.height - earSz) / 2
        case .recording, .transcribing:
            earSz = 26
            earX = 8
            earY = (sz.height - earSz) / 2
        case .result:
            earSz = 16
            earX = 10
            earY = sz.height - earSz - 8
        case .empty, .error:
            earSz = 22
            earX = 8
            earY = (sz.height - earSz) / 2
        }
        earIcon.frame = NSRect(x: earX, y: earY, width: earSz, height: earSz)

        // Icon image per state
        switch mode {
        case .idle:         earIcon.image = addXToImage(lipsMuted, zipProgress: 1.0)
        case .recording:    earIcon.image = earColored
        case .transcribing: earIcon.image = addXToImage(lipsMuted, zipProgress: 0.5)
        case .result:       earIcon.image = lipsOpen
        case .empty:        earIcon.image = addXToImage(lipsMuted, zipProgress: 1.0)
        case .error:        earIcon.image = addXToImage(lipsMuted, zipProgress: 0.3)
        }

        // Ring
        let rr = earIcon.frame.insetBy(dx: -3, dy: -3)
        ring.path = CGPath(ellipseIn: rr, transform: nil)

        // Timer
        timerLabel.frame = NSRect(x: 40, y: (sz.height - 14) / 2, width: 80, height: 14)

        // Status label
        statusLabel.frame = NSRect(x: 36, y: (sz.height - 14) / 2, width: sz.width - 44, height: 14)

        NSAnimationContext.runAnimationGroup { c in
            c.duration = dur
            timerLabel.animator().alphaValue = mode == .recording ? 1 : 0
            ring.opacity = (mode == .recording || mode == .transcribing) ? 1 : 0
            scrollView.animator().alphaValue = mode == .result ? 1 : 0
            copyBtn.animator().alphaValue = mode == .result ? 1 : 0
            xBtn.animator().alphaValue = mode == .result ? 1 : 0
            divider.opacity = mode == .result ? 1 : 0
            textBg.opacity = mode == .result ? 1 : 0
            statusLabel.animator().alphaValue = (mode == .empty || mode == .error || mode == .transcribing) ? 1 : 0
        }

        // Result layout
        if mode == .result {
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

            let copyX = (sz.width - copyW) / 2
            let copyY = m
            copyBtn.frame = NSRect(x: copyX, y: copyY, width: copyW, height: copyH)
            copyLabel.sizeToFit()
            let lblSz = copyLabel.frame.size
            copyLabel.frame = NSRect(
                x: (copyW - lblSz.width) / 2,
                y: (copyH - lblSz.height) / 2 - 1, // nudge for Copperplate baseline
                width: lblSz.width,
                height: lblSz.height
            )
        }

        // Animations per state
        switch mode {
        case .recording:    startPulse()
        case .transcribing: startVibrate()
        default:            stopPulse(); stopVibrate()
        }
    }

    // ── Animations ──────────────────────────────────────────────

    private func startPulse() {
        guard ring.animation(forKey: "p") == nil else { return }
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = 0.8; a.toValue = 0.15
        a.duration = 0.8; a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        ring.add(a, forKey: "p")
    }

    private func stopPulse() { ring.removeAnimation(forKey: "p") }

    private func startVibrate() {
        guard earIcon.layer?.animation(forKey: "vib") == nil else { return }
        let a = CAKeyframeAnimation(keyPath: "transform.translation.x")
        a.values = [0, -1.5, 1.5, -1, 1, -0.5, 0.5, 0]
        a.duration = 0.4
        a.repeatCount = .infinity
        earIcon.layer?.add(a, forKey: "vib")
        // Pulsing ring too
        ring.strokeColor = NSColor.white.withAlphaComponent(0.2).cgColor
        let rp = CABasicAnimation(keyPath: "opacity")
        rp.fromValue = 0.5; rp.toValue = 0.1
        rp.duration = 0.3; rp.autoreverses = true
        rp.repeatCount = .infinity
        ring.add(rp, forKey: "p")
    }

    private func stopVibrate() {
        earIcon.layer?.removeAnimation(forKey: "vib")
        ring.strokeColor = earYellow.cgColor
    }

    private func animateZip() {
        var progress: CGFloat = 0
        earIcon.image = addXToImage(lipsMuted, zipProgress: 0)
        zipTimer?.invalidate()
        zipTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] t in
            guard let self else { t.invalidate(); return }
            progress += 0.06
            if progress >= 1.0 {
                progress = 1.0
                t.invalidate()
                self.zipTimer = nil
            }
            self.earIcon.image = addXToImage(lipsMuted, zipProgress: progress)
        }
    }

    private func flashConfirm() {
        // Brief brass gold flash on the background
        let flash = CALayer()
        flash.frame = bounds
        flash.backgroundColor = brassGold.withAlphaComponent(0.15).cgColor
        flash.cornerRadius = vibrancy.layer?.cornerRadius ?? 14
        layer?.addSublayer(flash)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            flash.removeFromSuperlayer()
        }
    }

    // ── Hover ───────────────────────────────────────────────────

    override func mouseEntered(with event: NSEvent) {
        guard mode == .result else { return }
        copyBtn.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.12).cgColor
        copyLabel.attributedStringValue = styledCopy(copyLabel.stringValue, alpha: 0.85)
    }

    override func mouseExited(with event: NSEvent) {
        guard mode == .result else { return }
        copyBtn.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        copyLabel.attributedStringValue = styledCopy(copyLabel.stringValue, alpha: 0.55)
    }

    // ── Click ───────────────────────────────────────────────────

    private var mouseDownOrigin: NSPoint = .zero
    private var didDrag = false

    override func mouseDown(with event: NSEvent) {
        mouseDownOrigin = NSEvent.mouseLocation
        didDrag = false

        // In all modes: allow drag by tracking mouse movement
        // The window will move with the cursor
        guard let w = self.window else { return }
        let origFrame = w.frame

        while true {
            guard let next = w.nextEvent(matching: [.leftMouseUp, .leftMouseDragged]) else { break }
            if next.type == .leftMouseUp {
                // Deliver the mouseUp
                mouseUp(with: next)
                return
            }
            // Dragging
            let current = NSEvent.mouseLocation
            let dx = current.x - mouseDownOrigin.x
            let dy = current.y - mouseDownOrigin.y
            if dx * dx + dy * dy > 9 { didDrag = true }
            if didDrag {
                w.setFrameOrigin(NSPoint(x: origFrame.origin.x + dx, y: origFrame.origin.y + dy))
            }
        }
    }

    override func mouseUp(with event: NSEvent) {
        guard !didDrag else { return }

        let p = convert(event.locationInWindow, from: nil)
        switch mode {
        case .idle:
            startRec()
        case .recording:
            stopRec()
        case .transcribing:
            cancelTranscription()
        case .result:
            if copyBtn.frame.contains(p)         { doCopy() }
            else if xBtn.frame.contains(p)       { doClose() }
            else if earIcon.frame.contains(p)    { resetQuick(); startRec() }
            else if scrollView.frame.contains(p) {
                // Click into text = cancel auto-dismiss, enter edit mode
                editing = true
                autoDismiss?.invalidate()
                autoDismiss = nil
                super.mouseUp(with: event)
            }
        case .empty, .error:
            resetWithZip()
        }
    }

    // ── Keys ────────────────────────────────────────────────────

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 49, 36: // space, return
            if mode == .idle { startRec() }
            else if mode == .recording { stopRec() }
            else if mode == .transcribing { cancelTranscription() }
        case 8 where event.modifierFlags.contains(.command): // cmd+c
            if mode == .result { doCopy() }
        case 53: // esc
            if mode == .transcribing { cancelTranscription() }
            else { doClose() }
        default: super.keyDown(with: event)
        }
    }

    // ── Actions ─────────────────────────────────────────────────

    private func startRec() {
        // Minimum viable check
        guard FileManager.default.fileExists(atPath: WHISPER_CLI) else {
            showError("whisper-cli not found")
            return
        }
        guard FileManager.default.fileExists(atPath: WHISPER_MODEL) else {
            showError("whisper model not found")
            return
        }

        recStart = Date()
        guard captureStart() else { return }
        mode = .recording
        applyLayout(animate: true)
        startTick()
    }

    private func stopRec() {
        captureStop()
        tick?.invalidate()

        // Check minimum duration
        if let start = recStart, Date().timeIntervalSince(start) < 0.5 {
            showEmpty("Too short")
            return
        }

        mode = .transcribing
        statusLabel.stringValue = "PROCESSING"
        earIcon.alphaValue = 0.6
        applyLayout(animate: true)

        // Transcription timeout
        let timeout = DispatchWorkItem { [weak self] in
            self?.whisperProcess?.terminate()
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + 30, execute: timeout)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self, let url = self.tempURL else { return }
            // Close the audio file on this thread to finalize WAV header
            autoreleasepool { self.audioFile = nil }
            let txt = self.whisper(url)
            timeout.cancel()
            try? FileManager.default.removeItem(at: url)
            self.tempURL = nil
            DispatchQueue.main.async {
                self.earIcon.alphaValue = 1
                guard self.mode == .transcribing else { return } // cancelled

                if txt.isEmpty {
                    self.showEmpty("Nothing heard")
                } else {
                    self.textView.string = txt
                    // Auto-copy to clipboard
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(txt, forType: .string)
                    self.copyLabel.attributedStringValue = self.styledCopy("COPIED", alpha: 0.9, kern: 3.5)
                    self.mode = .result
                    self.applyLayout(animate: true)
                    self.flashConfirm()
                    self.window?.makeFirstResponder(self)
                    // Auto-dismiss after 2s unless user edits
                    self.editing = false
                    self.autoDismiss?.invalidate()
                    self.autoDismiss = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in
                        guard let self, !self.editing else { return }
                        self.resetWithZip()
                    }
                }
            }
        }
    }

    private func cancelTranscription() {
        whisperProcess?.terminate()
        whisperProcess = nil
        if let url = tempURL {
            try? FileManager.default.removeItem(at: url)
            tempURL = nil
        }
        earIcon.alphaValue = 1
        resetWithZip()
    }

    private func showEmpty(_ msg: String) {
        mode = .empty
        statusLabel.stringValue = msg
        applyLayout(animate: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            guard let self, self.mode == .empty else { return }
            self.resetWithZip()
        }
    }

    private func showError(_ msg: String) {
        mode = .error
        statusLabel.stringValue = msg
        applyLayout(animate: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            guard let self, self.mode == .error else { return }
            self.resetWithZip()
        }
    }

    private func doCopy() {
        let t = textView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(t, forType: .string)
        copyLabel.attributedStringValue = styledCopy("COPIED", alpha: 0.9, kern: 3.5)
        copyBtn.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.15).cgColor
        flashConfirm()
        autoDismiss?.invalidate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.resetWithZip() }
    }

    private func doClose() {
        autoDismiss?.invalidate(); autoDismiss = nil
        if mode == .recording { captureStop(); tick?.invalidate() }
        resetWithZip()
    }

    private func resetWithZip() {
        autoDismiss?.invalidate(); autoDismiss = nil
        editing = false
        textView.string = ""
        recStart = nil
        tick?.invalidate()
        timerLabel.stringValue = ""
        statusLabel.stringValue = ""
        copyLabel.attributedStringValue = styledCopy("COPY", alpha: 0.55)
        copyBtn.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        mode = .idle
        applyLayout(animate: true)
        animateZip()
    }

    private func resetQuick() {
        autoDismiss?.invalidate(); autoDismiss = nil
        editing = false
        textView.string = ""
        recStart = nil
        tick?.invalidate()
        timerLabel.stringValue = ""
        statusLabel.stringValue = ""
        copyLabel.attributedStringValue = styledCopy("COPY", alpha: 0.55)
        copyBtn.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        mode = .idle
        applyLayout(animate: false)
    }

    // ── Timer ───────────────────────────────────────────────────

    private func startTick() {
        tick?.invalidate()
        tick = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self, let s = self.recStart else { return }
            let e = Date().timeIntervalSince(s)
            self.timerLabel.stringValue = String(format: "%d:%02d", Int(e) / 60, Int(e) % 60)
            // Warning at 9 minutes
            if e >= 540 {
                self.timerLabel.textColor = punkPink.withAlphaComponent(0.8)
            }
            if e >= 600 { self.stopRec() }
        }
    }

    // ── Audio ───────────────────────────────────────────────────

    @discardableResult
    private func captureStart() -> Bool {
        // Fresh engine each session — avoids stale state after stop
        activeEngine = AVAudioEngine()
        guard let eng = activeEngine else { return false }

        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("vw_\(ProcessInfo.processInfo.globallyUniqueString).wav")
        tempURL = url
        let node = eng.inputNode
        let fmt = node.outputFormat(forBus: 0)

        // Write native hardware format — whisper resamples internally
        do {
            audioFile = try AVAudioFile(forWriting: url, settings: fmt.settings)
        } catch {
            showError("Mic unavailable")
            return false
        }

        node.installTap(onBus: 0, bufferSize: 4096, format: fmt) { [weak self] buffer, _ in
            try? self?.audioFile?.write(from: buffer)
        }

        eng.prepare()
        do {
            try eng.start()
            return true
        } catch {
            node.removeTap(onBus: 0)
            audioFile = nil
            showError("Mic unavailable")
            return false
        }
    }

    private func captureStop() {
        guard let eng = activeEngine else { return }
        eng.inputNode.removeTap(onBus: 0)
        eng.stop()
        // Don't nil audioFile here — pass it to background thread for proper close
        activeEngine = nil
        timerLabel.textColor = NSColor.white.withAlphaComponent(0.65)
    }

    private func whisper(_ url: URL) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: WHISPER_CLI)
        p.arguments = ["-m", WHISPER_MODEL, "-f", url.path, "-l", "en", "-t", "4", "--no-timestamps", "-np"]
        let pipe = Pipe()
        p.standardOutput = pipe; p.standardError = FileHandle.nullDevice
        whisperProcess = p
        do { try p.run() } catch { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile() // read BEFORE wait
        p.waitUntilExit()
        whisperProcess = nil
        return (String(data: data, encoding: .utf8) ?? "")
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

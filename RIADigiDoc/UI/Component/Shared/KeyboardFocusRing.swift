// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import SwiftUI
import UIKit

/// Draws a high-contrast outline around whatever Full Keyboard Access has focused, app-wide.
///
/// The system focus effect on filled controls is only a faint tint, and SwiftUI offers no way to restyle it:
/// `.focusable()` + `@FocusState` can detect focus but breaks Space activation on buttons. Full Keyboard Access
/// drives the UIKit focus system, so this observes that instead and draws the outline in a separate,
/// non-interactive window above the app. Controls stay untouched and keep their native activation.
@MainActor
final class KeyboardFocusRing {
    static let shared = KeyboardFocusRing()

    private var isStarted = false
    private var displayLink: CADisplayLink?
    private var window: UIWindow?
    private let ringView = FocusRingView()

    private init() {}

    func start() {
        guard !isStarted else { return }
        isStarted = true

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(focusDidChange),
            name: UIFocusSystem.didUpdateNotification,
            object: nil
        )
    }

    @objc private func focusDidChange() {
        updateRing()
        if !ringView.isHidden {
            startTracking()
        }
    }

    private func currentFocusedItem() -> UIFocusItem? {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .filter { $0 !== window }
        return windows.lazy.compactMap { UIFocusSystem.focusSystem(for: $0)?.focusedItem }.first
    }

    private func startTracking() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(displayLinkDidFire))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func displayLinkDidFire() {
        updateRing()
    }

    private func updateRing() {
        guard
            let item = currentFocusedItem(),
            let (frame, hostWindow) = Self.screenFrame(of: item),
            let overlay = overlayWindow(for: hostWindow)
        else {
            hideRing()
            return
        }

        let style = hostWindow.traitCollection.userInterfaceStyle
        let ringFrame = overlay.convert(frame, from: hostWindow.screen.coordinateSpace)
        if overlay.overrideUserInterfaceStyle != style || ringView.frame != ringFrame {
            overlay.overrideUserInterfaceStyle = style
            ringView.frame = ringFrame
            ringView.setNeedsLayout()
        }
        ringView.isHidden = false
    }

    private func hideRing() {
        displayLink?.invalidate()
        displayLink = nil
        ringView.isHidden = true
    }

    private func overlayWindow(for hostWindow: UIWindow) -> UIWindow? {
        if let window, window.windowScene === hostWindow.windowScene {
            return window
        }
        guard let windowScene = hostWindow.windowScene else { return nil }

        let overlay = PassthroughWindow(windowScene: windowScene)
        overlay.windowLevel = .normal + 1
        overlay.backgroundColor = .clear
        overlay.isUserInteractionEnabled = false
        overlay.accessibilityElementsHidden = true
        overlay.addSubview(ringView)
        overlay.isHidden = false
        window = overlay
        return overlay
    }

    /// The focused item's frame in screen coordinates, and the app window that contains it.
    private static func screenFrame(of item: UIFocusItem) -> (CGRect, UIWindow)? {
        if let view = item as? UIView, let hostWindow = view.window {
            return (view.convert(view.bounds, to: hostWindow.screen.coordinateSpace), hostWindow)
        }

        var environment = item.parentFocusEnvironment
        while let current = environment {
            if let container = current.focusItemContainer,
               let hostWindow = (current as? UIView)?.window {
                let frame = container.coordinateSpace.convert(item.frame, to: hostWindow.screen.coordinateSpace)
                return (frame, hostWindow)
            }
            environment = current.parentFocusEnvironment
        }
        return nil
    }
}

/// A window that never takes touches or becomes key, so the app underneath behaves as if it weren't there.
private final class PassthroughWindow: UIWindow {
    override var canBecomeKey: Bool { false }

    override func hitTest(_: CGPoint, with _: UIEvent?) -> UIView? { nil }
}

/// Two concentric strokes outside the focused frame, after a small clearance: a background-coloured ring,
/// then a label-coloured ring.
/// One of the two always contrasts with whatever is behind it, in light and dark mode.
private final class FocusRingView: UIView {
    private static let lineWidth: CGFloat = 2
    /// Clear space between the element (and the system's own focus cursor on its edge) and the ring.
    private static let clearance: CGFloat = 3
    private static let maxCornerRadius: CGFloat = 12

    private let gapLayer = CAShapeLayer()
    private let ringLayer = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isHidden = true
        for layer in [gapLayer, ringLayer] {
            layer.fillColor = UIColor.clear.cgColor
            layer.lineWidth = Self.lineWidth
            self.layer.addSublayer(layer)
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let radius = min(Self.maxCornerRadius, bounds.height / 2)
        gapLayer.path = path(outset: Self.clearance + Self.lineWidth / 2, baseRadius: radius)
        ringLayer.path = path(outset: Self.clearance + Self.lineWidth * 1.5, baseRadius: radius)
        gapLayer.strokeColor = UIColor.systemBackground.resolvedColor(with: traitCollection).cgColor
        ringLayer.strokeColor = UIColor.label.resolvedColor(with: traitCollection).cgColor
    }

    private func path(outset: CGFloat, baseRadius: CGFloat) -> CGPath {
        UIBezierPath(
            roundedRect: bounds.insetBy(dx: -outset, dy: -outset),
            cornerRadius: baseRadius + outset
        ).cgPath
    }
}

extension View {
    /// Inner padding for a button's label, so the system focus cursor drawn on the button's edge doesn't touch its
    /// content. Pair it with `focusCursorPaddingCompensation` on the button so the layout stays unchanged.
    func focusCursorPadding(_ edges: Edge.Set = .all) -> some View {
        padding(edges, Dimensions.Padding.XSPadding)
    }

    /// Cancels `focusCursorPadding` in the surrounding layout. Apply to the button itself.
    func focusCursorPaddingCompensation(_ edges: Edge.Set = .all) -> some View {
        padding(edges, -Dimensions.Padding.XSPadding)
    }

    /// Starts the app-wide keyboard focus outline. Apply once, at the root of the scene.
    func keyboardFocusRing() -> some View {
        onAppear { KeyboardFocusRing.shared.start() }
    }
}

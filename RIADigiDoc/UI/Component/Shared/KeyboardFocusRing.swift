// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import SwiftUI
import UIKit
import UtilsLib

@MainActor
final class KeyboardFocusRing: Loggable {
    static let shared = KeyboardFocusRing()

    private static let trackingFrameRate = CAFrameRateRange(minimum: 10, maximum: 30, preferred: 30)

    private var isStarted = false
    private weak var focusSystem: UIFocusSystem?
    private var displayLink: CADisplayLink?
    private var window: UIWindow?
    private let ringView = FocusRingView()
    private var lastUnresolvedItemType: String?
    private var isHiddenByTouch = false
    private let observedWindows = NSHashTable<UIWindow>.weakObjects()

    private init() {}

    func start() {
        guard !isStarted else { return }
        isStarted = true

        if #available(iOS 26, *) {
            _ = NotificationCenter.default.addObserver(of: UIFocusSystem.self, for: .didUpdate) { [weak self] message in
                self?.focusDidChange(in: message.focusSystem)
            }
            _ = NotificationCenter.default.addObserver(of: UIScene.self, for: .didActivate) { [weak self] message in
                self?.refreshFocus(in: message.scene)
            }
        } else {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(focusDidChange(_:)),
                name: UIFocusSystem.didUpdateNotification,
                object: nil
            )
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(sceneDidActivate(_:)),
                name: UIScene.didActivateNotification,
                object: nil
            )
        }
    }

    @objc private func focusDidChange(_ notification: Notification) {
        let context = notification.userInfo?[UIFocusSystem.focusUpdateContextUserInfoKey] as? UIFocusUpdateContext
        let system = notification.object as? UIFocusSystem
            ?? context?.nextFocusedItem.flatMap { UIFocusSystem.focusSystem(for: $0) }
        focusDidChange(in: system)
    }

    @objc private func sceneDidActivate(_ notification: Notification) {
        guard let scene = notification.object as? UIScene else { return }
        refreshFocus(in: scene)
    }

    private func refreshFocus(in scene: UIScene) {
        guard let keyWindow = (scene as? UIWindowScene)?.keyWindow else { return }
        focusDidChange(in: UIFocusSystem.focusSystem(for: keyWindow))
    }

    private func focusDidChange(in system: UIFocusSystem?) {
        guard let system, system.focusedItem != nil else {
            if focusSystem?.focusedItem == nil {
                stopTracking()
            }
            return
        }

        isHiddenByTouch = false
        lastUnresolvedItemType = nil
        focusSystem = system
        updateRing()
        startTracking()
    }

    private func directTouchDidBegin() {
        isHiddenByTouch = true
        stopTracking()
    }

    private func keyDidPress() {
        guard isHiddenByTouch else { return }
        isHiddenByTouch = false
        updateRing()
        startTracking()
    }

    private func startTracking() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(displayLinkDidFire))
        link.preferredFrameRateRange = Self.trackingFrameRate
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopTracking() {
        displayLink?.invalidate()
        displayLink = nil
        ringView.isHidden = true
    }

    @objc private func displayLinkDidFire() {
        updateRing()
    }

    private func updateRing() {
        guard let item = focusSystem?.focusedItem else {
            stopTracking()
            return
        }
        guard
            let (frame, hostWindow) = Self.screenFrame(of: item),
            let overlay = overlayWindow(for: hostWindow)
        else {
            ringView.isHidden = true
            logUnresolved(item)
            return
        }
        guard
            Self.isInsideVisibleArea(item),
            let ringFrame = Self.keepingRingOnScreen(
                overlay.convert(frame, from: hostWindow.screen.coordinateSpace),
                in: overlay.bounds
            )
        else {
            ringView.isHidden = true
            return
        }

        observeInput(in: hostWindow)

        let style = hostWindow.traitCollection.userInterfaceStyle
        if overlay.overrideUserInterfaceStyle != style || ringView.frame != ringFrame {
            overlay.overrideUserInterfaceStyle = style
            ringView.frame = ringFrame
            ringView.setNeedsLayout()
        }
        ringView.isHidden = false
    }

    private func observeInput(in hostWindow: UIWindow) {
        guard hostWindow.windowLevel == .normal, !observedWindows.contains(hostWindow) else { return }
        observedWindows.add(hostWindow)
        hostWindow.addGestureRecognizer(
            InputObserver(
                onDirectTouch: { [weak self] in self?.directTouchDidBegin() },
                onKeyPress: { [weak self] in self?.keyDidPress() }
            )
        )
    }

    private func logUnresolved(_ item: UIFocusItem) {
        let itemType = String(describing: type(of: item))
        guard itemType != lastUnresolvedItemType else { return }
        lastUnresolvedItemType = itemType
        Self.logger().info("Keyboard focus ring: cannot place ring for focused \(itemType, privacy: .public)")
    }

    private func overlayWindow(for hostWindow: UIWindow) -> UIWindow? {
        let level = hostWindow.windowLevel + 1
        if let window, window.windowScene === hostWindow.windowScene {
            if window.windowLevel != level {
                window.windowLevel = level
            }
            return window
        }
        guard let windowScene = hostWindow.windowScene else { return nil }

        window?.isHidden = true
        let overlay = PassthroughWindow(windowScene: windowScene)
        overlay.windowLevel = level
        overlay.backgroundColor = .clear
        overlay.isUserInteractionEnabled = false
        overlay.accessibilityElementsHidden = true
        overlay.addSubview(ringView)
        window = overlay
        overlay.isHidden = false
        return overlay
    }

    private static func screenFrame(of item: UIFocusItem) -> (CGRect, UIWindow)? {
        if let view = item as? UIView {
            guard let hostWindow = view.window else { return nil }
            return (view.convert(view.bounds, to: hostWindow.screen.coordinateSpace), hostWindow)
        }
        guard
            let container = nearestContainer(of: item),
            let hostWindow = hostWindow(of: item)
        else {
            return nil
        }
        return (container.coordinateSpace.convert(item.frame, to: hostWindow.screen.coordinateSpace), hostWindow)
    }

    private static func keepingRingOnScreen(_ frame: CGRect, in bounds: CGRect) -> CGRect? {
        let allowed = bounds.insetBy(dx: FocusRingView.outerExtent, dy: FocusRingView.outerExtent)
        let clamped = frame.intersection(allowed)
        return clamped.isNull || clamped.isEmpty ? nil : clamped
    }

    private static func isInsideVisibleArea(_ item: UIFocusItem) -> Bool {
        if let view = item as? UIView {
            return isInsideScrollAncestors(view)
        }
        guard
            let container = nearestContainer(of: item) as? UIFocusItemScrollableContainer,
            let scrollView = container.coordinateSpace as? UIView
        else {
            return true
        }
        return scrollView.bounds.intersects(item.frame)
    }

    private static func isInsideScrollAncestors(_ view: UIView) -> Bool {
        var ancestor = view.superview
        while let current = ancestor {
            if let scrollView = current as? UIScrollView,
               !scrollView.bounds.intersects(view.convert(view.bounds, to: scrollView)) {
                return false
            }
            ancestor = current.superview
        }
        return true
    }

    private static func nearestContainer(of item: UIFocusItem) -> UIFocusItemContainer? {
        var environment = item.parentFocusEnvironment
        while let current = environment {
            if let container = current.focusItemContainer {
                return container
            }
            environment = current.parentFocusEnvironment
        }
        return nil
    }

    private static func hostWindow(of item: UIFocusItem) -> UIWindow? {
        var environment = item.parentFocusEnvironment
        while let current = environment {
            if let window = (current as? UIView)?.window ?? (current as? UIViewController)?.viewIfLoaded?.window {
                return window
            }
            environment = current.parentFocusEnvironment
        }
        return nil
    }
}

private final class PassthroughWindow: UIWindow {
    override var canBecomeKey: Bool { false }

    override func hitTest(_: CGPoint, with _: UIEvent?) -> UIView? { nil }
}

private final class InputObserver: UIGestureRecognizer, UIGestureRecognizerDelegate {
    private let onDirectTouch: () -> Void
    private let onKeyPress: () -> Void

    init(onDirectTouch: @escaping () -> Void, onKeyPress: @escaping () -> Void) {
        self.onDirectTouch = onDirectTouch
        self.onKeyPress = onKeyPress
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with _: UIEvent) {
        if touches.contains(where: { $0.type == .direct || $0.type == .pencil }) {
            onDirectTouch()
        }
        state = .failed
    }

    override func pressesBegan(_ presses: Set<UIPress>, with _: UIPressesEvent) {
        if presses.contains(where: { $0.key != nil }) {
            onKeyPress()
        }
        state = .failed
    }

    func gestureRecognizer(
        _: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer
    ) -> Bool {
        true
    }
}

private final class FocusRingView: UIView {
    private static let lineWidth = Dimensions.Height.SBorder
    private static let clearance = Dimensions.Padding.XXSPadding
    private static let maxCornerRadius = Dimensions.Corner.MSCornerRadius

    static let outerExtent = clearance + lineWidth * 2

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
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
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
    func expandFocusArea(_ edges: Edge.Set = .all) -> some View {
        padding(edges, Dimensions.Padding.XSPadding)
    }

    func keepLayoutAfterFocusAreaExpansion(_ edges: Edge.Set = .all) -> some View {
        padding(edges, -Dimensions.Padding.XSPadding)
    }

    func keyboardFocusRing() -> some View {
        onAppear { KeyboardFocusRing.shared.start() }
    }
}

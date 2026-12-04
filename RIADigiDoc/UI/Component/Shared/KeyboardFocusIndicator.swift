// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import SwiftUI
import UIKit

/// Draws an outline around a view while Full Keyboard Access has it focused.
///
/// Full Keyboard Access drives the UIKit focus system, not SwiftUI `@FocusState`. Reading focus via
/// `.focusable()` breaks Space activation on buttons, so this modifier leaves the view untouched and
/// matches the UIKit focused item's frame against the view's own frame instead.
private struct KeyboardFocusIndicator<IndicatorShape: InsettableShape>: ViewModifier {
    @AppTheme private var theme

    let shape: IndicatorShape

    @State private var viewFrame: CGRect = .zero
    @State private var isKeyboardFocused = false

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .global)
            } action: { frame in
                viewFrame = frame
            }
            .onReceive(NotificationCenter.default.publisher(for: UIFocusSystem.didUpdateNotification)) { notification in
                isKeyboardFocused = KeyboardFocusMatcher.isFocused(frame: viewFrame, notification: notification)
            }
            .overlay {
                // Drawn outside the view: a surface-coloured gap, then an onSurface ring, so the
                // outline contrasts with the screen background whatever the view's own fill is.
                ZStack {
                    shape
                        .inset(by: -Dimensions.Height.SBorder)
                        .strokeBorder(theme.surface, lineWidth: Dimensions.Height.SBorder)
                    shape
                        .inset(by: -2 * Dimensions.Height.SBorder)
                        .strokeBorder(theme.onSurface, lineWidth: Dimensions.Height.SBorder)
                }
                .opacity(isKeyboardFocused ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }
}

/// Matches the UIKit focus system's focused item to a SwiftUI view by frame.
private enum KeyboardFocusMatcher {
    private static let frameTolerance: CGFloat = 4

    static func isFocused(frame: CGRect, notification: Notification) -> Bool {
        guard
            let context = notification.userInfo?[UIFocusSystem.focusUpdateContextUserInfoKey] as? UIFocusUpdateContext,
            let item = context.nextFocusedItem,
            let focusedFrame = windowFrame(of: item)
        else {
            print("[FKA-SPIKE] focus update, no usable frame") // TEMP: remove after device test
            return false
        }
        // TEMP: remove after device test
        print("[FKA-SPIKE] focused \(type(of: item)) \(focusedFrame) vs view \(frame)")

        return abs(focusedFrame.minX - frame.minX) <= frameTolerance
            && abs(focusedFrame.minY - frame.minY) <= frameTolerance
            && abs(focusedFrame.width - frame.width) <= frameTolerance
            && abs(focusedFrame.height - frame.height) <= frameTolerance
    }

    private static func windowFrame(of item: UIFocusItem) -> CGRect? {
        if let view = item as? UIView {
            return view.superview?.convert(view.frame, to: nil)
        }

        var environment = item.parentFocusEnvironment
        while let current = environment {
            if let container = current.focusItemContainer,
               let window = (current as? UIView)?.window ?? container.coordinateSpace as? UIWindow {
                return container.coordinateSpace.convert(item.frame, to: window)
            }
            environment = current.parentFocusEnvironment
        }
        return nil
    }
}

extension View {
    func keyboardFocusIndicator(in shape: some InsettableShape) -> some View {
        modifier(KeyboardFocusIndicator(shape: shape))
    }
}

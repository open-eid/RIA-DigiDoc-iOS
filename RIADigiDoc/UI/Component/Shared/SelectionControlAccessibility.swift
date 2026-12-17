// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import SwiftUI

enum SelectionControlRole {
    case radioButton
    case checkbox

    var roleKey: String {
        switch self {
        case .radioButton: "Radio button"
        case .checkbox: "Checkbox"
        }
    }

    func stateKey(isSelected: Bool) -> String {
        switch self {
        case .radioButton: isSelected ? "Radiobutton selected" : "Radiobutton unselected"
        case .checkbox: isSelected ? "Checkbox checked" : "Checkbox unchecked"
        }
    }

    func accessibilityValue(isSelected: Bool, localized: (String) -> String) -> String {
        "\(localized(stateKey(isSelected: isSelected))), \(localized(roleKey))"
    }
}

private struct SelectionControlAccessibility: ViewModifier {
    @Environment(LanguageSettings.self) private var languageSettings

    let label: String
    let isSelected: Bool
    let role: SelectionControlRole

    func body(content: Content) -> some View {
        content
            .accessibilityLabel(label)
            .accessibilityValue(role.accessibilityValue(isSelected: isSelected) { languageSettings.localized($0) })
    }
}

extension View {
    func selectionControlAccessibility(
        label: String,
        isSelected: Bool,
        role: SelectionControlRole
    ) -> some View {
        modifier(SelectionControlAccessibility(label: label, isSelected: isSelected, role: role))
    }
}

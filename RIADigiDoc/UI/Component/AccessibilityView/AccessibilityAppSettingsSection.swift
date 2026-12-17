// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import SwiftUI
import FactoryKit

struct AccessibilityAppSettingsSection: View {
    @Environment(LanguageSettings.self) private var languageSettings

    var body: some View {
        VStack(
            alignment: .leading,
            content: {
                AccessibilityText(
                    text: languageSettings.localized("Main accessibility app settings title"),
                    isTitle: true
                )

                AccessibilityText(
                    text: languageSettings.localized(
                        "Main accessibility app settings theme",
                        [
                            languageSettings.localized("Settings"),
                            languageSettings.localized("Main settings menu appearance"),
                            languageSettings.localized("Main settings theme system"),
                            languageSettings.localized("Main settings theme light"),
                            languageSettings.localized("Main settings theme dark")
                        ]
                    )
                )
            }
        )
    }
}

// MARK: - Preview
#Preview {
    AccessibilityAppSettingsSection()
        .environment(Container.shared.languageSettings())
        .environment(Container.shared.themeSettings())
}

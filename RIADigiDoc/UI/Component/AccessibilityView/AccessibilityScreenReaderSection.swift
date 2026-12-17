// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import SwiftUI
import FactoryKit

struct AccessibilityScreenReaderSection: View {
    @Environment(LanguageSettings.self) private var languageSettings

    var body: some View {
        VStack(
            alignment: .leading,
            content: {
                AccessibilityText(
                    text: languageSettings.localized("Main accessibility introduction screen reader title"),
                    isTitle: true
                )

                AccessibilityText(
                    text: languageSettings.localized(
                        "Main accessibility introduction screen reader introduction"
                    )
                )

                AccessibilityText(
                    text: languageSettings.localized(
                        "Main accessibility introduction screen reader introduction 2"
                    )
                )

                AccessibilityText(
                    text: languageSettings.localized(
                        "Main accessibility introduction screen reader introduction apps"
                    )
                )

                AccessibilityText(
                    text: languageSettings.localized(
                        "Main accessibility introduction screen reader introduction ios url"
                    ),
                    isUrl: true,
                    linkPurpose: languageSettings.localized(
                        "Main accessibility introduction screen reader introduction ios"
                    )
                )

                AccessibilityText(
                    text: languageSettings.localized(
                        "Main accessibility introduction screen reader introduction android url"
                    ),
                    isUrl: true,
                    linkPurpose: languageSettings.localized(
                        "Main accessibility introduction screen reader introduction android"
                    )
                )
            }
        )
    }
}

// MARK: - Preview
#Preview {
    AccessibilityScreenReaderSection()
        .environment(Container.shared.languageSettings())
        .environment(Container.shared.themeSettings())
}

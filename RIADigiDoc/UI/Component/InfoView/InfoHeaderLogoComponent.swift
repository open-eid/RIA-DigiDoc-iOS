// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import SwiftUI
import FactoryKit

struct InfoHeaderLogoComponent: View {
    @AppTypography private var typography

    @Environment(LanguageSettings.self) private var languageSettings

    var body: some View {
        VStack {
            logo(image: "eesti_flag", text: languageSettings.localized("Main about 1 logo text"))
            logo(image: "eu_flag", text: languageSettings.localized("Main about 2 logo text"))
        }
    }

    private func logo(image: String, text: String) -> some View {
        VStack {
            Image(image)
                .resizable()
                .scaledToFit()
                .frame(height: Dimensions.Icon.IconSizeM)

            Text(text)
                .font(typography.labelSmall)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isImage)
    }
}

// MARK: - Preview
#Preview {
    InfoHeaderLogoComponent()
        .environment(Container.shared.languageSettings())
        .environment(Container.shared.themeSettings())
}

// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import SwiftUI
import FactoryKit

struct AccessibilityText: View {
    @AppTheme private var theme
    @AppTypography private var typography

    let text: String
    var isUrl: Bool = false
    var isTitle: Bool = false
    var linkPurpose: String?
    var linkContext: String?

    var body: some View {
        if isUrl {
            if let url = URL(string: text) {
                VStack(alignment: .leading) {
                    if let linkPurpose {
                        Text(linkPurpose)
                            .font(typography.bodyLarge)
                            .foregroundStyle(theme.onSurface)
                            .multilineTextAlignment(.leading)
                            .accessibilityHidden(true)
                    }
                    Link(destination: url) {
                        Text(text)
                            .underline(true, color: theme.primary)
                            .foregroundStyle(theme.primary)
                            .multilineTextAlignment(.leading)
                            .padding(.bottom, Dimensions.Padding.SPadding)
                    }
                    .accessibilityLabel(Text(verbatim:
                        AccessibilityLinkLabel.label(context: linkContext, purpose: linkPurpose, url: text)
                    ))
                    .accessibilityInputLabels(
                        [linkPurpose.map(AccessibilityLinkLabel.purpose), text].compactMap { $0 }.filter { !$0.isEmpty }
                    )
                }
            }
        } else {
            if isTitle {
                Text(text)
                    .font(typography.titleLarge)
                    .foregroundStyle(theme.onSurface)
                    .multilineTextAlignment(.leading)
                    .padding(.bottom, Dimensions.Padding.SPadding)
                    .accessibilityHeading(.h2)
                    .accessibilityAddTraits([.isHeader])
            } else {
                Text(text)
                    .font(typography.bodyLarge)
                    .foregroundStyle(theme.onSurface)
                    .multilineTextAlignment(.leading)
                    .padding(.bottom, Dimensions.Padding.SPadding)
            }
        }
    }
}

// MARK: - Preview
#Preview {
    VStack(
        content: {
            AccessibilityText(
                text: "I am a title",
                isTitle: true
            )
            AccessibilityText(text: "I am text")
            AccessibilityText(
                text: "I am a link",
                isUrl: true
            )
        }
    )
    .environment(Container.shared.languageSettings())
    .environment(Container.shared.themeSettings())
}

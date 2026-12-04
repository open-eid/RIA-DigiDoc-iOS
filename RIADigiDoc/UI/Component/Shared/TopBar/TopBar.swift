// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import SwiftUI
import FactoryKit

struct TopBarContainer<Content: View>: View {
    @Environment(NavigationPathManager.self) private var pathManager

    @AppTheme private var theme

    @Environment(\.openURL) var openURL
    @Environment(LanguageSettings.self) private var languageSettings

    var title: String?
    var titleAccessibility: String?

    var focusesTitleOnAppear: Bool = true
    var showNavigationIcon = true

    var leftIcon: String = "ic_m3_arrow_back_ios_48pt_wght400"
    var leftIconAccessibility: String = "Back"
    var leftIconAccessibilityInput: String?
    var onLeftClick: () -> Void = {}

    var rightPrimaryIcon: String = "ic_m3_help_48pt_wght400"
    var rightPrimaryIconAccessibility: String = ""
    var rightPrimaryIconAccessibilityInput: String = "Helpdesk"
    var isRightPrimaryLink: Bool = true
    var onRightPrimaryClick: (() -> Void)?

    var rightSecondaryIcon: String = "ic_m3_settings_48pt_wght400"
    var rightSecondaryIconAccessibility: String = "Settings"
    var rightSecondaryIconAccessibilityInput: String?
    var onRightSecondaryClick: (() -> Void)?
    var onSettingsSheetDismiss: (() -> Void)?

    var extraButtonIcon: String = "ic_m3_notifications_48pt_wght400"
    var extraButtonIconAccessibility: String = "Container notifications"
    var extraButtonIconAccessibilityInput: String?
    var showExtraButton: Bool = false
    var extraBadgeCount: Int = 0
    var onExtraButtonClick: () -> Void = {}

    var showRightIcons: Bool = true

    var bottomSheetActions: [BottomSheetButton]?

    var excludeDestinations: [SettingsMenuBottomSheetPages] = []

    var navigationWrapper: ((NavigationDestination, @escaping () -> Void) -> Void)?

    let content: () -> Content

    @State private var navigateToLanguageChooser = false
    @State private var navigateToThemeChooser = false
    @State private var navigateToAdvancedSettings = false

    @State private var showSettingsSheet = false

    private var helpUrlString: String {
        languageSettings.localized("Main home menu help url")
    }

    private var rightPrimaryIconAccessibilityLabel: String {
        if !rightPrimaryIconAccessibility.isEmpty {
            return rightPrimaryIconAccessibility
        }
        return "\(languageSettings.localized("Open Button")) \(helpUrlString)"
    }

    var body: some View {
        VStack(spacing: Dimensions.Padding.ZeroPadding) {
            TopBar(
                title: title,
                titleAccessibility: titleAccessibility,
                focusesTitleOnAppear: focusesTitleOnAppear,
                showNavigationIcon: showNavigationIcon,
                leftIcon: leftIcon,
                leftIconAccessibility: leftIconAccessibility,
                leftIconAccessibilityInput: leftIconAccessibilityInput,
                onLeftClick: onLeftClick,

                rightPrimaryIcon: rightPrimaryIcon,
                rightPrimaryIconAccessibility: rightPrimaryIconAccessibilityLabel,
                rightPrimaryIconAccessibilityInput: rightPrimaryIconAccessibilityInput,
                isRightPrimaryLink: isRightPrimaryLink,
                onRightPrimaryClick: onRightPrimaryClick ?? {
                    if let url = URL(string: helpUrlString) {
                        openURL(url)
                    }
                },

                rightSecondaryIcon: rightSecondaryIcon,
                rightSecondaryIconAccessibility: rightSecondaryIconAccessibility,
                rightSecondaryIconAccessibilityInput: rightSecondaryIconAccessibilityInput,
                onRightSecondaryClick: onRightSecondaryClick ?? {
                    showSettingsSheet = true
                },

                extraButtonIcon: extraButtonIcon,
                extraButtonIconAccessibility: extraButtonIconAccessibility,
                extraButtonIconAccessibilityInput: extraButtonIconAccessibilityInput,
                showExtraButton: showExtraButton,
                extraBadgeCount: extraBadgeCount,
                onExtraButtonClick: onExtraButtonClick,
                showRightIcons: showRightIcons
            )

            content()
        }
        .bottomSheet(isPresented: $showSettingsSheet, actions: buildBottomSheetActions())
        .onChange(of: showSettingsSheet) { oldValue, newValue in
            if oldValue && !newValue {
                onSettingsSheetDismiss?()
            }
        }
        .navigationBarHidden(true)
        .navigationBarBackButtonHidden(true)
        .background(theme.surface)
    }

    private func navigate(_ destination: NavigationDestination) {
        let defaultNavigate = { pathManager.navigate(to: destination) }
        if let navigationWrapper {
            navigationWrapper(destination, defaultNavigate)
        } else {
            defaultNavigate()
        }
    }

    private func buildBottomSheetActions() -> [BottomSheetButton] {
        if let customActions = bottomSheetActions {
            return customActions
        } else {
            return SettingsMenuBottomSheetActions.actions(
                showLanguageChooserButton: !excludeDestinations.contains(.language),
                showThemeChooserButton: !excludeDestinations.contains(.theme),
                showAdvancedSettingsButton: !excludeDestinations.contains(.advanced),
                onLanguageChooserClick: {
                    navigate(.languageChooserView)
                },
                onThemeChooserClick: {
                    navigate(.themeChooserView)
                },
                onAdvancedSettingsClick: {
                    navigate(.advancedSettingsView)
                }
            )
        }
    }
}

struct TopBar: View {
    @AppTheme private var theme
    @AppTypography private var typography
    @Environment(LanguageSettings.self) private var languageSettings

    var title: String?
    var titleAccessibility: String?

    var focusesTitleOnAppear: Bool = true
    var showNavigationIcon = true
    var leftIcon: String
    var leftIconAccessibility: String
    var leftIconAccessibilityInput: String?
    var onLeftClick: () -> Void = {}

    var rightPrimaryIcon: String
    var rightPrimaryIconAccessibility: String
    var rightPrimaryIconAccessibilityInput: String?
    var isRightPrimaryLink: Bool
    var onRightPrimaryClick: (() -> Void)?

    var rightSecondaryIcon: String
    var rightSecondaryIconAccessibility: String
    var rightSecondaryIconAccessibilityInput: String?
    var onRightSecondaryClick: () -> Void = {}

    var extraButtonIcon: String
    var extraButtonIconAccessibility: String
    var extraButtonIconAccessibilityInput: String?
    var showExtraButton: Bool = false
    var extraBadgeCount: Int = 0
    var onExtraButtonClick: () -> Void = {}

    var showRightIcons: Bool = true

    @AccessibilityFocusState private var isTitleFocused: Bool

    var body: some View {
        HStack {
            if showNavigationIcon {
                Button(action: onLeftClick) {
                    Image(leftIcon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: Dimensions.Icon.IconSizeXXS, height: Dimensions.Icon.IconSizeXXS)
                        .foregroundStyle(theme.onSurfaceVariant)
                        .focusCursorPadding()
                }
                .focusCursorPaddingCompensation()
                .accessibilityLabel(languageSettings.localized(leftIconAccessibility))
                .accessibilityInputLabels(
                    voiceControlInputLabels(leftIconAccessibilityInput, leftIconAccessibility)
                )
            }
            if let title = title {
                Text(title)
                    .foregroundStyle(theme.onSurface)
                    .font(typography.titleLarge)
                    .padding(.leading, Dimensions.Padding.XSPadding)
                    .minimumScaleFactor(0.5)
                    .accessibilityLabel(titleAccessibility ?? title)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocusOnAppear($isTitleFocused, trigger: title, enabled: focusesTitleOnAppear)
            }

            Spacer()

            if showRightIcons {
                HStack(spacing: Dimensions.Padding.SPadding) {
                    if showExtraButton {
                        Button(action: onExtraButtonClick) {
                            ZStack(alignment: .topTrailing) {
                                Image(extraButtonIcon)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: Dimensions.Icon.IconSizeXXS, height: Dimensions.Icon.IconSizeXXS)
                                    .foregroundStyle(theme.onSurfaceVariant)
                                if extraBadgeCount > 0 {
                                    Text(verbatim: "\(extraBadgeCount)")
                                        .frame(
                                            width: Dimensions.Icon.IconSizeMicro,
                                            height: Dimensions.Icon.IconSizeMicro
                                        )
                                        .font(typography.bodySmall)
                                        .foregroundStyle(Color.white)
                                        .padding(Dimensions.Padding.XXSPadding)
                                        .minimumScaleFactor(0.5)
                                        .background(Circle().fill(theme.error))
                                        .offset(x: Dimensions.Padding.XSPadding, y: -Dimensions.Padding.XSPadding)
                                }
                            }
                            .focusCursorPadding()
                        }
                        .focusCursorPaddingCompensation()
                        .accessibilityLabel(languageSettings.localized(extraButtonIconAccessibility))
                        .accessibilityInputLabels(
                            voiceControlInputLabels(
                                extraButtonIconAccessibilityInput, extraButtonIconAccessibility
                            )
                        )
                    }

                    if let onRightPrimaryClick = onRightPrimaryClick {
                        Button(action: onRightPrimaryClick) {
                            Image(rightPrimaryIcon)
                                .resizable()
                                .scaledToFit()
                                .frame(width: Dimensions.Icon.IconSizeXXS, height: Dimensions.Icon.IconSizeXXS)
                                .foregroundStyle(theme.onSurfaceVariant)
                                .focusCursorPadding()
                        }
                        .focusCursorPaddingCompensation()
                        .accessibilityLabel(languageSettings.localized(rightPrimaryIconAccessibility))
                        .accessibilityInputLabels(
                            voiceControlInputLabels(
                                rightPrimaryIconAccessibilityInput, rightPrimaryIconAccessibility
                            )
                        )
                        .accessibilityAddTraits(isRightPrimaryLink ? .isLink : [])
                        .accessibilityRemoveTraits(isRightPrimaryLink ? .isButton : [])
                    }

                    Button(action: onRightSecondaryClick) {
                        Image(rightSecondaryIcon)
                            .resizable()
                            .scaledToFit()
                            .frame(width: Dimensions.Icon.IconSizeXXS, height: Dimensions.Icon.IconSizeXXS)
                            .foregroundStyle(theme.onSurfaceVariant)
                            .focusCursorPadding()
                    }
                    .focusCursorPaddingCompensation()
                    .accessibilityLabel(languageSettings.localized(rightSecondaryIconAccessibility))
                    .accessibilityInputLabels(
                        voiceControlInputLabels(
                            rightSecondaryIconAccessibilityInput, rightSecondaryIconAccessibility
                        )
                    )
                }
            }
        }
        .padding(Dimensions.Padding.SPadding)
        .background(theme.surface)
    }
}

#Preview {
    TopBarContainer(
        content: {
            EmptyView()
        }
    )
    .environment(Container.shared.languageSettings())
    .environment(Container.shared.themeSettings())
    .environment(NavigationPathManager())
}

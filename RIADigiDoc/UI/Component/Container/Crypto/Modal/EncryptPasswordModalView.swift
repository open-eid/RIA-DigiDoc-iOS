// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import SwiftUI
import FactoryKit

struct EncryptPasswordModalView: View {
    @Environment(LanguageSettings.self) private var languageSettings
    @AppTheme private var theme
    @AppTypography private var typography

    @State private var keyLabel: String = ""
    @State private var password: String = ""
    @State private var repeatPassword: String = ""
    @FocusState private var focusedField: String?

    private let keyLabelFieldId = "passwordKeyLabel"
    private let passwordFieldId = "passwordInput"
    private let repeatPasswordFieldId = "repeatPasswordInput"

    let onEncrypt: (String, String) -> Void
    let onCancel: () -> Void

    private var keyLabelTitle: String { languageSettings.localized("Crypto password key label") }
    private var passwordTitle: String { languageSettings.localized("Crypto password field label") }
    private var repeatTitle: String { languageSettings.localized("Crypto password repeat label") }

    private var unmetRequirements: [PasswordRequirement] {
        PasswordRequirement.allCases.filter { !$0.isMet(by: password) }
    }

    private var isPasswordValid: Bool { unmetRequirements.isEmpty }

    private var showPasswordError: Bool {
        !password.isEmpty && !isPasswordValid
            && (focusedField != passwordFieldId || password.count >= PasswordRequirement.minimumLength)
    }

    private var passwordErrorText: String {
        unmetRequirements.map { languageSettings.localized($0.errorKey) }.joined(separator: " ")
    }

    private var showRepeatError: Bool {
        !repeatPassword.isEmpty && repeatPassword != password
            && (focusedField != repeatPasswordFieldId || repeatPassword.count >= password.count
                || !password.hasPrefix(repeatPassword))
    }

    var body: some View {
        PasswordModalCard {
            VStack(alignment: .leading, spacing: Dimensions.Padding.ZeroPadding) {
                ScrollView {
                    VStack(alignment: .leading, spacing: Dimensions.Padding.MPadding) {
                        PasswordModalTitleView(text: languageSettings.localized("Encrypt with password"))
                        keyLabelSection
                        infoBox
                        passwordSection
                        repeatPasswordSection
                    }
                    .padding(.vertical, Dimensions.Padding.MSPadding)
                }
                PasswordModalButtonRow(
                    cancelLabel: languageSettings.localized("Cancel"),
                    confirmLabel: languageSettings.localized("Encrypt"),
                    isConfirmEnabled: isPasswordValid && !repeatPassword.isEmpty && password == repeatPassword,
                    onCancel: onCancel,
                    onConfirm: { onEncrypt(keyLabel, password) }
                )
            }
            .frame(maxHeight: .infinity)
        }
    }

    private var keyLabelSection: some View {
        VStack(alignment: .leading, spacing: Dimensions.Padding.XSPadding) {
            FloatingLabelTextField(
                title: keyLabelTitle,
                placeholder: keyLabelTitle,
                text: $keyLabel,
                submitLabel: .next,
                identifier: keyLabelFieldId,
                accessibilityHint: languageSettings.localized("Crypto password key label description"),
                textContentType: .oneTimeCode,
                sharedFocus: $focusedField,
                nextFocus: passwordFieldId
            )
            Text(verbatim: languageSettings.localized("Crypto password key label description"))
                .font(typography.labelMedium)
                .foregroundStyle(theme.onSecondaryContainer)
                .padding(.top, Dimensions.Padding.XXSPadding)
                .accessibilityHidden(true)
        }
    }

    private var infoBox: some View {
        HStack(alignment: .center, spacing: Dimensions.Padding.SPadding) {
            Image("ic_m3_info_48pt_wght400")
                .resizable()
                .scaledToFit()
                .frame(
                    width: Dimensions.Icon.IconSizeXXS,
                    height: Dimensions.Icon.IconSizeXXS
                )
                .foregroundStyle(theme.primary)
                .accessibilityHidden(true)

            Text(verbatim: languageSettings.localized("Crypto password save warning"))
                .font(typography.bodyLarge)
                .foregroundStyle(theme.onSurface)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Dimensions.Padding.SPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Dimensions.Corner.XSCornerRadius)
                .fill(theme.surfaceVariant)
        )
    }

    private var requirementsAccessibilityLabel: String {
        ([languageSettings.localized("Password requirements")]
         + PasswordRequirement.allCases.map { languageSettings.localized($0.descriptionKey) })
            .joined(separator: ". ")
            .replacing(
                "–",
                with: " \(languageSettings.localized("Password range to accessibility")) "
            )
    }

    private var passwordSection: some View {
        VStack(alignment: .leading, spacing: Dimensions.Padding.MSPadding) {
            FloatingLabelTextField(
                title: passwordTitle,
                placeholder: passwordTitle,
                text: $password,
                isSecure: true,
                isError: showPasswordError,
                errorText: showPasswordError ? passwordErrorText : "",
                submitLabel: .next,
                identifier: passwordFieldId,
                sortPriority: 0,
                sharedFocus: $focusedField,
                nextFocus: repeatPasswordFieldId
            )
            VStack(alignment: .leading, spacing: Dimensions.Padding.ZeroPadding) {
                ForEach(PasswordRequirement.allCases, id: \.self) { requirement in
                    requirementRow(requirement)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(verbatim: requirementsAccessibilityLabel))
            .accessibilitySortPriority(1)
        }
        .accessibilityElement(children: .contain)
    }

    private var repeatPasswordSection: some View {
        FloatingLabelTextField(
            title: repeatTitle,
            placeholder: repeatTitle,
            text: $repeatPassword,
            isSecure: true,
            isError: showRepeatError,
            errorText: showRepeatError
                ? languageSettings.localized("Crypto password repeat mismatch")
                : "",
            submitLabel: .done,
            identifier: repeatPasswordFieldId,
            sharedFocus: $focusedField
        )
    }

    private func requirementRow(_ requirement: PasswordRequirement) -> some View {
        let isUnmet = showPasswordError && unmetRequirements.contains(requirement)
        return Text(verbatim: "• \(languageSettings.localized(requirement.descriptionKey))")
            .font(typography.labelMedium)
            .foregroundStyle(isUnmet ? theme.error : theme.onSecondaryContainer)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    EncryptPasswordModalView(
        onEncrypt: { _, _ in },
        onCancel: {}
    )
    .environment(Container.shared.languageSettings())
    .environment(Container.shared.themeSettings())
}

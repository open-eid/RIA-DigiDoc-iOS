// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import SwiftUI
import FactoryKit
import CryptoSwift
import nfclib
import LibdigidocLibSwift
import CommonsLib

struct NFCView: View {
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(LanguageSettings.self) private var languageSettings
    @Environment(NavigationPathManager.self) private var pathManager

    @Binding private var isWebEidAuthenticating: Bool

    @State private var actionType: ActionType
    @State private var actionMethods: [ActionMethod]
    @State private var canNumber = ""
    @State private var isCanLocked = false
    @State private var pinNumber = ""
    @State private var pinType: CodeType?
    @State private var rememberMe: Bool = true
    @State private var isActionEnabled = false
    @State private var isInProgress: Bool = false
    @State private var showRoleView: Bool = false
    @State private var roleData: RoleData?

    @State private var nfcActionMessage: String = "NFC hold card"

    @State private var viewModel: NFCViewModel
    @State private var webEidViewModel: WebEidViewModel

    @State private var taskSign: Task<Void, Never>?
    @State private var taskDecrypt: Task<Void, Never>?
    @State private var taskMyEid: Task<Void, Never>?

    @State private var taskSignWebEid: Task<Void, Never>?
    @State private var taskAuth: Task<Void, Never>?
    @State private var taskCertificate: Task<Void, Never>?

    private var isNFCSupported: Bool {
        viewModel.isNFCSupported()
    }

    private var nfcErrorMessage: String {
        languageSettings.localized(
            viewModel.nfcErrorKey ?? "",
            viewModel.nfcErrorExtraArguments
        )
    }

    private var canNumberError: Binding<String?> {
        Binding(
            get: { languageSettings.localized(
                viewModel.canNumberErrorKey ?? "",
                viewModel.canNumberErrorExtraArguments
            ) },
            set: { _ in }
        )
    }

    private var pinNumberError: Binding<String?> {
        Binding(
            get: { languageSettings.localized(
                viewModel.pinNumberErrorKey ?? "",
                viewModel.pinNumberErrorExtraArguments
            ) },
            set: { _ in }
        )
    }

    private var displayedMessage: Binding<String> {
        Binding(
            get: {
                isNFCSupported ? nfcActionMessage : "NFC not supported"
            },
            set: { newValue in
                nfcActionMessage = newValue
            }
        )
    }

    private var nfcStringsUtil: NFCSessionStringsUtil {
        NFCSessionStringsUtil { key, args in
            languageSettings.localized(key, args)
        }
    }

    private var containerSignedMessage: String {
        languageSettings.localized("Container signed successfully")
    }

    private var extendingSignaturesFailedMessage: String {
        languageSettings.localized("Extending signatures failed")
    }

    let signedContainer: SignedContainerProtocol?
    let cryptoContainer: CryptoContainerProtocol?

    let onSuccess: (SignedContainerProtocol) -> Void
    let onSuccessDecrypt: (CryptoContainerProtocol) -> Void
    let onSuccessWebEid: () -> Void
    let onErrorWebEid: () -> Void

    init(
        actionType: ActionType,
        actionMethods: [ActionMethod],
        pinType: CodeType? = nil,
        isWebEidAuthenticating: Binding<Bool>,
        rememberMe: Bool = true,
        cryptoContainer: CryptoContainerProtocol? = nil,
        signedContainer: SignedContainerProtocol? = nil,
        onSuccess: @escaping (SignedContainerProtocol) -> Void = { _ in },
        onSuccessDecrypt: @escaping (CryptoContainerProtocol) -> Void = { _ in },
        onSuccessWebEid: @escaping () -> Void = {  },
        onErrorWebEid: @escaping () -> Void = {  },
        webEidViewModel: WebEidViewModel = Container.shared.webEidViewModel()
    ) {
        _viewModel = State(wrappedValue: Container.shared.nfcViewModel())
        _webEidViewModel = State(wrappedValue: webEidViewModel)
        _actionType = State(wrappedValue: actionType)
        _pinType = State(wrappedValue: pinType)
        self._isWebEidAuthenticating = isWebEidAuthenticating
        _rememberMe = State(wrappedValue: rememberMe)
        _actionMethods = State(wrappedValue: actionMethods)
        self.cryptoContainer = cryptoContainer
        self.signedContainer = signedContainer
        self.onSuccess = onSuccess
        self.onSuccessDecrypt = onSuccessDecrypt
        self.onSuccessWebEid = onSuccessWebEid
        self.onErrorWebEid = onErrorWebEid
    }

    var body: some View {
        ActionInputScreen(
            actionType: actionType,
            actionMethods: actionMethods,
            selectedActionMethod: .idCardViaNFC,
            isActionEnabled: $isActionEnabled,
            isInProgress: $isInProgress,
            showSubmitButton: isNFCSupported,
            onBackClick: {
                onErrorWebEid()
                cancelDecrypt()
                cancelSigning()
                cancelMyEid()
                cancelAuth()
                cancelCertificate()
                cancelSigningWebEid()

                let isWebEidFlow = actionType.isWebEidFlow
                let shouldDismiss = !isInProgress
                isInProgress = false

                Task {
                    guard shouldDismiss else { return }

                    if isWebEidFlow {
                        await webEidViewModel.handleUserCancelled()
                    }
                    await viewModel.clearTempCAN()
                    await viewModel.clearWebEidSigningCAN()
                    await webEidViewModel.setWebEidSessionActive(false)

                    dismiss()
                }
            },
            onSubmit: {
                switch actionType {
                case .auth:
                    isInProgress = true

                    if !isNFCSupported {
                        return
                    }

                    isWebEidAuthenticating = true
                    Task {
                        auth()
                    }
                case .certificate:
                    isInProgress = true

                    if !isNFCSupported {
                        return
                    }

                    isWebEidAuthenticating = true
                    Task {
                        certificate()
                    }
                case .signingWebEid:
                    isInProgress = true
                    if !isNFCSupported {
                        return
                    }
                    signWebEid()
                case .decrypt:
                    saveInputData()
                    isInProgress = true
                    if !isNFCSupported {
                        return
                    }
                    Task {
                        decrypt()
                    }
                case .signing:
                    saveInputData()
                    isInProgress = true
                    if !isNFCSupported {
                        return
                    }
                    Task {
                        let isRoleDataEnabled = await viewModel.isRoleDataEnabled()
                        if isRoleDataEnabled {
                            showRoleView = true
                        } else {
                            sign()
                        }
                    }
                case .myeid:
                    saveInputData()
                    isInProgress = true
                    if !isNFCSupported {
                        return
                    }
                    loadMyEid()
                }
            },
            content: {
                if webEidViewModel.authRequest != nil {
                    if !isWebEidAuthenticating {
                        let origin: String = {
                            if let authRequest = webEidViewModel.authRequest {
                                return authRequest.origin
                            } else {
                                return ""
                            }
                        }()
                        WebEidAuthInfo(origin: origin)
                    }
                }
                if webEidViewModel.certRequest != nil || webEidViewModel.signRequest != nil {
                    if !isWebEidAuthenticating {
                        let origin: String = {
                            if let certRequest = webEidViewModel.certRequest {
                                return certRequest.origin
                            } else if let signRequest = webEidViewModel.signRequest {
                                return signRequest.origin
                            } else {
                                return ""
                            }
                        }()

                        let signingPersonInfo: String? = webEidViewModel.signRequest?.personalData.map {
                            "\($0.givenNames) \($0.surname), \($0.personalCode)"
                        }

                        WebEidSignOrCertificateInfo(
                            origin: origin,
                            isCertificateFlow: webEidViewModel.certRequest != nil,
                            signingPersonInfo: signingPersonInfo,
                        )
                    }
                }
                if !isNFCSupported || isInProgress {
                    NFCActionView(
                        leftIcon: "ic_m3_phonelink_ring_48pt_wght400",
                        rightIcon: "ic_m3_id_card_48pt_wght400",
                        message: displayedMessage
                    )
                } else {
                    NFCInputView(
                        canNumber: $canNumber,
                        rememberMe: $rememberMe,
                        isActionEnabled: $isActionEnabled,
                        canNumberError: canNumberError,
                        pinNumber: $pinNumber,
                        pinError: pinNumberError,
                        pinType: pinType,
                        onInputChange: {
                            isActionEnabled = viewModel
                                .isActionEnabled(
                                    canNumber: canNumber,
                                    pinNumber: pinNumber,
                                    pinType: pinType,
                                    actionType: actionType
                                )
                        },
                        showPinField: actionType != .myeid && actionType != .certificate,
                        isWebEidAuthenticating: isWebEidAuthenticating,
                        isWebEid: actionType.isWebEidFlow,
                        isCanLocked: isCanLocked,
                    )
                }
            }
        )
        .alert(
            languageSettings.localized(
                viewModel.nfcAlertMessageKey ?? "",
                viewModel.nfcAlertMessageExtraArguments
            ),
            isPresented: $viewModel.showNfcAlertMessage
        ) {
            Button(languageSettings.localized("OK")) {
                viewModel.resetErrors()
            }

            if let messageUrl = viewModel.nfcAlertMessageUrl, !messageUrl.isEmpty {
                Button(languageSettings.localized("Additional information")) {
                    if let url = URL(string: languageSettings.localized(messageUrl)),
                       UIApplication.shared.canOpenURL(url) {
                        openURL(url)
                    }
                    viewModel.resetErrors()
                    isInProgress = false
                }
            }
        }
        .fullScreenCover(isPresented: $showRoleView) {
            RoleView(
                onComplete: { roles, city, state, country, zipCode in
                    showRoleView = false
                    sign(
                        roleData: RoleData(
                            roles: roles
                                .split(separator: ",")
                                .map { $0.trimmingCharacters(in: .whitespaces) },
                            city: city,
                            state: state,
                            country: country,
                            zipCode: zipCode
                        )
                    )
                }
            )
        }
        .onAppear {
            Task {
                let inputData = await viewModel.getInputData(actionType, isWebEidAuthenticating)
                canNumber = inputData.canNumber
                rememberMe = inputData.rememberMe

                if actionType == .signingWebEid, let signingCert = webEidViewModel.signRequest?.signingCertificate {
                    let signingCertBase64 = (SecCertificateCopyData(signingCert) as Data).base64EncodedString()
                    if let signingCan = await viewModel.retrieveWebEidSigningCAN(
                        signingCertBase64: signingCertBase64
                    ) {
                        canNumber = signingCan
                        isCanLocked = true
                    }
                }

            }
        }
        .onChange(of: viewModel.nfcErrorKey) { _, newKey in
            guard newKey != nil else { return }
            Toast.show(nfcErrorMessage)

            if voiceOverEnabled {
                AccessibilityUtil.announceMessage(nfcErrorMessage)
            }

            viewModel.resetErrors()
        }
        .onChange(of: viewModel.actionMessageKey) { _, newMessageKey in
            nfcActionMessage = newMessageKey
        }
        .onChange(of: viewModel.certMismatch) { _, mismatch in
            if mismatch {
                canNumber = ""
                isCanLocked = false
                Task { await viewModel.clearWebEidSigningCAN() }
            }
            viewModel.certMismatch = false
        }
        .onDisappear {
            Task {
                let webEidActive = await webEidViewModel.isWebEidSessionActive()
                if !rememberMe && !webEidActive {
                    await viewModel.clearTempCAN()
                }
            }
            cancelMyEid()
            cancelDecrypt()
            cancelSigning()
            cancelAuth()
            cancelCertificate()
            cancelSigningWebEid()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                cancelMyEid()
                cancelDecrypt()
                cancelSigning()
                cancelAuth()
                cancelCertificate()
                cancelSigningWebEid()
            }
        }
    }

    func saveInputData() {
        Task {
            let (inputCANNumber) = rememberMe ? (canNumber) : ("")
            await viewModel.saveInputData(
                canNumber: inputCANNumber,
                rememberMe: rememberMe,
                actionType: actionType,
                isWebEidAuthenticating: isWebEidAuthenticating
            )
        }
    }

    private func decrypt() {
        taskDecrypt = Task {
            guard let container = cryptoContainer else { return }

            let (inputCANNumber) = rememberMe ? (canNumber) : ("")

            await viewModel.saveInputData(
                canNumber: inputCANNumber,
                rememberMe: rememberMe,
                actionType: actionType,
                isWebEidAuthenticating: isWebEidAuthenticating
            )

            isInProgress = true
            nfcActionMessage = "NFC hold card"

            let strings = nfcStringsUtil.makeForDecrypt(pinName: CodeType.pin1.name)

            let decryptedContainer = await viewModel.decrypt(
                CAN: canNumber,
                pin1: pinNumber,
                cryptoContainer: container,
                strings: strings
            )

            guard let container = decryptedContainer else {
                cancelDecrypt()
                isInProgress = false
                return
            }

            cancelDecrypt()
            isInProgress = false

            onSuccessDecrypt(container)
            dismiss()
        }
    }

    private func sign(roleData: RoleData? = nil) {
        taskSign = Task {
            guard let container = signedContainer else { return }

            await viewModel.saveInputData(
                canNumber: rememberMe ? canNumber : "",
                rememberMe: rememberMe,
                actionType: actionType,
                isWebEidAuthenticating: isWebEidAuthenticating
            )

            isInProgress = true
            nfcActionMessage = "NFC hold card"

            let strings = nfcStringsUtil.makeForSigning(pinName: CodeType.pin2.name)

            let updatedContainer = await viewModel.sign(
                canNumber: canNumber,
                pin2: pinNumber,
                roleData: roleData ?? RoleData(
                    roles: [],
                    city: "",
                    state: "",
                    country: "",
                    zipCode: ""
                ),
                signedContainer: container,
                strings: strings
            )
            cancelSigning()
            isInProgress = false

            guard let container = updatedContainer else {
                return
            }

            if viewModel.signatureExtensionFailed {
                Toast.show(extendingSignaturesFailedMessage, type: .error)
                if voiceOverEnabled {
                    AccessibilityUtil.announceMessage(extendingSignaturesFailedMessage)
                }
            } else {
                Toast.show(containerSignedMessage, type: .success)
                if voiceOverEnabled {
                    AccessibilityUtil.announceMessage(containerSignedMessage)
                }
            }

            onSuccess(container)
            dismiss()
        }
    }

    private func loadMyEid() {
        taskMyEid = Task {
            await viewModel.saveInputData(
                canNumber: rememberMe ? canNumber : "",
                rememberMe: rememberMe,
                actionType: actionType,
                isWebEidAuthenticating: isWebEidAuthenticating
            )

            isInProgress = true
            nfcActionMessage = "NFC hold card"

            let strings = nfcStringsUtil.makeDefault(pinName: CodeType.pin2.name)
            let cardData = await viewModel.readCardData(
                CAN: canNumber,
                strings: strings
            )

            isInProgress = false
            guard let cardData else {
                cancelMyEid()
                return
            }

            viewModel.saveMyEidCAN(canNumber)
            await MainActor.run {
                pathManager.replaceLast(
                    to: .myEidView(
                        idCardData: cardData,
                        actionMethod: .idCardViaNFC
                    )
                )
            }
        }
    }

    private func auth() {
        taskAuth = Task {
            defer {
                isInProgress = false
                taskAuth = nil
            }

            await viewModel.saveInputData(
                canNumber: canNumber,
                rememberMe: rememberMe,
                actionType: actionType,
                isWebEidAuthenticating: isWebEidAuthenticating
            )

            isInProgress = true
            nfcActionMessage = "NFC hold card"

            let strings = nfcStringsUtil.makeDefault(pinName: CodeType.pin1.name)

            let webEidAuthResult = await viewModel.auth(
                canNumber: canNumber,
                pin1: pinNumber,
                origin: webEidViewModel.authRequest?.origin ?? "",
                challenge: webEidViewModel.authRequest?.challenge ?? "",
                strings: strings
            )

            guard let result = webEidAuthResult else {
                onErrorWebEid()
                return
            }

            let encodedCert = result.signingCert.base64EncodedString()
            await viewModel.setSigningCertificate(encodedCert)
            await viewModel.saveWebEidSigningCAN(
                canNumber,
                signingCertBase64: encodedCert,
                requiresPasscode: rememberMe
            )

            await webEidViewModel.handleWebEidAuthResult(
                authCert: result.authCert,
                signingCert: result.signingCert,
                signature: result.signatureArray
            )

            onSuccessWebEid()
            dismiss()
        }
    }

    private func certificate() {
        taskCertificate = Task {
            defer {
                isInProgress = false
                taskCertificate = nil
            }

            await viewModel.saveInputData(
                canNumber: canNumber,
                rememberMe: rememberMe,
                actionType: actionType,
                isWebEidAuthenticating: isWebEidAuthenticating
            )

            isInProgress = true
            nfcActionMessage = "NFC hold card"

            let strings = nfcStringsUtil.makeDefault(pinName: CodeType.pin2.name)

            let cachedCert = await viewModel.getSigningCertificate()

            let rememberedCan = await viewModel.retrieveCAN() ?? ""

            let canSkipCertificateRead = rememberMe && !cachedCert.isEmpty &&
                    !rememberedCan.isEmpty && canNumber == rememberedCan

            if canSkipCertificateRead {
                guard let certBytes = Data(base64Encoded: cachedCert) else {
                    onErrorWebEid()
                    return
                }
                await viewModel.saveWebEidSigningCAN(
                    canNumber,
                    signingCertBase64: cachedCert,
                    requiresPasscode: rememberMe
                )

                await webEidViewModel.handleWebEidCertificateResult(signingCert: certBytes)
                onSuccessWebEid()
            } else {
                let webEidCertResult = await viewModel.certificate(
                    canNumber: canNumber,
                    strings: strings
                )

                guard let signCert = webEidCertResult else {
                    onErrorWebEid()
                    return
                }

                await viewModel.setSigningCertificate(signCert)
                guard let certBytes = Data(base64Encoded: signCert) else {
                    onErrorWebEid()
                    return
                }
                await viewModel.saveWebEidSigningCAN(
                    canNumber,
                    signingCertBase64: signCert,
                    requiresPasscode: rememberMe
                )
                await webEidViewModel.handleWebEidCertificateResult(signingCert: certBytes)
                onSuccessWebEid()
            }

            dismiss()
        }
    }

    private func signWebEid() {
        taskSignWebEid = Task {
            defer {
                isInProgress = false
                taskSignWebEid = nil
            }

            await viewModel.saveInputData(
                canNumber: canNumber,
                rememberMe: rememberMe,
                actionType: actionType,
                isWebEidAuthenticating: isWebEidAuthenticating
            )

            isInProgress = true
            nfcActionMessage = "NFC hold card"

            let strings = nfcStringsUtil.makeForSigning(pinName: CodeType.pin2.name)

            let expectedSigningCertBase64 = webEidViewModel.signRequest.map {
                (SecCertificateCopyData($0.signingCertificate) as Data).base64EncodedString()
            }
            let webEidSignResult = await viewModel.signWebEid(
                canNumber: canNumber,
                pin2: pinNumber,
                responseUri: webEidViewModel.signRequest?.responseUri ?? "",
                hash: webEidViewModel.signRequest?.hash ?? "",
                expectedSigningCertBase64: expectedSigningCertBase64,
                strings: strings
            )

            guard let result = webEidSignResult else {
                onErrorWebEid()
                return
            }

            await webEidViewModel.handleWebEidSignResult(
                signingCert: result.signerCertB64,
                signature: result.signatureArray,
                responseUri: result.responseUri
            )

            onSuccessWebEid()
            dismiss()
        }
    }

    private func cancelDecrypt() {
        pinNumber.isEmpty ? () : (pinNumber.removeAll())
        isActionEnabled = viewModel
            .isActionEnabled(canNumber: canNumber, pinNumber: pinNumber, pinType: pinType)
        taskDecrypt?.cancel()
        taskDecrypt = nil
    }

    private func cancelSigning() {
        pinNumber.isEmpty ? () : (pinNumber.removeAll())
        isActionEnabled = viewModel
            .isActionEnabled(canNumber: canNumber, pinNumber: pinNumber, pinType: pinType)
        taskSign?.cancel()
        taskSign = nil
    }

    private func cancelMyEid() {
        taskMyEid?.cancel()
        taskMyEid = nil
    }

    private func cancelAuth() {
        pinNumber.isEmpty ? () : (pinNumber.removeAll())
        isActionEnabled = viewModel
            .isActionEnabled(canNumber: canNumber, pinNumber: pinNumber, pinType: pinType)
        taskAuth?.cancel()
        taskAuth = nil
    }

    private func cancelSigningWebEid() {
        pinNumber.isEmpty ? () : (pinNumber.removeAll())
        isActionEnabled = viewModel
            .isActionEnabled(canNumber: canNumber, pinNumber: pinNumber, pinType: pinType)
        taskSignWebEid?.cancel()
        taskSignWebEid = nil
    }

    private func cancelCertificate() {
        taskCertificate?.cancel()
        taskCertificate = nil
    }
}

#Preview {
    NFCView(
        actionType: .signing,
        actionMethods: [
            .idCardViaNFC,
            .mobileId,
            .smartId
        ],
        pinType: CodeType.pin2,
        isWebEidAuthenticating: .constant(false),
        signedContainer: SignedContainer(
            fileManager: Container.shared.fileManager(),
            containerUtil: Container.shared.containerUtil()
        ),
        onSuccess: { _ in }
    )
    .environment(Container.shared.languageSettings())
    .environment(Container.shared.themeSettings())
    .environment(NavigationPathManager())
}

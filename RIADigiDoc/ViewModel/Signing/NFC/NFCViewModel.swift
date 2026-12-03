// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Foundation
import CryptoKit
import CryptoObjCWrapper
import CryptoSwift
import nfclib
import LibdigidocLibSwift
import CommonsLib
import UtilsLib
import CoreNFC
import X509

@Observable
@MainActor
class NFCViewModel: NFCViewModelProtocol, Loggable {
    var canNumberErrorKey: String?
    var canNumberErrorExtraArguments: [String] = []

    var pinNumberErrorKey: String?
    var pinNumberErrorExtraArguments: [String] = []

    var nfcErrorKey: String?
    var nfcErrorExtraArguments: [String] = []

    var showNfcAlertMessage: Bool = false
    var nfcAlertMessageKey: String?
    var nfcAlertMessageExtraArguments: [String] = []
    var nfcAlertMessageUrl: String?

    var signatureExtensionFailed = false

    private(set) var actionMessageKey: String = "NFC hold card"
    var certMismatch: Bool = false

    private let nfcCANKeyFilename = Constants.File.nfcCANKey

    private let dataStore: DataStoreProtocol
    private let userAgentUtil: UserAgentUtilProtocol
    private let certificateUtil: CertificateUtilProtocol
    private let sharedMyEidSession: SharedMyEidSessionProtocol
    private let keychainStore: KeychainStoreProtocol
    private let encryptedDataUtil: EncryptedDataUtilProtocol
    private let operationReadCertAndSign: OperationReadCertAndSignProtocol
    private let operationWebEidAuth: OperationWebEidAuthProtocol
    private let operationWebEidSign: OperationWebEidSignProtocol
    private let operationReadCardData: OperationReadCardDataProtocol
    private let operationReadCert: OperationReadCertProtocol
    private let operationDecrypt: OperationDecryptProtocol

    init(
        dataStore: DataStoreProtocol,
        userAgentUtil: UserAgentUtilProtocol,
        certificateUtil: CertificateUtilProtocol,
        sharedMyEidSession: SharedMyEidSessionProtocol,
        keychainStore: KeychainStoreProtocol,
        encryptedDataUtil: EncryptedDataUtilProtocol,
        operationReadCertAndSign: OperationReadCertAndSignProtocol,
        operationWebEidAuth: OperationWebEidAuthProtocol,
        operationWebEidSign: OperationWebEidSignProtocol,
        operationReadCardData: OperationReadCardDataProtocol,
        operationReadCert: OperationReadCertProtocol,
        operationDecrypt: OperationDecryptProtocol
    ) {
        self.dataStore = dataStore
        self.userAgentUtil = userAgentUtil
        self.certificateUtil = certificateUtil
        self.sharedMyEidSession = sharedMyEidSession
        self.keychainStore = keychainStore
        self.encryptedDataUtil = encryptedDataUtil
        self.operationReadCertAndSign = operationReadCertAndSign
        self.operationWebEidAuth = operationWebEidAuth
        self.operationWebEidSign = operationWebEidSign
        self.operationReadCardData = operationReadCardData
        self.operationReadCert = operationReadCert
        self.operationDecrypt = operationDecrypt
    }

    func isNFCSupported() -> Bool {
        if NFCTagReaderSession.readingAvailable { return true }
        NFCViewModel.logger().error("NFC: NFC not available on this device")
        return false
    }

    func isActionEnabled(
        canNumber: String,
        pinNumber: String,
        pinType: CodeType?,
        actionType: ActionType? = nil
    ) -> Bool {
        checkCANNumberValidity(canNumber: canNumber)
        let canNumberValid = (!canNumber.isEmpty && canNumberErrorKey?.isEmpty == true)
        if actionType == .myeid || actionType == .certificate {
            return canNumberValid
        }

        checkPINNumberValidity(pinNumber: pinNumber, pinType: pinType)
        let result = canNumberValid
            && (!pinNumber.isEmpty && pinNumberErrorKey?.isEmpty == true)
        return result
    }

    func saveInputData(
        canNumber: String,
        rememberMe: Bool,
        actionType: ActionType,
        isWebEidAuthenticating _: Bool
    ) async {
        var isRemembered = rememberMe

        if rememberMe {
            isRemembered = await saveCAN(canNumber, key: .nfcCANKey, requiresPasscode: true)
        }

        let passcodeWriteFailed = rememberMe && !isRemembered

        if isRemembered {
            await clearTempCAN()
        } else {
            await setSigningCertificate("")
            await clearCAN()

            if passcodeWriteFailed {
                await clearTempCAN()
            } else {
                await saveTempCAN(canNumber)
            }
        }

        if actionType.isWebEidFlow {
            await dataStore.setWebEidRememberMe(isRemembered)
        } else {
            await dataStore.setNFCRememberMe(isRemembered)
        }
    }

    func getInputData(_ actionType: ActionType, _ isWebEidAuthenticating: Bool) async -> NFCInputData {
        let rememberMe = await {
            if actionType.isWebEidFlow {
                return await dataStore.getWebEidRememberMe()
            } else {
                return await dataStore.getNFCRememberMe()
            }
        }()

        let storedCan = await retrieveCAN()
        let tempCan = await retrieveTempCAN()

        let initialCan: String = {
            if actionType == .certificate {
                return storedCan ?? ""
            }
            if actionType == .signingWebEid, let tempCan, !tempCan.isEmpty {
                return tempCan
            }
            if let storedCan, !storedCan.isEmpty {
                return storedCan
            }
            if isWebEidAuthenticating, let tempCan, !tempCan.isEmpty {
                return tempCan
            }
            return ""
        }()

        return NFCInputData(
            canNumber: initialCan,
            rememberMe: rememberMe
        )
    }

    func saveCAN(_ can: String) async {
        _ = await saveCAN(can, key: .nfcCANKey, requiresPasscode: true)
    }

    func retrieveCAN() async -> String? {
        await retrieveCAN(key: .nfcCANKey)
    }

    func clearCAN() async {
        await keychainStore.remove(key: .nfcCANKey)
    }

    func saveTempCAN(_ can: String) async {
        _ = await saveCAN(can, key: .tempCANKey, requiresPasscode: false)
    }

    func retrieveTempCAN() async -> String? {
        await retrieveCAN(key: .tempCANKey)
    }

    func clearTempCAN() async {
        await keychainStore.remove(key: .tempCANKey)
    }

    func saveWebEidSigningCAN(_ can: String, signingCertBase64: String, requiresPasscode: Bool) async {
        do {
            let data = try JSONEncoder().encode(
                CachedSigningCertificate(can: can, certificate: signingCertBase64)
            )
            let saved = await keychainStore.save(
                key: KeychainKey.webEidSigningCANKey.rawValue,
                info: data,
                withPasscodeSetOnly: requiresPasscode
            )
            if !saved {
                NFCViewModel.logger().error("Failed to save Web eID signing CAN")
            }
        } catch {
            NFCViewModel.logger().error(
                "Unable to encode Web eID signing CAN: \(error.localizedDescription)"
            )
        }
    }

    func retrieveWebEidSigningCAN(signingCertBase64: String) async -> String? {
        guard let storedData = await keychainStore.retrieve(key: .webEidSigningCANKey) else {
            return nil
        }

        let cached: CachedSigningCertificate
        do {
            cached = try JSONDecoder().decode(CachedSigningCertificate.self, from: storedData)
        } catch {
            NFCViewModel.logger().error(
                "Unable to decode Web eID signing CAN: \(error.localizedDescription)"
            )
            return nil
        }

        guard let storedCert = Data(base64Encoded: cached.certificate),
              let requestedCert = Data(base64Encoded: signingCertBase64),
              storedCert == requestedCert,
              !cached.can.isEmpty,
              isValidCANFormat(cached.can) else {
            return nil
        }

        return cached.can
    }

    func clearWebEidSigningCAN() async {
        await keychainStore.remove(key: .webEidSigningCANKey)
    }

    private func saveCAN(_ can: String, key: KeychainKey, requiresPasscode: Bool) async -> Bool {
        let saved = await keychainStore.save(
            key: key.rawValue,
            info: Data(can.utf8),
            withPasscodeSetOnly: requiresPasscode
        )

        if !saved {
            NFCViewModel.logger().error("Failed to save CAN for \(key.rawValue)")
        }

        return saved
    }

    private func retrieveCAN(key: KeychainKey) async -> String? {
        guard let storedData = await keychainStore.retrieve(key: key) else {
            return nil
        }

        if let can = String(data: storedData, encoding: .utf8), isValidCANFormat(can) {
            return can
        }

        return await migrateLegacyEncryptedCAN(storedData, key: key)
    }

    private func migrateLegacyEncryptedCAN(_ storedData: Data, key: KeychainKey) async -> String? {
        do {
            let symmetricKey = try encryptedDataUtil.getSymmetricKey(fileName: nfcCANKeyFilename)

            guard let can = encryptedDataUtil.decryptSecret(storedData, with: symmetricKey),
                  isValidCANFormat(can) else {
                NFCViewModel.logger().error("Unable to migrate stored CAN for \(key.rawValue)")
                return nil
            }

            _ = await saveCAN(can, key: key, requiresPasscode: key == .nfcCANKey)
            NFCViewModel.logger().info("Migrated stored CAN for \(key.rawValue)")
            return can
        } catch {
            NFCViewModel.logger().error(
                "Unable to read stored CAN symmetric key: \(error.localizedDescription)"
            )
            return nil
        }
    }

    private func isValidCANFormat(_ value: String) -> Bool {
        value.isEmpty || (
            value.count == Constants.Validation.CANNumberLength &&
            value.allSatisfy { $0.isASCII && $0.isWholeNumber }
        )
    }

    private struct CachedSigningCertificate: Codable {
        let can: String
        let certificate: String
    }

    func getSigningCertificate() async -> String {
        guard let currentCan = await retrieveCAN(),
              let storedData = await keychainStore.retrieve(key: .signingCertKey),
              let cached = try? JSONDecoder().decode(CachedSigningCertificate.self, from: storedData),
              cached.can == currentCan else {
            return ""
        }

        return cached.certificate
    }

    func setSigningCertificate(_ cert: String) async {
        if cert.isEmpty {
            await keychainStore.remove(key: .signingCertKey)
            return
        }

        guard let currentCan = await retrieveCAN() else { return }

        guard let data = try? JSONEncoder().encode(
            CachedSigningCertificate(can: currentCan, certificate: cert)
        ) else {
            NFCViewModel.logger().error("Unable to encode cached signing certificate")
            return
        }

        let saved = await keychainStore.save(
            key: KeychainKey.signingCertKey.rawValue,
            info: data,
            withPasscodeSetOnly: true
        )

        if !saved {
            NFCViewModel.logger().error("Failed to cache signing certificate")
        }
    }

    func resetErrors() {
        canNumberErrorKey = nil
        canNumberErrorExtraArguments = []
        pinNumberErrorKey = nil
        pinNumberErrorExtraArguments = []
        nfcErrorKey = nil
        nfcErrorExtraArguments = []
    }

    func isRoleDataEnabled() async -> Bool {
        await dataStore.getIsRoleAndAddressEnabled()
    }

    func decrypt(
        CAN: String,
        pin1: String,
        cryptoContainer: CryptoContainerProtocol?,
        strings: NFCSessionStrings
    ) async
    -> CryptoContainerProtocol? {
        NFCViewModel.logger().info("NFC: Starting NFC decryption")
        let containerFile = await cryptoContainer?.getRawContainerFile() ?? URL(fileURLWithPath: "")
        let recipients = await cryptoContainer?.getRecipients() ?? []
        let pinSecureData = SecureData(Array(pin1.utf8))
        await clearTempCAN()
        actionMessageKey = "NFC hold card"
        operationDecrypt.onStepChange = { [weak self] step in
            self?.actionMessageKey = step >= 4 ? "Decrypting in progress" : "NFC hold card"
        }

        do {
            NFCViewModel.logger().info("NFC: Starting decryption operation")
            let container = try await operationDecrypt.processDecrypt(
                canNumber: CAN,
                pin1Number: pinSecureData,
                containerFile: containerFile,
                recipients: recipients,
                strings: strings
            )
            NFCViewModel.logger().info("NFC: Decryption completed successfully")
            return container
        } catch {
            NFCViewModel.logger().error("NFC: Decryption operation failed")

            if let idCardInternalError = error as? IdCardInternalError {
                let idCardError = idCardInternalError.getIdCardError()
                NFCViewModel.logger().error("NFC: IdCardError: \(idCardError)")
                handleIdCardError(idCardError, pinType: CodeType.pin1)
                return nil
            }

            if let nfcIdCardError = error as? nfclib.IdCardInternalError {
                handleIdCardError(IdCardError(nfcIdCardError.getIdCardError()), pinType: CodeType.pin1)
                return nil
            }

            if let decryptError = error as? DecryptError {
                NFCViewModel.logger().error("NFC: ReadCertAndDecryptError: \(decryptError.localizedDescription)")
                handleDecryptError(error: decryptError)
                return nil
            }

            if (error as NSError).isCryptoNetworkError {
                NFCViewModel.logger().error("NFC: Unable to reach the key server")
                nfcErrorKey = "No Internet connection"
                nfcErrorExtraArguments = []
                return nil
            }

            NFCViewModel.logger().error("NFC: Unexpected error type: \(type(of: error))")
            NFCViewModel.logger().error("NFC: Error details: \(error)")
            nfcErrorKey = "NFC session error"
            nfcErrorExtraArguments = []
            return nil
        }
    }

    func sign(
        canNumber: String,
        pin2: String,
        roleData: RoleData,
        signedContainer: SignedContainerProtocol,
        strings: NFCSessionStrings
    ) async -> SignedContainerProtocol? {
        NFCViewModel.logger().info("NFC: Starting NFC signing")
        signatureExtensionFailed = false
        let pin2Data = pin2.data(using: .utf8)
        guard let pin2Data else {
            NFCViewModel.logger().error("NFC: Failed to convert PIN2 to Data")
            return nil
        }

        guard let containerFile = await signedContainer.getRawContainerFile() else {
            NFCViewModel.logger().error("NFC: Failed to get container file path")
            return nil
        }

        NFCViewModel.logger().info("NFC: Getting language")
        let appLanguage = await dataStore.getSelectedLanguage()

        NFCViewModel.logger().info("NFC: Getting User-Agent")
        let appInfo = userAgentUtil.appInfo(diagnostics: .nfc, language: appLanguage)
        await clearTempCAN()

        actionMessageKey = "NFC hold card"
        operationReadCertAndSign.onStepChange = { [weak self] step in
            self?.actionMessageKey = step >= 4 ? "Signing in progress" : "NFC hold card"
        }

        do {
            NFCViewModel.logger().info("NFC: Starting signing operation")
            let result = try await operationReadCertAndSign.startOperation(
                canNumber: canNumber,
                pin2Number: SecureData(pin2Data),
                signedContainer: signedContainer,
                containerPath: containerFile,
                roleData: roleData,
                userAgent: appInfo,
                strings: strings
            )
            NFCViewModel.logger().info("NFC: Signature added successfully")
            let isLTAEnabled = await dataStore.getIsDefaultLTAEnabled()
            do {
                return try await result.extendSignature(isLTAEnabled)
            } catch {
                NFCViewModel.logger().error("NFC: Unable to extend signature: \(error)")
                signatureExtensionFailed = true
                return result
            }
        } catch {
            NFCViewModel.logger().error("NFC: Signing operation failed")

            if let idCardInternalError = error as? IdCardInternalError {
                let idCardError = idCardInternalError.getIdCardError()
                NFCViewModel.logger().error("NFC: IdCardError: \(idCardError)")
                handleIdCardError(idCardError, pinType: .pin2)
                return nil
            }

            if let nfcIdCardError = error as? nfclib.IdCardInternalError {
                handleIdCardError(IdCardError(nfcIdCardError.getIdCardError()), pinType: .pin2)
                return nil
            }

            if let readCertSignError = error as? ReadCertAndSignError {
                NFCViewModel.logger().error("NFC: ReadCertAndSignError: \(readCertSignError.localizedDescription)")
                handleReadCertAndSignError(error: readCertSignError)
                return nil
            }

            if let digiDocError = error as? DigiDocError {
                NFCViewModel.logger().error("NFC: DigiDocError: \(digiDocError.localizedDescription)")
                handleDigiDocError(error: digiDocError)
                return nil
            }

            NFCViewModel.logger().error("NFC: Unexpected error type: \(type(of: error))")
            NFCViewModel.logger().error("NFC: Error details: \(error)")
            nfcErrorKey = "General error"
            return nil
        }
    }

    func auth(
        canNumber: String,
        pin1: String,
        origin: String,
        challenge: String,
        strings: NFCSessionStrings
    ) async -> WebEidAuthReturnData? {
        NFCViewModel.logger().info("NFC: Starting NFC Web eID auth")
        let pin1Data = pin1.data(using: .utf8)
        guard let pin1Data else {
            NFCViewModel.logger().error("NFC: Failed to convert PIN1 to Data")
            return nil
        }

        NFCViewModel.logger().info("NFC: Getting language")
        let appLanguage = await dataStore.getSelectedLanguage()

        NFCViewModel.logger().info("NFC: Getting User-Agent")
        let userAgent = userAgentUtil.userAgent(diagnostics: .nfc, language: appLanguage)

        do {
            NFCViewModel.logger().info("NFC: Starting Web eID auth operation")
            let result = try await operationWebEidAuth.startOperation(
                canNumber: canNumber,
                pin1Number: SecureData(pin1Data),
                origin: origin,
                challenge: challenge,
                userAgent: userAgent,
                strings: strings
            )
            NFCViewModel.logger().info("NFC: Web eID authenticated successfully")
            return result
        } catch {
            NFCViewModel.logger().error("NFC: Web eID auth operation failed")

            if let idCardInternalError = error as? IdCardInternalError {
                let idCardError = idCardInternalError.getIdCardError()
                NFCViewModel.logger().error("NFC: IdCardError: \(idCardError)")
                handleIdCardError(idCardError, pinType: .pin1)
                return nil
            }

            if let nfcIdCardError = error as? nfclib.IdCardInternalError {
                handleIdCardError(IdCardError(nfcIdCardError.getIdCardError()), pinType: .pin1)
                return nil
            }

            if let webEidAuthError = error as? ReadCertAndSignError {
                NFCViewModel.logger().error("NFC: WebEidAuthError: \(webEidAuthError.localizedDescription)")
                handleReadCertAndSignError(error: webEidAuthError)
                return nil
            }

            if let digiDocError = error as? DigiDocError {
                NFCViewModel.logger().error("NFC: DigiDocError: \(digiDocError.localizedDescription)")
                handleDigiDocError(error: digiDocError)
                return nil
            }

            NFCViewModel.logger().error("NFC: Unexpected error type: \(type(of: error))")
            NFCViewModel.logger().error("NFC: Error details: \(error)")
            nfcErrorKey = "General error"
            return nil
        }
    }

    func certificate(
        canNumber: String,
        strings: NFCSessionStrings
    ) async -> String? {
        NFCViewModel.logger().info("NFC: Starting NFC Web eID certificate")

        do {
            NFCViewModel.logger().info("NFC: Starting Web eID certificate operation")
            let result = try await operationReadCert.startReading(
                canNumber: canNumber,
                strings: strings
            )
            NFCViewModel.logger().info("NFC: Web eID certificate operation success")
            return result
        } catch {
            NFCViewModel.logger().error("NFC: Web eID certificate operation failed")

            if let idCardInternalError = error as? IdCardInternalError {
                let idCardError = idCardInternalError.getIdCardError()
                NFCViewModel.logger().error("NFC: IdCardError: \(idCardError)")
                handleIdCardError(idCardError, pinType: .pin2)
                return nil
            }

            if let nfcIdCardError = error as? nfclib.IdCardInternalError {
                handleIdCardError(IdCardError(nfcIdCardError.getIdCardError()), pinType: .pin2)
                return nil
            }

            if let readCertError = error as? ReadCertAndSignError {
                NFCViewModel.logger().error("NFC: ReadCertError: \(readCertError.localizedDescription)")
                handleReadCertAndSignError(error: readCertError)
                return nil
            }

            if let digiDocError = error as? DigiDocError {
                NFCViewModel.logger().error("NFC: DigiDocError: \(digiDocError.localizedDescription)")
                handleDigiDocError(error: digiDocError)
                return nil
            }

            NFCViewModel.logger().error("NFC: Unexpected error type: \(type(of: error))")
            NFCViewModel.logger().error("NFC: Error details: \(error)")
            nfcErrorKey = "General error"
            return nil
        }
    }

    // swiftlint:disable:next function_parameter_count
    func signWebEid(
        canNumber: String,
        pin2: String,
        responseUri: String,
        hash: String,
        expectedSigningCertBase64: String?,
        strings: NFCSessionStrings
    ) async -> WebEidSignReturnData? {
        NFCViewModel.logger().info("NFC: Starting NFC Web eID signing")
        let pin2Data = pin2.data(using: .utf8)
        guard let pin2Data else {
            NFCViewModel.logger().error("NFC: Failed to convert PIN2 to Data")
            return nil
        }

        NFCViewModel.logger().info("NFC: Getting language")
        let appLanguage = await dataStore.getSelectedLanguage()

        NFCViewModel.logger().info("NFC: Getting User-Agent")
        let userAgent = userAgentUtil.userAgent(diagnostics: .nfc, language: appLanguage)

        do {
            NFCViewModel.logger().info("NFC: Starting Web eID signing operation")
            let result = try await operationWebEidSign.startOperation(
                canNumber: canNumber,
                pin2Number: SecureData(pin2Data),
                responseUri: responseUri,
                hash: hash,
                expectedSigningCertBase64: expectedSigningCertBase64,
                userAgent: userAgent,
                strings: strings
            )
            NFCViewModel.logger().info("NFC: Web eID signature added successfully")
            return result
        } catch {
            NFCViewModel.logger().error("NFC: Web eID signing operation failed")

            if let idCardInternalError = error as? IdCardInternalError {
                let idCardError = idCardInternalError.getIdCardError()
                NFCViewModel.logger().error("NFC: IdCardError: \(idCardError)")
                handleIdCardError(idCardError, pinType: .pin2)
                return nil
            }

            if let nfcIdCardError = error as? nfclib.IdCardInternalError {
                handleIdCardError(IdCardError(nfcIdCardError.getIdCardError()), pinType: .pin2)
                return nil
            }

            if let readCertSignError = error as? ReadCertAndSignError {
                NFCViewModel.logger().error("NFC: ReadCertAndSignError: \(readCertSignError.localizedDescription)")
                handleReadCertAndSignError(error: readCertSignError)
                return nil
            }

            if let digiDocError = error as? DigiDocError {
                NFCViewModel.logger().error("NFC: DigiDocError: \(digiDocError.localizedDescription)")
                handleDigiDocError(error: digiDocError)
                return nil
            }

            NFCViewModel.logger().error("NFC: Unexpected error type: \(type(of: error))")
            NFCViewModel.logger().error("NFC: Error details: \(error)")
            nfcErrorKey = "General error"
            return nil
        }
    }

    public func readCardData(
        CAN: String,
        strings: NFCSessionStrings
    ) async -> IdCardData? {
        do {
            let nfcCardData = try await operationReadCardData.startReading(
                canNumber: CAN,
                strings: strings
            )

            let authCertNotValidDate = try certificateUtil.getNotValidDate(nfcCardData.authenticationCertificate)
            let signCertNotValidDate = try certificateUtil.getNotValidDate(nfcCardData.signatureCertificate)
            guard let authCertNotValidDate else {
                NFCViewModel.logger().error("NFC: Failed to get authentication certificate not valid date")
                nfcErrorKey = "General error"
                return nil
            }
            guard let signCertNotValidDate else {
                NFCViewModel.logger().error("NFC: Failed to get signing certificate not valid date")
                nfcErrorKey = "General error"
                return nil
            }

            return IdCardData(
                publicData: nfcCardData.publicData,
                authCertNotValidDate: authCertNotValidDate,
                signCertNotValidDate: signCertNotValidDate,
                pinResponse: nfcCardData.pinResponse,
                isPUKChangeable: nfcCardData.isPUKChangable
            )
        } catch {
            NFCViewModel.logger().error("NFC: Failed to read card data")

            if let idCardInternalError = error as? IdCardInternalError {
                let idCardError = idCardInternalError.getIdCardError()
                NFCViewModel.logger().error("NFC: IdCardError: \(idCardError)")
                handleIdCardError(idCardError, pinType: .pin2)
                return nil
            }

            if let nfcIdCardError = error as? nfclib.IdCardInternalError {
                handleIdCardError(IdCardError(nfcIdCardError.getIdCardError()), pinType: .pin2)
                return nil
            }

            NFCViewModel.logger().error("NFC: Unexpected error type: \(type(of: error))")
            NFCViewModel.logger().error("NFC: Error details: \(error)")
            nfcErrorKey = "General error"
            return nil
        }
    }

    public func saveMyEidCAN(_ can: String) {
        sharedMyEidSession.setCAN(can)
    }

    private func handleIdCardError(_ error: IdCardError, pinType: CodeType) {
        NFCViewModel.logger().error("NFC: ID Card error: \(error)")

        switch error {
        case .cancelledByUser:
            nfcErrorKey = nil
            nfcErrorExtraArguments = []
        case .pinLocked:
            showNfcAlertMessage = true
            if pinType == .pin2 {
                nfcAlertMessageKey = "PIN2 locked"
                nfcAlertMessageUrl = "PIN2 locked URL"
            } else {
                nfcAlertMessageKey = "PIN1 locked"
                nfcAlertMessageUrl = "PIN1 locked URL"
            }
        case .notActivated:
            showNfcAlertMessage = true
            nfcAlertMessageKey = pinType == .pin2
                ? "ID card courier must activate to sign"
                : "ID card courier must activate to decrypt"
            nfcAlertMessageUrl = "ID card courier activate URL"
        case .wrongCAN:
            nfcErrorKey = "Wrong CAN"
            nfcErrorExtraArguments = []
        case .wrongPIN(let triesLeft):
            if triesLeft > 1 {
                nfcErrorKey = "PIN verification error multiple"
                nfcErrorExtraArguments = [pinType.name, String(triesLeft)]
            } else if triesLeft == 1 {
                nfcErrorKey = "PIN verification error one"
                nfcErrorExtraArguments = [pinType.name]
            } else {
                nfcErrorKey = "PIN blocked"
                nfcErrorExtraArguments = [pinType.name]
            }
        case .sessionError:
            nfcErrorKey = "NFC session error"
            nfcErrorExtraArguments = []
        default:
            nfcErrorKey = "NFC technical error"
            nfcErrorExtraArguments = []
        }
    }

    private func handleReadCertAndSignError(error: ReadCertAndSignError) {
        switch error {
        case .cancelled:
            nfcErrorKey = nil
        case .signedContainerNil,
        .roleDataNil,
        .containerPathNil,
        .userAgentEmpty,
        .hashInvalid,
        .invalidCertificate,
        .missingPublicKey,
        .unsupportedAlgorithm:
            NFCViewModel.logger().error("NFC: Configuration error")
            nfcErrorKey = "NFC session error"
        case .certMismatch:
            certMismatch = true
            NFCViewModel.logger().error(
                "Web eID signing failed - signing certificate does not match previously used certificate"
            )
            nfcErrorKey = "NFC certificate mismatch error"
        case .unknown(let underlying):
            NFCViewModel.logger().error("NFC: Unknown error - \(underlying)")
            nfcErrorKey = "General error"
        }
    }

    private func handleDigiDocError(error: DigiDocError) {
        switch error {
        case .signatureAddingFailed(let underlying):
            handleDigiDocSignError(errorDetail: underlying)
        default:
            NFCViewModel.logger().error("NFC: Unknown DigiDoc error - \(error)")
            nfcErrorKey = "General error"
        }
    }

    private func handleDigiDocSignError(errorDetail: ErrorDetail) {
        NFCViewModel.logger().error("NFC: DigiDoc signature adding error - \(errorDetail.description)")
        switch errorDetail.code {
        case 5, 6:
            nfcErrorKey = "Certificate status revoked"
        case 7:
            showNfcAlertMessage = true
            nfcAlertMessageKey = "OCSP response not in valid time slot"
            nfcAlertMessageUrl = "OCSP response not in valid time slot url"
        case 18:
            showNfcAlertMessage = true
            nfcAlertMessageKey = "Too many requests"
            nfcAlertMessageUrl = "Too many requests url"
            nfcAlertMessageExtraArguments = ["NFC"]
        case 20:
            nfcErrorKey = "No Internet connection"
        case 101, 102:
            nfcErrorKey = "SSL handshake failed"
        default:
            nfcErrorKey = "General error"
        }
    }

    private func handleDecryptError(error: DecryptError) {
        switch error {
        case .cancelled:
            nfcErrorKey = nil
        case .containerFileInvalid, .recipientsEmpty:
            NFCViewModel.logger().error("NFC: Configuration error")
            nfcErrorKey = "NFC session error"
        case .noCertLock:
            NFCViewModel.logger().error("NFC: Failed to find lock for cert")
            nfcErrorKey = "Failed to find lock for cert"
        case .unknown(let underlying):
            NFCViewModel.logger().error("NFC: Unknown error - \(underlying)")
            nfcErrorKey = "General error"
        }
    }

    private func checkCANNumberValidity(canNumber: String) {
        guard isValidCANFormat(canNumber) else {
            canNumberErrorKey = "CAN length requirement"
            canNumberErrorExtraArguments = [String(
                Constants.Validation.CANNumberLength
            )]
            return
        }
        canNumberErrorKey = ""
    }

    private func checkPINNumberValidity(pinNumber: String, pinType: CodeType?) {
        let codeType = pinType ?? .puk

        guard pinNumber.isEmpty || codeType.validateFormat(Array(pinNumber.utf8)) == nil else {
            pinNumberErrorKey = "PIN length requirement"
            pinNumberErrorExtraArguments = [
                pinType?.name ?? "",
                String(codeType.minimumLength),
                String(codeType.maximumLength)
            ]
            return
        }
        pinNumberErrorKey = ""
    }
}

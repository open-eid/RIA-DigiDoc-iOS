// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Foundation
import nfclib

public struct NFCSessionStringsUtil {
    private let localize: (String, [String]) -> String

    public init(localize: @escaping (String, [String]) -> String) {
        self.localize = localize
    }

    public func makeDefault(pinName: String) -> NFCSessionStrings {
        customLocalizations(pinName: pinName)
    }

    public func makeForDecrypt(pinName: String) -> NFCSessionStrings {
        customLocalizations(
            pinName: pinName,
            step4Message: localize("Decrypting in progress", []),
            successMessage: localize("Container successfully decrypted", []),
            courierCardErrorMessage: localize("ID card courier must activate to decrypt", [])
        )
    }

    public func makeForSigning(pinName: String) -> NFCSessionStrings {
        customLocalizations(
            pinName: pinName,
            step4Message: localize("Signing in progress", []),
            successMessage: localize("Container signed successfully", []),
            courierCardErrorMessage: localize("ID card courier must activate to sign", [])
        )
    }

    public func makeForUnblock(pinName: String) -> NFCSessionStrings {
        customLocalizations(
            pinAction: .unblock,
            pinName: pinName,
            successMessage: localize("PIN unblocked", [pinName])
        )
    }

    public func makeForChangePin(pinName: String) -> NFCSessionStrings {
        customLocalizations(
            pinAction: .change,
            pinName: pinName,
            successMessage: localize("PIN changed", [pinName])
        )
    }

    public func customLocalizations(
        pinAction: MyEidPinCodeAction? = nil,
        pinName: String,
        initialMessage: String? = nil,
        step1Message: String? = nil,
        step2Message: String? = nil,
        step3Message: String? = nil,
        step4Message: String? = nil,
        successMessage: String? = nil,
        canErrorMessage: String? = nil,
        pinWrongMultipleErrorMessage: String? = nil,
        pinWrongErrorMessage: String? = nil,
        pinBlockedErrorMessage: String? = nil,
        pinLockedErrorMessage: String? = nil,
        wrongCardErrorMessage: String? = nil,
        courierCardErrorMessage: String? = nil,
        technicalErrorMessage: String? = nil,
        sessionErrorMessage: String? = nil,
        cardNotSupportedErrorMessage: String? = nil,
        ocspTimeslotErrorMessage: String? = nil,
        certificateRevokedErrorMessage: String? = nil,
        tooManyRequestsErrorMessage: String? = nil,
        networkErrorMessage: String? = nil,
        sslErrorMessage: String? = nil
    ) -> NFCSessionStrings {
        NFCSessionStrings(
            initialMessage: initialMessage ?? localize("Please place your ID card against the smart device", []),
            step1Message: step1Message ?? localize(
                "Hold your ID card against your smart device until the data is read", []),
            step2Message: step2Message ?? localize("Reading data", []),
            step3Message: step3Message ?? localize("Reading certificate", []),
            step4Message: step4Message ?? localize("Reading data", []),
            successMessage: successMessage ?? localize("Data read", []),
            canErrorMessage: canErrorMessage ?? localize("Wrong CAN", []),
            pinWrongMultipleErrorMessage: pinWrongMultipleErrorMessage ?? localize(
                "PIN verification error multiple", [pinAction == .unblock ? CodeType.puk.name : pinName, "2"]),
            pinWrongErrorMessage: pinWrongErrorMessage ?? localize(
                "PIN verification error one",
                [pinAction == .unblock ? CodeType.puk.name : pinName]
            ),
            pinBlockedErrorMessage: pinBlockedErrorMessage ?? (pinAction == nil
                ? localize("PIN blocked go to My eID", [pinName])
                : localize("PIN blocked", [pinAction == .unblock ? CodeType.puk.name : pinName])),
            pinLockedErrorMessage: pinLockedErrorMessage ?? {
                switch pinName {
                case CodeType.pin1.name: return localize("PIN1 locked", [])
                case CodeType.pin2.name: return localize("PIN2 locked", [])
                default: return localize("NFC technical error", [])
                }
            }(),
            wrongCardErrorMessage: wrongCardErrorMessage ?? localize("Failed to find lock for cert", []),
            courierCardErrorMessage: courierCardErrorMessage ?? localize("ID card courier must activate to sign", []),
            technicalErrorMessage: technicalErrorMessage ?? localize("NFC technical error", []),
            sessionErrorMessage: sessionErrorMessage ?? localize("NFC session error", []),
            cardNotSupportedErrorMessage: cardNotSupportedErrorMessage ?? localize("NFC card not supported", []),
            ocspTimeslotErrorMessage: ocspTimeslotErrorMessage ?? localize("OCSP response not in valid time slot", []),
            certificateRevokedErrorMessage: certificateRevokedErrorMessage ?? localize(
                "Certificate status revoked", []),
            tooManyRequestsErrorMessage: tooManyRequestsErrorMessage ?? localize("Too many requests", ["NFC"]),
            networkErrorMessage: networkErrorMessage ?? localize("No Internet connection", []),
            sslErrorMessage: sslErrorMessage ?? localize("SSL handshake failed", []),
        )
    }
}

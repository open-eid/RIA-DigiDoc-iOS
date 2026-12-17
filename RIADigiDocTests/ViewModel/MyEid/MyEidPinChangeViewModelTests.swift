// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Testing
import nfclib

@MainActor
final class MyEidPinChangeViewModelTests {
    private let mockSharedMyEidSession: SharedMyEidSessionProtocolMock
    private let mockOperationChangePin: OperationChangePinProtocolMock
    private let mockOperationUnblockPin: OperationUnblockPinProtocolMock

    public init() async throws {
        mockSharedMyEidSession = SharedMyEidSessionProtocolMock()
        mockOperationChangePin = OperationChangePinProtocolMock()
        mockOperationUnblockPin = OperationUnblockPinProtocolMock()
    }

    // MARK: - Helper methods

    private func makeNFCStringsUtil() -> NFCSessionStringsUtil {
        NFCSessionStringsUtil { key, _ in
            return key
        }
    }

    // MARK: - Initialization tests

    @Test
    func init_changePin1Success() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        #expect(viewModel.personalCode == "60001019906")
        #expect(viewModel.pinAction == .change)
        #expect(viewModel.codeType == .pin1)
        #expect(viewModel.actionMethod == .idCardViaNFC)
        #expect(viewModel.step == .current)
        #expect(viewModel.isFirstStep == true)
    }

    // MARK: - handleBackButton tests

    @Test
    func handleBackButton_doesNothingOnFirstStep() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.handleBackButton()

        #expect(viewModel.step == .current)
        #expect(viewModel.isFirstStep == true)
    }

    @Test
    func handleBackButton_goesBackToPreviousStep() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "1234"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        #expect(viewModel.step == .new)

        viewModel.handleBackButton()

        #expect(viewModel.step == .current)
        #expect(viewModel.input == "")
    }

    // MARK: - isPINLengthValid tests

    @Test
    func isPINLengthValid_pin1ValidLength() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        let result = viewModel.isPINLengthValid(for: .pin1, pin: [49, 50, 51, 52]) // "1234"

        #expect(result == true)
    }

    @Test
    func isPINLengthValid_pin1TooShort() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        let result = viewModel.isPINLengthValid(for: .pin1, pin: [49, 50, 51]) // "123"

        #expect(result == false)
    }

    @Test
    func isPINLengthValid_pin2ValidLength() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin2,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        let result = viewModel.isPINLengthValid(for: .pin2, pin: [49, 50, 51, 52, 53]) // "12345"

        #expect(result == true)
    }

    @Test
    func isPINLengthValid_pin2TooShort() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin2,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        let result = viewModel.isPINLengthValid(for: .pin2, pin: [49, 50, 51, 52]) // "1234"

        #expect(result == false)
    }

    @Test
    func isPINLengthValid_pukValidLength() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .unblock,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        let result = viewModel.isPINLengthValid(for: .puk, pin: [49, 50, 51, 52, 53, 54, 55, 56]) // "12345678"

        #expect(result == true)
    }

    @Test
    func isPINLengthValid_pukTooShort() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .puk,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        let result = viewModel.isPINLengthValid(for: .puk, pin: [49, 50, 51, 52, 53, 54, 55]) // "1234567"

        #expect(result == false)
    }

    @Test
    func isPINLengthValid_containsNonNumeric() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        let result = viewModel.isPINLengthValid(for: .pin1, pin: [49, 50, 97, 98]) // "12ab"

        #expect(result == false)
    }

    // MARK: - verifyNewCode tests

    @Test
    func verifyNewCode_validPin() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "4827"
        viewModel.verifyNewCode()

        #expect(viewModel.inputErrorMessage == nil)
    }

    @Test
    func verifyNewCode_tooEasySameDigits() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "1111"
        viewModel.verifyNewCode()

        #expect(viewModel.step == .current)
        #expect(viewModel.inputErrorMessage == "PIN too easy")
        #expect(viewModel.inputErrorMessageExtraArguments == [CodeType.pin1.name])
    }

    @Test
    func verifyNewCode_partOfPersonalCode() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "0101"
        viewModel.verifyNewCode()

        #expect(viewModel.inputErrorMessage == "PIN part of personal code")
        #expect(viewModel.inputErrorMessageExtraArguments == [CodeType.pin1.name])
    }

    @Test
    func verifyNewCode_birthDateVariant() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "2000"
        viewModel.verifyNewCode()

        #expect(viewModel.inputErrorMessage == "PIN part of date of birth")
        #expect(viewModel.inputErrorMessageExtraArguments == [CodeType.pin1.name])
    }

    @Test(arguments: [
        (CodeType.pin1, "08011980"),
        (CodeType.pin1, "19800108"),
        (CodeType.pin1, "080180"),
        (CodeType.pin2, "08011980"),
        (CodeType.pin2, "19800108"),
        (CodeType.pin2, "080180"),
        (CodeType.puk, "08011980"),
        (CodeType.puk, "19800108")
    ])
    func verifyNewCode_rejectsFullBirthDateInEveryFormat(codeType: CodeType, newCode: String) async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: codeType,
            personalCode: "38001085718",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = newCode
        viewModel.verifyNewCode()

        #expect(viewModel.inputErrorMessage == "PIN part of date of birth")
        #expect(viewModel.inputErrorMessageExtraArguments == [codeType.name])
    }

    @Test(arguments: ["0119", "9800", "0180"])
    func verifyNewCode_rejectsPartOfBirthDateInEveryFormat(newCode: String) async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "38001085718",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = newCode
        viewModel.verifyNewCode()

        #expect(viewModel.inputErrorMessage == "PIN part of date of birth")
    }

    @Test(arguments: ["01012000", "20000101", "010100"])
    func verifyNewCode_rejectsBirthDateInTwoThousands(newCode: String) async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin2,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = newCode
        viewModel.verifyNewCode()

        #expect(viewModel.inputErrorMessage == "PIN part of date of birth")
    }

    @Test(arguments: [(CodeType.pin1, "090180"), (CodeType.pin2, "19800109"), (CodeType.puk, "09011980")])
    func verifyNewCode_acceptsDateOtherThanBirthDate(codeType: CodeType, newCode: String) async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: codeType,
            personalCode: "38001085718",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = newCode
        viewModel.verifyNewCode()

        #expect(viewModel.inputErrorMessage == nil)
    }

    @Test
    func submit_doesNotUnblockWithBirthDateAsNewPin() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .unblock,
            codeType: .pin1,
            personalCode: "38001085718",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "48623423"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        viewModel.input = "080180"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        #expect(viewModel.step == .new)
        #expect(viewModel.newCode == nil)
        #expect(viewModel.inputErrorMessage == "PIN part of date of birth")
        #expect(mockOperationUnblockPin.startReadingCallCount == 0)
    }

    @Test
    func handleBackButton_clearsCodesThatWillBeReentered() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "38001085718",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "4862"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())
        viewModel.input = "8261"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        viewModel.handleBackButton()

        #expect(viewModel.step == .new)
        #expect(viewModel.newCode == nil)
        #expect(viewModel.currentCode == Array("4862".utf8))

        viewModel.handleBackButton()

        #expect(viewModel.step == .current)
        #expect(viewModel.currentCode == nil)
    }

    @Test
    func submit_clearsCodesBeforeCardOperationStarts() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "38001085718",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        var wereCodesCleared = false
        mockOperationChangePin.startChangingHandler = { _, _, _, _, _ in
            wereCodesCleared = await MainActor.run {
                viewModel.currentCode == nil && viewModel.newCode == nil
            }
        }

        viewModel.input = "4862"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())
        viewModel.input = "8261"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())
        viewModel.input = "8261"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        #expect(mockOperationChangePin.startChangingCallCount == 1)
        #expect(wereCodesCleared)
    }

    // MARK: - verifyRepeatedCode tests

    @Test
    func verifyRepeatedCode_returnsTrue() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "4862"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        #expect(viewModel.step == .new)
        viewModel.input = "8261"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())
        #expect(viewModel.step == .confirm)
        viewModel.input = "8261"
        let result = viewModel.verifyRepeatedCode()

        #expect(result == true)
    }

    @Test
    func verifyRepeatedCode_returnsFalse() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "4862"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        viewModel.input = "8261"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        viewModel.input = "6284"
        let result = viewModel.verifyRepeatedCode()

        #expect(result == false)
    }

    // MARK: - resetErrors tests

    @Test
    func resetErrors_clearsAllErrors() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "1111"
        viewModel.verifyNewCode()

        #expect(viewModel.inputErrorMessage != nil)

        viewModel.resetErrors()

        #expect(viewModel.inputErrorMessage == nil)
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.isBlocked == false)
        #expect(viewModel.isSuccess == false)
    }

    // MARK: - handleConfirmStepError tests

    @Test
    func handleConfirmStepError_setsErrorOnConfirmStep() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "4063"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())
        viewModel.input = "8061"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        viewModel.input = "1234"
        viewModel.handleConfirmStepError()

        #expect(viewModel.inputErrorMessage == "PIN repeat error")
        #expect(viewModel.inputErrorMessageExtraArguments == [CodeType.pin1.name])
    }

    // MARK: - Submit confirm step

    @Test
    func submit_performsNFCCodeChange() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "4862"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        viewModel.input = "8261"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        viewModel.input = "8261"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        #expect(mockOperationChangePin.startChangingCallCount == 1)
    }

    @Test
    func submit_performsNFCCodeUnblock() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .unblock,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "48623423"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        viewModel.input = "8261"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        viewModel.input = "8261"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        #expect(mockOperationUnblockPin.startReadingCallCount == 1)
    }

    @Test
    func isPINLengthValid_pin1TooLong() async throws {
        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        let result = viewModel.isPINLengthValid(for: .pin1, pin: Array("1234567890123".utf8))

        #expect(result == false)
    }

    @Test
    func submit_cancellingCardOperationAllowsStartingOver() async throws {
        mockOperationChangePin.startChangingHandler = { _, _, _, _, _ in
            throw IdCardInternalError.cancelledByUser
        }

        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "38001085718",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        for code in ["4862", "8261", "8261"] {
            viewModel.input = code
            await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())
        }

        #expect(viewModel.step == .current)
        #expect(viewModel.isFirstStep)
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.inputErrorMessage == nil)
        #expect(viewModel.isSuccess == false)

        mockOperationChangePin.startChangingHandler = { _, _, _, _, _ in }

        for code in ["4862", "8261", "8261"] {
            viewModel.input = code
            await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())
        }

        #expect(mockOperationChangePin.startChangingCallCount == 2)
        #expect(viewModel.isSuccess)
    }

    @Test
    func submit_cardRejectingNewPinReportsRejectionRatherThanGeneralError() async throws {
        mockOperationChangePin.startChangingHandler = { _, _, _, _, _ in
            throw IdCardInternalError.invalidNewPin
        }

        let viewModel = MyEidPinChangeViewModel(
            pinAction: .change,
            codeType: .pin1,
            personalCode: "60001019906",
            actionMethod: .idCardViaNFC,
            sharedMyEidSession: mockSharedMyEidSession,
            operationChangePin: mockOperationChangePin,
            operationUnblockPin: mockOperationUnblockPin
        )

        viewModel.input = "4862"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        viewModel.input = "8261"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        viewModel.input = "8261"
        await viewModel.submit(nfcStringsUtil: makeNFCStringsUtil())

        #expect(viewModel.errorMessage == "PIN too easy")
        #expect(viewModel.errorMessageExtraArguments == [CodeType.pin1.name])
        #expect(viewModel.step == .current)
        #expect(viewModel.isSuccess == false)
    }
}

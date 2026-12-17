// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Foundation
import Testing

struct PasswordRequirementTests {

    private func unmet(_ password: String) -> [PasswordRequirement] {
        PasswordRequirement.allCases.filter { !$0.isMet(by: password) }
    }

    @Test
    func isMet_acceptsPasswordMeetingEveryRule() {
        #expect(unmet("Abcdefghij1234567890").isEmpty)
    }

    @Test
    func isMet_reportsEveryRuleForEmptyPassword() {
        #expect(unmet("") == [.length, .number, .uppercase, .lowercase])
    }

    @Test(arguments: [
        ("Abcdefghij123456789", PasswordRequirement.length),
        ("Abcdefghijklmnopqrstu", PasswordRequirement.number),
        ("abcdefghij1234567890", PasswordRequirement.uppercase),
        ("ABCDEFGHIJ1234567890", PasswordRequirement.lowercase)
    ])
    func isMet_reportsOnlyTheMissingRule(password: String, missing: PasswordRequirement) {
        #expect(unmet(password) == [missing])
    }

    @Test
    func isMet_acceptsLengthBoundaries() {
        let shortest = "Aa1" + String(repeating: "x", count: PasswordRequirement.minimumLength - 3)
        let longest = "Aa1" + String(repeating: "x", count: PasswordRequirement.maximumLength - 3)

        #expect(PasswordRequirement.length.isMet(by: shortest))
        #expect(PasswordRequirement.length.isMet(by: longest))
        #expect(!PasswordRequirement.length.isMet(by: longest + "x"))
    }

    @Test(arguments: ["en", "et"])
    func errorKey_resolvesToATranslatedSuggestion(languageCode: String) async throws {
        let dataStore = DataStoreProtocolMock()
        dataStore.getSelectedLanguageHandler = { languageCode }
        let languageSettings = await LanguageSettings(dataStore: dataStore)
        await languageSettings.setSelectedLanguage(newLanguageCode: languageCode)

        for requirement in PasswordRequirement.allCases {
            let text = await languageSettings.localized(requirement.errorKey)
            #expect(text != requirement.errorKey, "'\(requirement.errorKey)' is missing in \(languageCode)")
        }
    }
}

// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Testing

struct SelectionControlAccessibilityTests {
    private let mockDataStore = DataStoreProtocolMock()

    @Test(arguments: [
        ("en", SelectionControlRole.radioButton, true, "selected, radio button"),
        ("en", SelectionControlRole.radioButton, false, "unselected, radio button"),
        ("et", SelectionControlRole.radioButton, true, "valitud, raadionupp"),
        ("et", SelectionControlRole.radioButton, false, "valimata, raadionupp"),
        ("en", SelectionControlRole.checkbox, true, "checked, checkbox"),
        ("en", SelectionControlRole.checkbox, false, "unchecked, checkbox"),
        ("et", SelectionControlRole.checkbox, true, "valitud, märkeruut"),
        ("et", SelectionControlRole.checkbox, false, "valimata, märkeruut")
    ])
    @MainActor
    func accessibilityValue_announcesTranslatedStateAndRole(
        languageCode: String,
        role: SelectionControlRole,
        isSelected: Bool,
        expectedValue: String
    ) async {
        mockDataStore.getSelectedLanguageHandler = { languageCode }
        let languageSettings = LanguageSettings(dataStore: mockDataStore)
        await languageSettings.setSelectedLanguage(newLanguageCode: languageCode)

        let value = role.accessibilityValue(isSelected: isSelected) { key in
            languageSettings.localized(key)
        }

        #expect(value == expectedValue)
    }
}

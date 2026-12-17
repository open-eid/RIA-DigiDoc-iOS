// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import CommonsLib
import Foundation
import Testing

@testable import UtilsLib

struct DateOfBirthUtilTests {

    @Test(arguments: [
        ("38001085718", "08.01.1980"),
        ("60001019906", "01.01.2000"),
        ("50002290000", "29.02.2000"),
        ("38104010000", "01.04.1981")
    ])
    func parseDateOfBirth_returnsGregorianDate(personalCode: String, expectedDate: String) throws {
        let date = try DateOfBirthUtil.parseDateOfBirth(personalCode)

        #expect(DateUtil.getFormattedDateTime(date: date, isUTC: false).date == expectedDate)
    }

    @Test(arguments: ["39002310000", "39002290000", "39013010000", "39000000000"])
    func parseDateOfBirth_throwsWhenDateDoesNotExist(personalCode: String) {
        #expect(throws: PersonalCodeError.self) {
            try DateOfBirthUtil.parseDateOfBirth(personalCode)
        }
    }
}

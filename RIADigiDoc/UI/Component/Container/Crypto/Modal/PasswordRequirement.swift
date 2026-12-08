// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

enum PasswordRequirement: CaseIterable {
    case length
    case number
    case uppercase
    case lowercase

    static let minimumLength = 20
    static let maximumLength = 64

    var descriptionKey: String {
        switch self {
        case .length: "Crypto password length requirement"
        case .number: "Crypto password number requirement"
        case .uppercase: "Crypto password uppercase requirement"
        case .lowercase: "Crypto password lowercase requirement"
        }
    }

    var errorKey: String {
        switch self {
        case .length: "Crypto password error length"
        case .number: "Crypto password error number"
        case .uppercase: "Crypto password error uppercase"
        case .lowercase: "Crypto password error lowercase"
        }
    }

    func isMet(by password: String) -> Bool {
        switch self {
        case .length: (Self.minimumLength...Self.maximumLength).contains(password.count)
        case .number: password.contains(where: \.isNumber)
        case .uppercase: password.contains(where: \.isUppercase)
        case .lowercase: password.contains(where: \.isLowercase)
        }
    }
}

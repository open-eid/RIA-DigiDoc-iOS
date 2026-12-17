// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Foundation

enum AccessibilityLinkLabel {
    static func purpose(_ linkPurpose: String) -> String {
        linkPurpose.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ":")))
    }

    static func label(context: String? = nil, purpose linkPurpose: String?, url: String) -> String {
        ([context, linkPurpose].compactMap { $0 }.map(purpose) + [url])
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }
}

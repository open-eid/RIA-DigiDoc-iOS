// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Testing

struct AccessibilityLinkLabelTests {

    @Test
    func label_namesThePurposeBeforeTheFullUrl() {
        let label = AccessibilityLinkLabel.label(
            purpose: "VoiceOver (iOS, built in)",
            url: "https://support.apple.com/guide"
        )

        #expect(label == "VoiceOver (iOS, built in), https://support.apple.com/guide")
    }

    @Test
    func label_dropsTheTrailingColonAndSpaceOfThePurpose() {
        let label = AccessibilityLinkLabel.label(
            purpose: "More information can be found here: ",
            url: "https://www.id.ee/"
        )

        #expect(label == "More information can be found here, https://www.id.ee/")
    }

    @Test
    func label_putsTheSectionContextBeforeAShortPurpose() {
        let label = AccessibilityLinkLabel.label(
            context: "Tools to adjust screen colour and text size:",
            purpose: "iOS",
            url: "https://support.apple.com/guide"
        )

        #expect(label == "Tools to adjust screen colour and text size, iOS, https://support.apple.com/guide")
    }

    @Test(arguments: [nil, "", " : "] as [String?])
    func label_isTheUrlWhenThereIsNoPurpose(purpose: String?) {
        let label = AccessibilityLinkLabel.label(purpose: purpose, url: "https://www.id.ee/")

        #expect(label == "https://www.id.ee/")
    }
}

// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Testing

struct AccessibilityUtilTests {

    @Test
    func linkAccessibilityLabel_namesThePurposeAndHostInsteadOfTheUrl() {
        let label = AccessibilityUtil.linkAccessibilityLabel(
            name: "Help",
            urlString: "https://www.id.ee/en/id-help/"
        )

        #expect(label == "Help, www.id.ee")
    }

    @Test(arguments: ["", "www.id.ee/id-abikeskus/", "not a url"])
    func linkAccessibilityLabel_fallsBackToTheNameWhenTheUrlHasNoHost(urlString: String) {
        let label = AccessibilityUtil.linkAccessibilityLabel(name: "Help", urlString: urlString)

        #expect(label == "Help")
    }
}

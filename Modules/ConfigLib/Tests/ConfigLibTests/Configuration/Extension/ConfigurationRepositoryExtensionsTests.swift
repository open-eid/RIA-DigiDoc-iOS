// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import ConfigLibMocks
import Foundation
import Testing
import UtilsLib

@testable import ConfigLib

struct ConfigurationRepositoryExtensionsTests {
    private let repository = ConfigurationRepositoryProtocolMock()

    private func stubAllowedExtensions(_ allowedExtensions: [String]?) throws {
        let configuration = try TestConfigurationProvider.mockConfigurationProvider(
            allowedExtensions: allowedExtensions
        )
        repository.getConfigurationHandler = { configuration }
    }

    @Test(arguments: ["file.abc", "FILE.ABC", "my file.v1.abc", "õäöü.abc", "file.abc ", "file.abc\u{200E}"])
    func isFileOpeningAllowed_returnTrueWhenExtensionIsInConfiguration(fileName: String) async throws {
        try stubAllowedExtensions(["abc"])

        #expect(await repository.isFileOpeningAllowed(fileName: fileName))
    }

    @Test
    func isFileOpeningAllowed_ignoresCaseOfConfiguredExtension() async throws {
        try stubAllowedExtensions(["ABC"])

        #expect(await repository.isFileOpeningAllowed(fileName: "file.abc"))
    }

    @Test(arguments: ["file.pdf", "file.abc.exe", "file", "abc", "file.", ""])
    func isFileOpeningAllowed_returnFalseWhenExtensionIsNotInConfiguration(fileName: String) async throws {
        try stubAllowedExtensions(["abc"])

        #expect(await !repository.isFileOpeningAllowed(fileName: fileName))
    }

    @Test
    func isFileOpeningAllowed_usesExtensionOfSanitizedName() async throws {
        try stubAllowedExtensions(["abc"])
        let fileName = "x.abc/" + String(repeating: "A", count: 231) + ".exe/.."

        #expect((fileName.sanitized() as NSString).pathExtension == "exe")
        #expect(await !repository.isFileOpeningAllowed(fileName: fileName))
    }

    @Test(arguments: [
        "file.asice", "file.sce", "file.adoc", "file.bdoc", "file.ddoc", "file.edoc", "file.asics", "file.scs",
        "file.cdoc", "file.cdoc2", "FILE.SCE"
    ])
    func isFileOpeningAllowed_returnTrueForContainerNotInConfiguration(fileName: String) async throws {
        try stubAllowedExtensions([])

        #expect(await repository.isFileOpeningAllowed(fileName: fileName))
    }

    @Test
    func isFileOpeningAllowed_returnFalseWhenConfiguredListIsEmpty() async throws {
        try stubAllowedExtensions([])

        #expect(await !repository.isFileOpeningAllowed(fileName: "file.pdf"))
    }

    @Test
    func isFileOpeningAllowed_usesDefaultListWhenKeyIsMissing() async throws {
        try stubAllowedExtensions(nil)

        #expect(await repository.isFileOpeningAllowed(fileName: "file.pdf"))
        #expect(await !repository.isFileOpeningAllowed(fileName: "file.exe"))
    }

    @Test
    func isFileOpeningAllowed_usesDefaultListWhenConfigurationIsNotLoaded() async {
        repository.getConfigurationHandler = { nil }

        #expect(await repository.isFileOpeningAllowed(fileName: "file.pdf"))
        #expect(await !repository.isFileOpeningAllowed(fileName: "file.exe"))
    }
}

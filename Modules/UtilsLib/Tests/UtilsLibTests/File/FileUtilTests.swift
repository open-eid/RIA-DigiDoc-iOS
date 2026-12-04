// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Foundation
import Testing
import FactoryKit
import FactoryTesting
import ZIPFoundation
import CommonsLib
import CommonsTestShared
import CommonsLibMocks

@testable import UtilsLib

struct FileUtilTests {

    private let mockFileManager: FileManagerProtocolMock
    private let fileUtil: FileUtilProtocol

    init() async throws {
        self.mockFileManager = FileManagerProtocolMock()
        self.fileUtil = FileUtil(fileManager: mockFileManager)
    }

    @Test
    func getMimeTypeFromZipFile_returnCorrectMimeType() async throws {
        let asiceMimetype = CommonsLib.Constants.MimeType.Asice
        let zipFileURL = try TestContainerUtil.createMockContainer(
            with: ["mimetype": asiceMimetype],
            containerExtension: "zip")

        mockFileManager.createDirectoryHandler = { url, _, _ in
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }

        guard let sharedContainerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: Constants.Identifier.Group
        ) else {
            Issue.record("Expected a valid shared container URL")
            return
        }

        mockFileManager.temporaryDirectory = sharedContainerURL

        mockFileManager.containerURLHandler = { _ in sharedContainerURL }

        defer {
            try? FileManager.default.removeItem(at: zipFileURL)
            try? FileManager.default.removeItem(
                at: mockFileManager.temporaryDirectory.appending(path: "com.apple.dt.xctest.tool")
            )
        }

        let fileNameToFind = "mimetype"

        let fileFromZip = try #require(await fileUtil.getFileFromZipFile(
            from: zipFileURL,
            fileNameToFind: fileNameToFind
        ))

        let mimetypeContent = try String(contentsOf: fileFromZip, encoding: .utf8)
        let mimetype = mimetypeContent.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        #expect(asiceMimetype == mimetype)
    }

    @Test
    func getMimeTypeFromZipFile_returnNilWhenFileDoesNotExist() async throws {
        let zipFileURL = try TestContainerUtil.createMockContainer(
            with: [:],
            containerExtension: "zip")

        let fileNameToFind = "nonexistentfile.txt"

        let mimeType = try await fileUtil.getFileFromZipFile(
            from: zipFileURL,
            fileNameToFind: fileNameToFind
        )

        #expect(mimeType == nil)

        try FileManager.default.removeItem(at: zipFileURL)
    }

    @Test(arguments: [
        ("../../../escaped/mimetype", "mimetype"),
        ("/absolute/mimetype", "mimetype"),
        ("..\\..\\mimetype", "..\\..\\mimetype")
    ])
    func getFileFromZipFile_extractsUntrustedEntryPathDirectlyInsideTempDirectory(
        entryPath: String,
        expectedFileName: String
    ) async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        let zipFileURL = try TestContainerUtil.createMockContainer(
            with: [entryPath: "attacker"],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: zipFileURL) }
        let tempDirectory = try getTempDirectory()

        let extractedFile = try #require(await fileUtil.getFileFromZipFile(
            from: zipFileURL,
            fileNameToFind: "mimetype"
        ))

        #expect(extractedFile.resolvedPath == tempDirectory.appending(path: expectedFileName).resolvedPath)
        #expect(try String(contentsOf: extractedFile, encoding: .utf8) == "attacker")
        #expect(!FileManager.default.fileExists(atPath: baseDirectory.appending(path: "escaped").path))
    }

    @Test
    func getFileFromZipFile_doesNotOverwriteFileOutsideTempDirectory() async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        let tempDirectory = try getTempDirectory()
        let victimFile = baseDirectory.appending(path: "victim/mimetype")
        try FileManager.default.createDirectory(
            at: victimFile.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data("original".utf8).write(to: victimFile)
        let traversal = String(repeating: "../", count: traversalDepth(from: tempDirectory, to: baseDirectory))
        let zipFileURL = try TestContainerUtil.createMockContainer(
            with: ["\(traversal)victim/mimetype": "attacker"],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: zipFileURL) }

        let extractedFile = try #require(await fileUtil.getFileFromZipFile(
            from: zipFileURL,
            fileNameToFind: "mimetype"
        ))

        #expect(extractedFile.resolvedPath == tempDirectory.appending(path: "mimetype").resolvedPath)
        #expect(try String(contentsOf: victimFile, encoding: .utf8) == "original")
    }

    @Test
    func getFileFromZipFile_replacesDanglingSymlinkInTempDirectory() async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        let outsideTarget = baseDirectory.appending(path: "outside-target")
        let tempDirectory = try getTempDirectory()
        try FileManager.default.createSymbolicLink(
            at: tempDirectory.appending(path: "mimetype"),
            withDestinationURL: outsideTarget
        )
        let zipFileURL = try TestContainerUtil.createMockContainer(
            with: ["mimetype": "attacker"],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: zipFileURL) }

        let extractedFile = try #require(await fileUtil.getFileFromZipFile(
            from: zipFileURL,
            fileNameToFind: "mimetype"
        ))

        #expect(!FileManager.default.fileExists(atPath: outsideTarget.path))
        #expect(try isRegularFile(extractedFile))
        #expect(try String(contentsOf: extractedFile, encoding: .utf8) == "attacker")
    }

    @Test
    func getFileFromZipFile_doesNotWriteThroughSymlinkToExistingFileOutsideTempDirectory() async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        let outsideTarget = baseDirectory.appending(path: "outside-target")
        try Data("original".utf8).write(to: outsideTarget)
        let tempDirectory = try getTempDirectory()
        try FileManager.default.createSymbolicLink(
            at: tempDirectory.appending(path: "mimetype"),
            withDestinationURL: outsideTarget
        )
        let zipFileURL = try TestContainerUtil.createMockContainer(
            with: ["mimetype": "attacker"],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: zipFileURL) }

        let extractedFile = try #require(await fileUtil.getFileFromZipFile(
            from: zipFileURL,
            fileNameToFind: "mimetype"
        ))

        #expect(try String(contentsOf: outsideTarget, encoding: .utf8) == "original")
        #expect(try isRegularFile(extractedFile))
        #expect(try String(contentsOf: extractedFile, encoding: .utf8) == "attacker")
    }

    @Test
    func getFileFromZipFile_extractsNestedEntryByFileName() async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        let zipFileURL = try TestContainerUtil.createMockContainer(
            with: ["META-INF/signatures0.p7s": "signature"],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: zipFileURL) }
        let tempDirectory = try getTempDirectory()

        let extractedFile = try #require(await fileUtil.getFileFromZipFile(
            from: zipFileURL,
            fileNameToFind: "p7s"
        ))

        #expect(extractedFile.resolvedPath == tempDirectory.appending(path: "signatures0.p7s").resolvedPath)
        #expect(try String(contentsOf: extractedFile, encoding: .utf8) == "signature")
    }

    @Test(arguments: ["p7s/..", "p7s/."])
    func getFileFromZipFile_returnNilAndKeepsTempDirectoryWhenEntryHasNoUsableFileName(
        entryPath: String
    ) async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        let tempDirectory = try getTempDirectory()
        let sentinelFile = tempDirectory.appending(path: "sentinel")
        try Data("keep".utf8).write(to: sentinelFile)
        let zipFileURL = try TestContainerUtil.createMockContainer(
            with: [entryPath: "attacker"],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: zipFileURL) }

        let extractedFile = try await fileUtil.getFileFromZipFile(from: zipFileURL, fileNameToFind: "p7s")

        #expect(extractedFile == nil)
        #expect(try String(contentsOf: sentinelFile, encoding: .utf8) == "keep")
    }

    @Test(arguments: ["p7s/..\u{0}", "p7s/.\u{0}"])
    func getFileFromZipFile_keepsEntryWithTrailingNulByteInsideTempDirectory(entryPath: String) async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        let tempDirectory = try getTempDirectory()
        let sentinelFile = tempDirectory.appending(path: "sentinel")
        try Data("keep".utf8).write(to: sentinelFile)
        let zipFileURL = try TestContainerUtil.createMockContainer(
            with: [entryPath: "attacker"],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: zipFileURL) }

        let extractedFile = try await fileUtil.getFileFromZipFile(from: zipFileURL, fileNameToFind: "p7s")

        if let extractedFile {
            #expect(extractedFile.deletingLastPathComponent().resolvedPath == tempDirectory.resolvedPath)
        }
        #expect(try String(contentsOf: sentinelFile, encoding: .utf8) == "keep")
        let filesOutsideTempDirectory = try FileManager.default
            .contentsOfDirectory(atPath: baseDirectory.path(percentEncoded: false))
        #expect(filesOutsideTempDirectory == ["tmp"])
    }

    @Test
    func getFileFromZipFile_skipsEntryWithUnusableFileNameAndReturnsNextMatch() async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        let zipFileURL = try TestContainerUtil.createMockContainer(
            withOrderedEntries: [
                ("x/p7s/..", .file, Data("attacker".utf8)),
                ("META-INF/signature.p7s", .file, Data("signature".utf8))
            ],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: zipFileURL) }
        let tempDirectory = try getTempDirectory()

        let extractedFile = try #require(await fileUtil.getFileFromZipFile(
            from: zipFileURL,
            fileNameToFind: "p7s"
        ))

        #expect(extractedFile.resolvedPath == tempDirectory.appending(path: "signature.p7s").resolvedPath)
        #expect(try String(contentsOf: extractedFile, encoding: .utf8) == "signature")
    }

    @Test
    func getFileFromZipFile_replacesPreviouslyExtractedEntryWithSameName() async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        let firstZipURL = try TestContainerUtil.createMockContainer(
            with: ["mimetype": "first"],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: firstZipURL) }
        let secondZipURL = try TestContainerUtil.createMockContainer(
            with: ["mimetype": "second"],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: secondZipURL) }
        _ = try await fileUtil.getFileFromZipFile(from: firstZipURL, fileNameToFind: "mimetype")

        let extractedFile = try #require(await fileUtil.getFileFromZipFile(
            from: secondZipURL,
            fileNameToFind: "mimetype"
        ))

        #expect(try String(contentsOf: extractedFile, encoding: .utf8) == "second")
    }

    @Test
    func getFileFromZipFile_propagatesRemovalErrorOtherThanNoSuchFile() async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        mockFileManager.removeItemHandler = { _ in throw CocoaError(.fileWriteNoPermission) }
        let zipFileURL = try TestContainerUtil.createMockContainer(
            with: ["mimetype": "content"],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: zipFileURL) }

        await #expect(throws: CocoaError(.fileWriteNoPermission)) {
            try await fileUtil.getFileFromZipFile(from: zipFileURL, fileNameToFind: "mimetype")
        }
    }

    @Test
    func getFileFromZipFile_skipsDirectoryEntryAndReturnsMatchingFile() async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        let zipFileURL = try TestContainerUtil.createMockContainer(
            withOrderedEntries: [
                ("mimetype/", .directory, Data()),
                ("nested/mimetype", .file, Data("content".utf8))
            ],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: zipFileURL) }

        let extractedFile = try #require(await fileUtil.getFileFromZipFile(
            from: zipFileURL,
            fileNameToFind: "mimetype"
        ))

        #expect(extractedFile.lastPathComponent == "mimetype")
        #expect(try String(contentsOf: extractedFile, encoding: .utf8) == "content")
    }

    @Test
    func getFileFromZipFile_returnNilWhenOnlySymlinkEntryMatches() async throws {
        let baseDirectory = try useRealFileSystem()
        defer { try? FileManager.default.removeItem(at: baseDirectory) }
        let zipFileURL = try TestContainerUtil.createMockContainer(
            withOrderedEntries: [("mimetype", .symlink, Data("target".utf8))],
            containerExtension: "zip")
        defer { try? FileManager.default.removeItem(at: zipFileURL) }

        let extractedFile = try await fileUtil.getFileFromZipFile(from: zipFileURL, fileNameToFind: "mimetype")

        #expect(extractedFile == nil)
    }

    @Test
    func getValidPath_successWithAppContainerPath() async throws {
        let appContainerFileURL = URL(fileURLWithPath: "/var/mobile/Containers/Data/Application/mockFile.txt")

        let result = await fileUtil.getValidPath(url: appContainerFileURL)

        #expect(result == appContainerFileURL)
    }

    @Test
    func getValidPath_successWithMailUrl() async throws {
        let mailFileURL = URL(fileURLWithPath: "/var/mobile/Library/Mail")

        let result = await fileUtil.getValidPath(url: mailFileURL)

        #expect(result == mailFileURL)
    }

    @Test
    func getValidPath_returnNilWhenFileNotInDirectories() async throws {
        if !SystemUtil.isSimulator {
            let nonExistentFileURL = URL(fileURLWithPath: "someFolder")

            let result = await fileUtil.getValidPath(url: nonExistentFileURL)

            #expect(result == nil)
        }
    }

    @Test
    func getFileUrlFromAppGroup_returnNilWhenFileNotInAppGroup() async throws {
        let groupIdentifier = Constants.Identifier.Group
        let nonExistentFileURL = URL(fileURLWithPath: "/mock/nonExistent/path/file.txt")

        guard let sharedContainerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: groupIdentifier
        ) else {
            Issue.record("Expected a valid shared container URL")
            return
        }

        mockFileManager.containerURLHandler = { _ in sharedContainerURL }

        let result = fileUtil.getFileUrlFromAppGroup(nonExistentFileURL, appGroupIdentifier: groupIdentifier)

        #expect(result == nil)
    }

    @Test
    func isFileInsideMailFolder_successWithFileInsideMailSubfolder() async throws {
        let url = URL(fileURLWithPath: "/var/mobile/Library/Mail/Inbox/message.eml")
        let isFileInsideMailFolder = fileUtil.isFileInsideMailFolder(url)
        #expect(isFileInsideMailFolder)
    }

    @Test
    func isFileInsideMailFolder_successWithTrailingSlash() async throws {
        let url = URL(fileURLWithPath: "/var/mobile/Library/Mail/")
        let isFileInsideMailFolder = fileUtil.isFileInsideMailFolder(url)
        #expect(isFileInsideMailFolder)
    }

    @Test
    func isFileInsideMailFolder_returnFalseWhenFileOutsideMailFolder() async throws {
        let url = URL(fileURLWithPath: "/var/mobile/Library/OtherApp/file.txt")
        let isFileInsideMailFolder = fileUtil.isFileInsideMailFolder(url)
        #expect(!isFileInsideMailFolder)
    }

    @Test
    func getAllFileURLs_success() async throws {
        let folderURL = URL(fileURLWithPath: "/mock/folder")
        let expectedFiles = [
            URL(fileURLWithPath: "/mock/folder/file1.txt"),
            URL(fileURLWithPath: "/mock/folder/file2.txt")
        ]

        mockFileManager.contentsOfDirectoryAtHandler = { _, _, _ in expectedFiles }

        let result = fileUtil.getAllFileURLs(from: folderURL)

        #expect(result == expectedFiles)
    }

    @Test
    func getAllFileURLs_successWhenFolderIsEmpty() async throws {
        let folderURL = URL(fileURLWithPath: "/mock/empty")

        mockFileManager.contentsOfDirectoryAtHandler = { _, _, _ in [] }

        let result = fileUtil.getAllFileURLs(from: folderURL)

        #expect(result.isEmpty)
    }

    @Test
    func getAllFileURLs_returnEmptyArrayWhenUnableToGetContentsOfFolderDirectory() async throws {
        let folderURL = URL(fileURLWithPath: "/mock/error")

        mockFileManager.contentsOfDirectoryAtHandler = { _, _, _ in
            throw NSError(domain: "TestError", code: 1)
        }

        let result = fileUtil.getAllFileURLs(from: folderURL)

        #expect(result.isEmpty)
    }

    @Test
    func removeSharedFiles_success() async throws {
        let sharedFolderURL = URL(fileURLWithPath: "/mock/shared")
        let files = [
            sharedFolderURL.appending(path: "file1.txt"),
            sharedFolderURL.appending(path: "file2.txt")
        ]

        mockFileManager.contentsOfDirectoryAtHandler = { _, _, _ in files }
        mockFileManager.fileExistsAtPathHandler = { path, isDirectoryPtr in
            if path == sharedFolderURL.resolvedPath {
                isDirectoryPtr?.pointee = ObjCBool(true)
                return true
            }
            return false
        }

        try fileUtil.removeSharedFiles(url: sharedFolderURL)

        #expect(mockFileManager.removeItemArgValues == files)
    }

    @Test
    func removeSharedFiles_throwErrorWhenUnableToRemoveItem() async throws {
        let sharedFolderURL = URL(fileURLWithPath: "/mock/shared")
        let files = [
            sharedFolderURL.appending(path: "file1.txt"),
            sharedFolderURL.appending(path: "file2.txt")
        ]

        mockFileManager.contentsOfDirectoryAtHandler = { _, _, _ in files }
        mockFileManager.fileExistsAtPathHandler = { path, isDirectoryPtr in
            if path == sharedFolderURL.resolvedPath {
                isDirectoryPtr?.pointee = ObjCBool(true)
                return true
            }
            return false
        }

        mockFileManager.removeItemHandler = { _ in
            throw NSError(domain: "TestError", code: 1)
        }

        do {
            try fileUtil.removeSharedFiles(url: sharedFolderURL)
            Issue.record("Expected to throw an error")
            return
        } catch {
            #expect(true)
        }
    }

    @Test
    func removeSharedFiles_doesntRemoveAnythingWhenNoFilesInDirectory() async throws {
        let sharedFolderURL = URL(fileURLWithPath: "/mock/shared")

        mockFileManager.contentsOfDirectoryAtHandler = { _, _, _ in [] }

        try fileUtil.removeSharedFiles(url: sharedFolderURL)

        #expect(mockFileManager.removeItemCallCount == 0)
    }

    @Test
    func fileExists_returnTrueIfFileExists() async throws {
        let testDirectory = URL(fileURLWithPath: "/tmp")
        let testFile = testDirectory.appending(path: "testFile.asice")

        mockFileManager.fileExistsHandler = { _ in true }

        let containerFileExists = fileUtil.fileExists(fileLocation: testFile)
        #expect(containerFileExists)
    }

    @Test
    func fileExists_returnFalseIfFileDoesNotExist() async throws {
        let testDirectory = URL(fileURLWithPath: "/tmp")
        let nonExistentFile = testDirectory.appending(path: "nonExistent.asice")

        mockFileManager.fileExistsHandler = { _ in false }

        let containerFileExists = fileUtil.fileExists(fileLocation: nonExistentFile)
        #expect(!containerFileExists)
    }

    @Test
    func fileExists_returnFalseWithNilInput() async {
        let containerFileExists = fileUtil.fileExists(fileLocation: nil)
        #expect(!containerFileExists)
    }

    @Test
    func removeSavedFilesDirectory_successWhenDirectoryExists() async throws {
        let testDirectory = URL(fileURLWithPath: "/tmp")
        let savedFilesDirectory = testDirectory.appending(path: Constants.Folder.SavedFiles)

        mockFileManager.fileExistsHandler = { path in
            return path == savedFilesDirectory.resolvedPath
        }

        #expect(mockFileManager.fileExists(atPath: savedFilesDirectory.resolvedPath))

        fileUtil.removeSavedFilesDirectory(savedFilesDirectory: savedFilesDirectory)

        #expect(mockFileManager.removeItemCallCount == 1)
    }

    @Test
    func removeSavedFilesDirectory_doesNotThrowErrorWhenRemovingDirectoryAndItDoesntExist() async {
        let testDirectory = URL(fileURLWithPath: "/tmp")
        let nonExistentDirectory = testDirectory.appending(path: "NonExistentDir")

        #expect(throws: Never.self) {
            self.fileUtil.removeSavedFilesDirectory(savedFilesDirectory: nonExistentDirectory)
        }

        #expect(!mockFileManager.fileExists(atPath: nonExistentDirectory.resolvedPath))
    }

    @Test
    func removeCacheLogsDirectory_successWhenDirectoryExists() async throws {
        fileUtil.removeCacheLogsDirectory()

        #expect(mockFileManager.removeItemCallCount == 1)
    }

    @Test
    func removeCacheLogsDirectory_doesNotThrowWhenDirectoryCreationFails() async throws {
        mockFileManager.createDirectoryHandler = { _, _, _ in
            throw NSError(domain: "TestError", code: 1)
        }

        #expect(throws: Never.self) {
            fileUtil.removeCacheLogsDirectory()
        }

        #expect(mockFileManager.removeItemCallCount == 0)
    }

    @Test
    func removeCacheLogsDirectory_doesNotThrowErrorWhenRemovingDirectoryAndItDoesntExist() async throws {
        mockFileManager.removeItemHandler = { _ in
            throw NSError(domain: "TestError", code: 1)
        }

        #expect(throws: Never.self) {
            fileUtil.removeCacheLogsDirectory()
        }

        #expect(mockFileManager.removeItemCallCount == 1)
    }

    @Test
    func removeLibraryLogsDirectory_successWhenDirectoryExists() async throws {
        let testDirectory = URL(fileURLWithPath: "/tmp")
        fileUtil.removeLibraryLogsDirectory(directory: testDirectory)

        #expect(mockFileManager.removeItemCallCount == 1)
    }

    @Test
    func copyCoordinatedFile_returnsLocalCopyWithIdenticalContents() async throws {
        let realFileManager = FileManager.default
        let sandbox = realFileManager.temporaryDirectory.appending(path: UUID().uuidString)
        try realFileManager.createDirectory(at: sandbox, withIntermediateDirectories: true)
        defer { try? realFileManager.removeItem(at: sandbox) }

        let source = sandbox.appending(path: "notes.txt")
        let contents = Data("coordinated contents".utf8)
        try contents.write(to: source)

        mockFileManager.temporaryDirectory = sandbox
        mockFileManager.fileExistsHandler = { FileManager.default.fileExists(atPath: $0) }
        mockFileManager.createDirectoryHandler = { url, intermediates, attributes in
            try FileManager.default.createDirectory(
                at: url,
                withIntermediateDirectories: intermediates,
                attributes: attributes
            )
        }
        mockFileManager.copyItemHandler = { source, destination in
            try FileManager.default.copyItem(at: source, to: destination)
        }

        let concreteFileUtil = FileUtil(fileManager: mockFileManager)
        let copied = try concreteFileUtil.copyCoordinatedFile(from: source)

        #expect(copied != source)
        #expect(copied.lastPathComponent == "notes.txt")
        #expect(try Data(contentsOf: copied) == contents)
    }

    private func useRealFileSystem() throws -> URL {
        let baseDirectory = FileManager.default.temporaryDirectory
            .appending(path: "FileUtilTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)

        mockFileManager.temporaryDirectory = baseDirectory.appending(path: "tmp", directoryHint: .isDirectory)
        mockFileManager.createDirectoryHandler = { url, _, _ in
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        mockFileManager.fileExistsHandler = { FileManager.default.fileExists(atPath: $0) }
        mockFileManager.removeItemHandler = { try FileManager.default.removeItem(at: $0) }

        return baseDirectory
    }

    private func getTempDirectory() throws -> URL {
        try Directories.getTempDirectory(subfolder: CommonsLib.Constants.Folder.Temp, fileManager: mockFileManager)
    }

    private func traversalDepth(from directory: URL, to ancestor: URL) -> Int {
        directory.standardizedFileURL.pathComponents.count - ancestor.standardizedFileURL.pathComponents.count
    }

    private func isRegularFile(_ url: URL) throws -> Bool {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
        return attributes[.type] as? FileAttributeType == .typeRegular
    }
}

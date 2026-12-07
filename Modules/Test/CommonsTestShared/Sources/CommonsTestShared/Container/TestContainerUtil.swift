// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Foundation
import ZIPFoundation

public struct TestContainerUtil {

    public init() {}

    public static func createMockContainer(with files: [String: String], containerExtension: String) throws -> URL {
        let subfolder = "TestContainers"
        let tempDirectory = try TestFileUtil.getTemporaryDirectory(subfolder: subfolder)
        let uniqueZipName = "\(UUID().uuidString).\(containerExtension)"
        let zipURL = tempDirectory.appending(path: uniqueZipName)

        do {
            let archive = try Archive(url: zipURL, accessMode: .create)
            for (fileName, fileContent) in files {
                let fileData = fileContent.data(using: .utf8)
                guard let fileData else {
                    preconditionFailure("Unable to get file data")
                }
                try archive.addEntry(
                    with: fileName,
                    type: .file,
                    uncompressedSize: Int64(fileData.count),
                    compressionMethod: .deflate,
                    provider: { position, size -> Data in
                        let positionInt = Int(position)
                        let sizeInt = Int(size)
                        return fileData.subdata(in: positionInt..<positionInt + sizeInt)
                    }
                )
            }
        }

        return zipURL
    }

    public static func createMockContainer(
        withOrderedEntries entries: [(path: String, type: Entry.EntryType, data: Data)],
        containerExtension: String
    ) throws -> URL {
        let tempDirectory = try TestFileUtil.getTemporaryDirectory(subfolder: "TestContainers")
        let zipURL = tempDirectory.appending(path: "\(UUID().uuidString).\(containerExtension)")

        let archive = try Archive(url: zipURL, accessMode: .create)
        for entry in entries {
            try archive.addEntry(
                with: entry.path,
                type: entry.type,
                uncompressedSize: Int64(entry.data.count),
                provider: { position, size in
                    entry.data.subdata(in: Int(position)..<Int(position) + size)
                }
            )
        }

        return zipURL
    }
}

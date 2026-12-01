// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Foundation
import ZIPFoundation

public struct TestContainerUtil {

    public init() {}

    public static func createMockContainer(with files: [String: String], containerExtension: String) throws -> URL {
        try createMockContainer(withEntries: Array(files), containerExtension: containerExtension)
    }

    public static func createMockContainer(
        withEntries entries: [(key: String, value: String)],
        containerExtension: String
    ) throws -> URL {
        let subfolder = "TestContainers"
        let tempDirectory = try TestFileUtil.getTemporaryDirectory(subfolder: subfolder)
        let uniqueZipName = "\(UUID().uuidString).\(containerExtension)"
        let zipURL = tempDirectory.appending(path: uniqueZipName)

        do {
            let archive = try Archive(url: zipURL, accessMode: .create)
            for (fileName, fileContent) in entries {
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
}

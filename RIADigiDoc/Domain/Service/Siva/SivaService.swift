// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Foundation
import FactoryKit
import LibdigidocLibSwift
import CommonsLib
import UtilsLib

actor SivaService: SivaServiceProtocol {

    private let mimeTypeResolver: MimeTypeResolverProtocol
    private let fileManager: FileManagerProtocol
    private let containerUtil: ContainerUtilProtocol
    private let fileUtil: FileUtilProtocol

    init(
        mimeTypeResolver: MimeTypeResolverProtocol,
        fileManager: FileManagerProtocol,
        containerUtil: ContainerUtilProtocol,
        fileUtil: FileUtilProtocol
    ) {
        self.mimeTypeResolver = mimeTypeResolver
        self.fileManager = fileManager
        self.containerUtil = containerUtil
        self.fileUtil = fileUtil
    }

    func isSivaConfirmationNeeded(files: [URL]) async -> Bool {
        if files.count != 1 {
            return false
        }

        guard let file = files.first, !file.hasDuplicateZipEntries() else { return false }

        let mimetype = await mimeTypeResolver.mimeType(url: file).lowercased()

        let isCades = await file.isCades(fileUtil: fileUtil)
        let isXades = await file.isXades(fileUtil: fileUtil)

        if mimetype == Constants.MimeType.Asics {
            return await file.containsDdoc(fileUtil: fileUtil) || isCades
        }

        return Constants.MimeType.SivaContainers.contains(mimetype) && !isXades || (
            Constants.MimeType.Pdf == mimetype && file.isSignedPDF()
        ) || isCades
    }

    func isTimestampedContainer(signedContainer: SignedContainerProtocol) async -> Bool {
        let isOneDataFileInContainer = await signedContainer.getDataFiles().count == 1
        let isAsicsMimeType = await signedContainer.getContainerMimetype()
            .lowercased() == Constants.MimeType.Asics
        let isTimeStampTokenSignatureMethod = await signedContainer.getSignatures().first?.format == "TimeStampToken"

        return isOneDataFileInContainer &&
        isAsicsMimeType &&
        isTimeStampTokenSignatureMethod
    }

    func getTimestampedContainer(parentContainer: SignedContainerProtocol) async throws -> SignedContainerProtocol {
        guard let container = try await parentContainer.getNestedTimestampedContainer() else {
            throw DigiDocError.containerOpeningFailed(
                ErrorDetail(message: "Unable to open nested timestamped container")
            )
        }
        return container
    }
}

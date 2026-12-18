// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import CommonsLib
import Foundation
import UtilsLib

extension ConfigurationRepositoryProtocol {
    public func isFileOpeningAllowed(fileName: String) async -> Bool {
        let allowedExtensions = await getConfiguration()?.allowedExtensions
            ?? Constants.Configuration.DefaultAllowedExtensions
        let containerExtensions = Constants.Container.ContainerExtensions
            + Constants.Container.CryptoContainerExtensions
        let fileExtension = (fileName.sanitized() as NSString).pathExtension.lowercased()

        return (containerExtensions + allowedExtensions).contains { $0.lowercased() == fileExtension }
    }
}

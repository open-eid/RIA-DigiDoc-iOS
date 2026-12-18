// SPDX-FileCopyrightText: Estonian Information System Authority
// SPDX-License-Identifier: LGPL-2.1-or-later

import Foundation

public struct Constants {
    public struct Container {
        public static let DefaultName = "newFile"
        public static let ContainerExtensions = [
            Extension.Asice,
            Extension.Sce,
            Extension.Adoc,
            Extension.Bdoc,
            Extension.Ddoc,
            Extension.Edoc,
            Extension.Asics,
            Extension.Scs
        ]

        public static let CryptoContainerExtensions = [
            Extension.Cdoc,
            Extension.Cdoc2
        ]
    }

    public struct MimeType {
        public static let Asice = "application/vnd.etsi.asic-e+zip"  // Also .bdoc, .edoc, .sce
        public static let Asics = "application/vnd.etsi.asic-s+zip"  // Also .scs
        public static let Ddoc = "application/x-ddoc"
        public static let Cdoc = "application/x-cdoc"
        public static let Bdoc = "application/vnd.bdoc-1.0"
        public static let Adoc = "application/vnd.lt.archyvai.adoc-2008"
        public static let SignatureContainers = [Asice, Asics, Ddoc, Bdoc, Adoc]
        public static let SivaContainers = [Ddoc, Asics]
        public static let UnsignableContainers = [Adoc, Ddoc, Asics]
        public static let UnencryptableContainers = [Ddoc, Asics]

        public static let Pdf = "application/pdf"

        public static let Container = "application/octet-stream"
        public static let Default = "text/plain"
    }

    public struct Extension {
        public static let Pdf = "pdf"
        public static let Asice = "asice"
        public static let Asics = "asics"
        public static let Ddoc = "ddoc"
        public static let Sce = "sce"
        public static let Adoc = "adoc"
        public static let Bdoc = "bdoc"
        public static let Edoc = "edoc"

        public static let Cdoc = "cdoc"
        public static let Cdoc2 = "cdoc2"

        public static let Scs = "scs"
        public static let Default = Asice
        public static let DefaultCrypto = Cdoc

        public static let AsicsContainers = [Asics, Scs]
        public static let CryptoContainers = [Cdoc, Cdoc2]

        public static let UnsignableContainerExtensions = [Adoc, Ddoc] + AsicsContainers
        public static let UnencryptableContainerExtensions = [Ddoc] + AsicsContainers
    }

    public struct Identifier {
        public static let Group = "group.ee.ria.digidoc.ios"
        public static let GroupDownload = "group.ee.ria.digidoc.ios.download"
        public static let GroupLastOpenedAttribute = "group.ee.ria.digidoc.ios.lastOpened"
    }

    public struct Folder {
        public static let ContainerFolder = "Containers"
        public static let Temp = "tempfiles"
        public static let Shared = "shareddownloads"
        public static let SavedFiles = "savedfiles"
        public static let LDAPCerts = "LDAPCerts"
        public static let Logs = "logs"
        public static let SiVaCert = "sivacert"
        public static let TSACert = "tsacert"
        public static let EncryptionKeyTransferCert = "keytransfercert"
    }

    public struct File {
        public static let LibDigidocLog = "libdigidocpp.txt"
        public static let AppLog = "ria_digidoc.txt"
        public static let LDAPCertsPem = "ldapCerts.pem"
        public static let nfcCANKey = "canKey.txt"

        // iOS allows 255 characters in a file name, but app may add "(1)" and more to file names.
        public static let MaxNameBytes = 240
    }

    public struct FileBaseName {
        public static let SiVaCert = "siva_cert"
        public static let TSACert = "tsa_cert"
        public static let EncryptionKeyTransferCert = "key_transfer_cert"
    }

    public struct Configuration {
        public static let CachedConfigJson = "active-config.json"
        public static let CachedConfigEcc = "active-config.ecc"
        public static let CacheConfigFolder = "config"

        public static let DefaultConfigJson = "\(CacheConfigFolder)/default-config.json"
        public static let DefaultConfigEcPub = "\(CacheConfigFolder)/default-config.ecpub"
        public static let DefaultConfigEcc = "\(CacheConfigFolder)/default-config.ecc"
        public static let DefaultConfigurationPropertiesFileName =
            "\(CacheConfigFolder)/configuration"

        public static let DefaultAllowedExtensions = [
            "ddoc", "bdoc", "edoc", "adoc", "asice", "cdoc", "asics", "txt", "doc", "docx", "odt", "ods", "tex",
            "wks", "wps", "wpd", "rtf", "xlr", "xls", "xlsx", "pdf", "key", "odp", "pps", "ppt", "pptx", "png",
            "jpg", "jpeg", "bmp", "ai", "gif", "ico", "ps", "psd", "tif", "tiff", "csv", "cdoc2"
        ]

        public static let UpdateDatePropertyName = "configurationUpdateDate"
        public static let LastUpdateCheckDatePropertyName = "lastUpdateCheckDate"
        public static let VersionSerialPropertyName = "versionSerial"

        public static let TslFilesFolder = "tslFiles"

        public static let DefaultTimeout = 5.0
    }

    public struct MobileId {
        public static let DefaultCountryCode = "372"
        public static let DisplayTextFormat = "GSM-7"
    }

    public struct Validation {
        public static let MaximumPersonalCodeLength = 11
        public static let MaximumLatvianPersonalCodeLength = 12
        public static let MinimumPhoneNumberLength = 10
        public static let AllowedPhoneNumberCountryCodes = ["370", "372"]
        public static let CANNumberLength = 6
    }

    public struct Signing {
        public static let RelyingPartyName = "RIA DigiDoc"
        public static let RelyingPartyUUID = "00000000-0000-0000-0000-000000000000"
        public static let HashType = "SHA256"
        public static let Timeout = 120 // Seconds
        public static let DefaultTimeout = 5 // Seconds
        public static let MaxPollRetries = 3
    }

    public struct CryptoDefaultValues {
        public static let encryptionUseCdoc2: Bool = false
        public static let encryptionUseKeyTransfer: Bool = false
        public static let encryptionServerInfoUUID = "00000000-0000-0000-0000-000000000000"
        public static let encryptionServerInfoName = "Manual"
        public static let encryptionServerInfoFetchURL = "https://cdoc2-keyserver-get"
        public static let encryptionServerInfoPostURL = "https://cdoc2-keyserver-post"
    }

    public struct ProxyDefaultValues {
        public static let proxyInfoHost = ""
        public static let proxyInfoPort = 80
        public static let proxyInfoUsername = ""
        public static let proxyInfoPassword = ""
    }
}

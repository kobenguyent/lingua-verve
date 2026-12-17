import Foundation

/// Local-first PDF storage manager storing user-imported study PDFs inside
/// `~/Library/Application Support/LinguaVerve/materials/` (covered by Time Machine & iCloud Device Backup).
public struct LocalMaterialStorage: Sendable {
    public let materialsDirectory: URL
    public static let maxPDFSizeBytes: Int64 = 50 * 1024 * 1024 // 50 MB safety cap

    public enum StorageError: LocalizedError, Equatable {
        case unsupportedFileType
        case fileTooLarge(maxMB: Int)
        case invalidFileName

        public var errorDescription: String? {
            switch self {
            case .unsupportedFileType:
                return "Only .pdf files can be imported into your local library."
            case .fileTooLarge(let maxMB):
                return "PDF exceeds the \(maxMB) MB local library limit."
            case .invalidFileName:
                return "Invalid local material filename."
            }
        }
    }

    public init(materialsDirectory: URL? = nil) {
        self.materialsDirectory = materialsDirectory ?? Self.defaultMaterialsDirectory()
    }

    public static func defaultMaterialsDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base
            .appendingPathComponent("LinguaVerve", isDirectory: true)
            .appendingPathComponent("materials", isDirectory: true)
    }

    /// Safely imports a local `.pdf` into the materials directory and returns its unique stored filename.
    public func importPDF(from sourceURL: URL) throws -> String {
        let didAccess = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        guard sourceURL.pathExtension.lowercased() == "pdf" else {
            throw StorageError.unsupportedFileType
        }

        let fm = FileManager.default
        let attrs = try fm.attributesOfItem(atPath: sourceURL.path)
        if let size = (attrs[.size] as? NSNumber)?.int64Value, size > Self.maxPDFSizeBytes {
            throw StorageError.fileTooLarge(maxMB: Int(Self.maxPDFSizeBytes / (1024 * 1024)))
        }

        if !fm.fileExists(atPath: materialsDirectory.path) {
            try fm.createDirectory(at: materialsDirectory, withIntermediateDirectories: true)
        }

        let cleanStem = sourceURL.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: #"[^A-Za-z0-9._ -]"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let prefix = String(UUID().uuidString.prefix(8)).lowercased()
        let finalName = "\(prefix)-\(cleanStem.isEmpty ? "material" : cleanStem).pdf"
        let destURL = materialsDirectory.appendingPathComponent(finalName, isDirectory: false)

        if fm.fileExists(atPath: destURL.path) {
            try fm.removeItem(at: destURL)
        }
        try fm.copyItem(at: sourceURL, to: destURL)
        return finalName
    }

    /// Resolves a stored single-segment filename to its safe URL inside `materialsDirectory`.
    public func fileURL(for storedFileName: String) -> URL? {
        let trimmed = storedFileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.contains("/"),
              !trimmed.contains("\\"),
              !trimmed.contains("..") else {
            return nil
        }
        let url = materialsDirectory.appendingPathComponent(trimmed, isDirectory: false)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// Deletes a stored local PDF file when the user removes a custom material.
    public func removePDF(named storedFileName: String) {
        guard let url = fileURL(for: storedFileName) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

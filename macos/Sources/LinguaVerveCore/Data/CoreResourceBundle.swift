import Foundation

/// Safe, crash-free resource locator for `LinguaVerveCore` bundled assets (`curriculum.json`,
/// `play-variations.json`, etc.).
///
/// SwiftPM's auto-generated `Bundle.module` for `swift build` binaries searches only
/// `Bundle.main.bundleURL` (the `.app` root instead of `Contents/Resources/`) and the
/// compile-time `.build/...` path, then calls `Swift.fatalError(...)` (`EXC_BREAKPOINT`).
/// Resolving via `CoreResourceBundle` works consistently across standalone macOS `.app`
/// packages, Xcode macOS/iOS/iPadOS apps, `swift run`, `swift test`, and SwiftUI Previews
/// without ever terminating the process.
public enum CoreResourceBundle {
    public static let bundleName = "LinguaVerve_LinguaVerveCore"

    private final class BundleFinder {}

    /// Safely resolves `LinguaVerve_LinguaVerveCore.bundle` without touching `Bundle.module`.
    public static func resolveBundle(
        mainBundle: Bundle = .main,
        anchorBundle: Bundle? = nil,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        searchLoadedBundles: Bool = true
    ) -> Bundle? {
        let finderBundle = anchorBundle ?? Bundle(for: BundleFinder.self)
        var candidateDirs: [URL] = []

        if let override = environment["PACKAGE_RESOURCE_BUNDLE_PATH"]
            ?? environment["PACKAGE_RESOURCE_BUNDLE_URL"],
           !override.isEmpty {
            let overrideURL = URL(fileURLWithPath: override)
            if overrideURL.pathExtension == "bundle", let direct = Bundle(url: overrideURL) {
                return direct
            }
            candidateDirs.append(overrideURL)
        }

        // 1. Standard macOS/iOS app Contents/Resources and framework/test bundle Resources
        if let mainResourceURL = mainBundle.resourceURL {
            candidateDirs.append(mainResourceURL)
        }
        if let finderResourceURL = finderBundle.resourceURL {
            candidateDirs.append(finderResourceURL)
        }

        // 2. Bundle root directories (CLI executables, `swift run`, flat iOS app bundles)
        candidateDirs.append(mainBundle.bundleURL)
        candidateDirs.append(finderBundle.bundleURL)

        // 3. Sibling directories next to test bundles / executables (`swift test`, Xcode Previews)
        candidateDirs.append(finderBundle.bundleURL.deletingLastPathComponent())
        candidateDirs.append(mainBundle.bundleURL.deletingLastPathComponent())
        if let execDir = mainBundle.executableURL?.deletingLastPathComponent() {
            candidateDirs.append(execDir)
            candidateDirs.append(execDir.deletingLastPathComponent().appendingPathComponent("Resources"))
        }

        var seenPaths = Set<String>()
        for dir in candidateDirs {
            let bundleURL = dir.appendingPathComponent("\(bundleName).bundle")
            let standardized = bundleURL.standardizedFileURL.path
            guard seenPaths.insert(standardized).inserted else { continue }
            if let found = Bundle(url: bundleURL) {
                return found
            }
        }

        if searchLoadedBundles {
            for loaded in Bundle.allBundles + Bundle.allFrameworks {
                if loaded.bundleURL.lastPathComponent == "\(bundleName).bundle" {
                    return loaded
                }
                if let nested = loaded.resourceURL?.appendingPathComponent("\(bundleName).bundle"),
                   let found = Bundle(url: nested) {
                    return found
                }
            }
        }

        return nil
    }

    /// Safely resolves a bundled resource URL without ever invoking `Bundle.module`.
    ///
    /// When `preferredBundle` is provided, lookup stays scoped strictly to `preferredBundle`
    /// (plus any nested `LinguaVerve_LinguaVerveCore.bundle` inside it) so callers and tests
    /// get deterministic isolation.
    public static func url(
        forResource name: String,
        withExtension ext: String?,
        preferredBundle: Bundle? = nil,
        mainBundle: Bundle = .main,
        anchorBundle: Bundle? = nil,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL? {
        let fileName: String = {
            guard let ext, !ext.isEmpty else { return name }
            return "\(name).\(ext)"
        }()

        if let preferredBundle {
            if let directURL = preferredBundle.url(forResource: name, withExtension: ext) {
                return directURL
            }
            let nestedBundles = [
                preferredBundle.resourceURL?.appendingPathComponent("\(bundleName).bundle"),
                preferredBundle.bundleURL.appendingPathComponent("\(bundleName).bundle")
            ].compactMap { $0 }
            for nestedURL in nestedBundles {
                if let nested = Bundle(url: nestedURL),
                   let url = nested.url(forResource: name, withExtension: ext) {
                    return url
                }
                let rawFile = nestedURL.appendingPathComponent(fileName)
                if FileManager.default.fileExists(atPath: rawFile.path) {
                    return rawFile
                }
            }
            return nil
        }

        if let mainURL = mainBundle.url(forResource: name, withExtension: ext) {
            return mainURL
        }

        if let resourceBundle = resolveBundle(
            mainBundle: mainBundle,
            anchorBundle: anchorBundle,
            environment: environment,
            searchLoadedBundles: true
        ), let url = resourceBundle.url(forResource: name, withExtension: ext) {
            return url
        }

        let finderBundle = anchorBundle ?? Bundle(for: BundleFinder.self)
        let directCandidates = [
            mainBundle.resourceURL?.appendingPathComponent("\(bundleName).bundle/\(fileName)"),
            mainBundle.resourceURL?.appendingPathComponent(fileName),
            finderBundle.resourceURL?.appendingPathComponent("\(bundleName).bundle/\(fileName)"),
            finderBundle.bundleURL.deletingLastPathComponent().appendingPathComponent("\(bundleName).bundle/\(fileName)")
        ]
        for candidate in directCandidates.compactMap({ $0 }) {
            if FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
        }

        return nil
    }

    /// Safely resolves a bundled collector medallion PNG inside `Resources/Avatars/` without touching `Bundle.module`.
    public static func avatarImageURL(
        named name: String,
        withExtension ext: String = "png",
        preferredBundle: Bundle? = nil,
        mainBundle: Bundle = .main,
        anchorBundle: Bundle? = nil,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL? {
        let subPath = "Avatars/\(name).\(ext)"
        if let preferredBundle {
            if let direct = preferredBundle.url(forResource: name, withExtension: ext, subdirectory: "Avatars") {
                return direct
            }
            if let flat = preferredBundle.url(forResource: name, withExtension: ext) {
                return flat
            }
            return nil
        }

        if let mainSub = mainBundle.url(forResource: name, withExtension: ext, subdirectory: "Avatars") {
            return mainSub
        }

        if let resourceBundle = resolveBundle(
            mainBundle: mainBundle,
            anchorBundle: anchorBundle,
            environment: environment,
            searchLoadedBundles: true
        ) {
            if let sub = resourceBundle.url(forResource: name, withExtension: ext, subdirectory: "Avatars") {
                return sub
            }
            if let flat = resourceBundle.url(forResource: name, withExtension: ext) {
                return flat
            }
            let directInBundle = resourceBundle.bundleURL.appendingPathComponent(subPath)
            if FileManager.default.fileExists(atPath: directInBundle.path) {
                return directInBundle
            }
        }

        let finderBundle = anchorBundle ?? Bundle(for: BundleFinder.self)
        let candidates = [
            mainBundle.resourceURL?.appendingPathComponent("\(bundleName).bundle/\(subPath)"),
            mainBundle.resourceURL?.appendingPathComponent(subPath),
            finderBundle.resourceURL?.appendingPathComponent("\(bundleName).bundle/\(subPath)"),
            finderBundle.bundleURL.deletingLastPathComponent().appendingPathComponent("\(bundleName).bundle/\(subPath)")
        ]
        for candidate in candidates.compactMap({ $0 }) {
            if FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }
}

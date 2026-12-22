import Foundation
import Observation

#if os(macOS)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

@Observable
public final class CurriculumStore {
    public private(set) var bundle: CurriculumBundle

    // Active Workspace & Shared Navigation Context (MacBook, iPad, iPhone)
    public var activeWorkspace: WorkspaceSection = .courses
    public var courseWorkspaceMode: CourseWorkspaceMode = .playPath
    public var courseLanguageId: String = "german"
    public var courseLevel: CEFRLevel = .A1
    public var activeLessonModuleId: String? = nil
    public var examTargetLevel: CEFRLevel = .B1
    public var aiCoachLevel: CEFRLevel = .B1
    public var aiCoachSkill: SkillType = .speaking
    public var aiCoachSeedPrompt: String = ""

    // Field Manual Filters
    public var activeLanguageId: String = "all"
    public var activeLevel: String = "ALL"
    public var selectedCategory: String = "all"
    public var searchQuery: String = ""
    public var viewMode: ViewModeFilter = .all
    public var selectedTipId: String?

    // Persistent User Progress (Field Manual + Full Intensive Academy)
    public private(set) var bookmarkedIds: Set<String>
    public private(set) var masteredIds: Set<String>
    public private(set) var learnerState: LearnerProgressState
    public private(set) var generatedExams: [MockExam] = []
    public var aiConfig: AIProviderConfig

    // Active Learning Hours Telemetry (Local-First, Monotonic Clock + 3m Idle Guard)
    public private(set) var liveStudySessionSeconds: Int = 0
    public private(set) var activeStudyActivityKind: StudyActivityKind? = nil

    private struct ActiveStudySessionState {
        let token: UUID
        let sessionId: String
        let activityKind: StudyActivityKind
        let languageId: String
        let cefrLevel: CEFRLevel?
        let startedAt: Date
        let startedUptime: TimeInterval
        var accumulatedSeconds: Double
        var lastFlushedSeconds: Int
        var lastTickUptime: TimeInterval
        var lastInteractionUptime: TimeInterval
        var isPaused: Bool
        var accuracyPercent: Int?
        var xpEarned: Int
    }

    @ObservationIgnored private var activeStudySession: ActiveStudySessionState? = nil
    public static let learningSessionIdleTimeoutSeconds: TimeInterval = 180
    public static let minimumPersistedSessionSeconds: Int = 15

    // Overall App Typography Scale (0.85x – 1.60x, persisted across launches)
    public static let fontScalePresets: [(label: String, scale: Double)] = [
        ("Compact", 0.90),
        ("Default", 1.00),
        ("Comfortable", 1.15),
        ("Large", 1.30),
        ("Extra Large", 1.45),
        ("Jumbo", 1.60)
    ]
    public static let minFontScale: Double = 0.85
    public static let maxFontScale: Double = 1.60
    public var fontScale: Double = 1.0 {
        didSet {
            let clamped = Self.clampFontScale(fontScale)
            if abs(clamped - fontScale) > 0.001 {
                fontScale = clamped
                return
            }
            defaults.set(clamped, forKey: fontScaleKey)
        }
    }

    // Software Update State (GitHub Releases — MacBook / iPad / iPhone)
    public let currentAppVersion: String
    public var autoCheckForUpdates: Bool {
        didSet {
            defaults.set(autoCheckForUpdates, forKey: autoUpdateKey)
        }
    }
    public var autoInstallAfterDownload: Bool {
        didSet {
            defaults.set(autoInstallAfterDownload, forKey: autoInstallKey)
        }
    }
    public var isCheckingForUpdates: Bool = false
    public var availableUpdate: AvailableAppUpdate?
    public var latestKnownVersion: String?
    public var latestReleaseName: String?
    public var latestReleaseNotes: String?
    public var latestReleaseURL: String?
    public var latestReleaseAsset: GitHubReleaseAsset?
    public var latestChecksumsAsset: GitHubReleaseAsset?
    public var lastUpdateCheckDate: Date?
    public var updateCheckError: String?
    public var isUpdateSheetPresented: Bool = false
    public var isUpdateBannerDismissed: Bool = false
    public var updateDownloadState: UpdateDownloadState = .idle

    // Live Cloudflare D1 Cloud Sync & Real-Player League State
    public var cloudSyncStatus: CloudSyncStatus = .idle
    public var pendingCollectorUnlock: CollectorUnlockEvent? = nil
    public var cloudLeagueStandings: [LeagueStandingRow] = []
    public var isUsingCloudLeague: Bool = false
    @ObservationIgnored private var pendingLessonAttempts: [CloudLessonAttemptPayload] = []
    @ObservationIgnored private var pendingExamAttempts: [CloudExamAttemptPayload] = []
    @ObservationIgnored private var pendingSyncTask: Task<Void, Never>?
    @ObservationIgnored private var isCloudSyncInFlight: Bool = false
    @ObservationIgnored private var needsFollowUpCloudSync: Bool = false

    private var cachedReleaseETag: String?
    private let updateService: any UpdateServiceProtocol
    private let terminateAppHandler: @MainActor () -> Void
    private let terminationDelayMs: UInt64
    private let defaults: UserDefaults
    public let backupManager: LocalBackupManager
    public let materialStorage: LocalMaterialStorage
    public let playAICache: LocalPlayAICache
    public let aiPlayService: AIPlayContentService
    public let newsStoriesCache: LocalNewsStoriesCache
    public let newsStoriesService: NewsStoriesService
    public private(set) var newsStoriesSnapshot: NewsStoriesCacheSnapshot
    @ObservationIgnored private var playTopicsCache: [String: [PlayTopicUnit]] = [:]
    @ObservationIgnored private var inFlightPlayPrefetches: Set<String> = []
    @ObservationIgnored private let persistSynchronously: Bool
    @ObservationIgnored private let persistQueue = DispatchQueue(label: "com.linguaverve.store.persistence", qos: .utility)
    @ObservationIgnored private var pendingPersistWorkItem: DispatchWorkItem?
    @ObservationIgnored private var pendingPersistSnapshot: LearnerProgressState?

    // Pre-indexed O(1) lookup tables (rebuilt when bundle or learnerState changes)
    @ObservationIgnored private var coursesByLanguage: [String: [IntensiveCourse]] = [:]
    @ObservationIgnored private var courseByKey: [String: IntensiveCourse] = [:]
    @ObservationIgnored private var examReferencesById: [String: OfficialExamReference] = [:]
    @ObservationIgnored private var examReferencesByLanguage: [String: [OfficialExamReference]] = [:]
    @ObservationIgnored private var completedModuleIdSet: Set<String> = []
    @ObservationIgnored private var enrolledCourseIdSet: Set<String> = []
    private static let gregorianCalendar = Calendar(identifier: .gregorian)
    private let bookmarksKey = "linguaverve.macos.bookmarks"
    private let masteredKey = "linguaverve.macos.mastered"
    private let autoUpdateKey = "linguaverve.macos.autoCheckForUpdates"
    private let autoInstallKey = "linguaverve.macos.autoInstallAfterDownload"
    private let learnerStateKey = "linguaverve.apple.learnerState.v1"
    private let aiConfigKey = "linguaverve.apple.aiConfig.v1"
    private let generatedExamsKey = "linguaverve.apple.generatedExams.v1"
    private let fontScaleKey = "linguaverve.apple.fontScale.v1"

    public init(
        bundle: CurriculumBundle? = nil,
        defaults: UserDefaults = .standard,
        updateService: any UpdateServiceProtocol = UpdateService(),
        currentAppVersion: String = SemanticVersion.currentAppVersion(),
        terminationDelayMs: UInt64 = 250,
        persistSynchronously: Bool? = nil,
        backupDirectory: URL? = nil,
        terminateAppHandler: (@MainActor () -> Void)? = nil
    ) {
        self.defaults = defaults
        let isStandardDefaults = (defaults === UserDefaults.standard)
        let resolvedBackupDir = backupDirectory ?? (
            isStandardDefaults
                ? LocalBackupManager.defaultBackupDirectory()
                : FileManager.default.temporaryDirectory
                    .appendingPathComponent("linguaverve-test-backups-\(UUID().uuidString)", isDirectory: true)
        )
        self.backupManager = LocalBackupManager(backupDirectory: resolvedBackupDir)
        let resolvedMaterialsDir = isStandardDefaults
            ? LocalMaterialStorage.defaultMaterialsDirectory()
            : resolvedBackupDir.appendingPathComponent("materials", isDirectory: true)
        self.materialStorage = LocalMaterialStorage(materialsDirectory: resolvedMaterialsDir)
        let resolvedPlayCacheDir = isStandardDefaults
            ? LocalPlayAICache.defaultCacheDirectory()
            : resolvedBackupDir.appendingPathComponent("play-ai-cache", isDirectory: true)
        self.playAICache = LocalPlayAICache(directory: resolvedPlayCacheDir)
        self.aiPlayService = AIPlayContentService()
        let resolvedNewsCacheDir = isStandardDefaults
            ? LocalNewsStoriesCache.defaultCacheDirectory()
            : resolvedBackupDir.appendingPathComponent("news-stories-cache", isDirectory: true)
        let newsCache = LocalNewsStoriesCache(directory: resolvedNewsCacheDir)
        self.newsStoriesCache = newsCache
        self.newsStoriesService = NewsStoriesService()
        self.newsStoriesSnapshot = newsCache.loadSnapshot()
        self.persistSynchronously = persistSynchronously ?? !isStandardDefaults
        self.updateService = updateService
        self.currentAppVersion = SemanticVersion.normalize(currentAppVersion)
        self.terminationDelayMs = terminationDelayMs
        self.terminateAppHandler = terminateAppHandler ?? {
            #if os(macOS)
            Self.terminateMacOSAppCleanly(forceExitAfterSeconds: 1.0)
            #endif
        }
        if defaults.object(forKey: autoUpdateKey) == nil {
            self.autoCheckForUpdates = true
        } else {
            self.autoCheckForUpdates = defaults.bool(forKey: autoUpdateKey)
        }
        if defaults.object(forKey: autoInstallKey) == nil {
            self.autoInstallAfterDownload = true
        } else {
            self.autoInstallAfterDownload = defaults.bool(forKey: autoInstallKey)
        }
        let loaded = bundle ?? Self.loadDefaultBundle()
        self.bundle = loaded
        self.bookmarkedIds = Set(defaults.stringArray(forKey: bookmarksKey) ?? [])
        self.masteredIds = Set(defaults.stringArray(forKey: masteredKey) ?? [])
        self.selectedTipId = loaded.tips.first?.id

        if let data = defaults.data(forKey: learnerStateKey),
           let decoded = try? JSONDecoder().decode(LearnerProgressState.self, from: data) {
            self.learnerState = decoded
        } else {
            self.learnerState = LearnerProgressState()
        }

        if defaults.object(forKey: fontScaleKey) != nil {
            self.fontScale = Self.clampFontScale(defaults.double(forKey: fontScaleKey))
        } else {
            self.fontScale = 1.0
        }

        if let genData = defaults.data(forKey: generatedExamsKey),
           let decodedGen = try? JSONDecoder().decode([MockExam].self, from: genData) {
            self.generatedExams = decodedGen.map { exam in
                let fallback = loaded.mockExams.first { $0.languageId == exam.languageId && $0.level == exam.level }
                return AIExamGeneratorService.repairExamClozeParts(exam, fallbackBase: fallback)
            }
        } else {
            self.generatedExams = []
        }

        if let aiData = defaults.data(forKey: aiConfigKey),
           let decodedAI = try? JSONDecoder().decode(AIProviderConfig.self, from: aiData) {
            self.aiConfig = decodedAI
        } else if LiveAppleFoundationModelBackend().availability().isAvailable {
            self.aiConfig = AIProviderConfig(provider: .appleFoundation, enabled: true)
        } else {
            self.aiConfig = AIProviderConfig(provider: .appleFoundation, enabled: false)
        }

        rebuildBundleIndices()
        rebuildLearnerIndices()
    }

    public static func loadDefaultBundle() -> CurriculumBundle {
        if let url = CoreResourceBundle.url(forResource: "curriculum", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(CurriculumBundle.self, from: data) {
            return decoded
        }
        return CurriculumBundle(
            generatedAt: "",
            version: "2.0.0",
            languages: [],
            levels: [],
            tips: [],
            falseFriends: [],
            diagnosticQuestions: []
        )
    }

    // MARK: - Persistence & Index Helpers

    private static func courseIndexKey(languageId: String, level: CEFRLevel) -> String {
        "\(languageId)::\(level.rawValue)"
    }

    private func rebuildBundleIndices() {
        var byLang: [String: [IntensiveCourse]] = [:]
        var byKey: [String: IntensiveCourse] = [:]
        for course in bundle.intensiveCourses {
            byLang[course.languageId, default: []].append(course)
            byKey[Self.courseIndexKey(languageId: course.languageId, level: course.level)] = course
        }
        self.coursesByLanguage = byLang
        self.courseByKey = byKey

        var refsById: [String: OfficialExamReference] = [:]
        var refsByLang: [String: [OfficialExamReference]] = [:]
        for ref in bundle.examReferences {
            refsById[ref.id] = ref
            refsByLang[ref.languageId, default: []].append(ref)
        }
        self.examReferencesById = refsById
        self.examReferencesByLanguage = refsByLang
    }

    private func rebuildLearnerIndices() {
        completedModuleIdSet = Set(learnerState.completedModuleIds)
        enrolledCourseIdSet = Set(learnerState.enrolledCourseIds)
    }

    private func persistEncoded<T: Encodable & Sendable>(_ value: T, forKey key: String) {
        let storage = defaults
        if persistSynchronously {
            if let encoded = try? JSONEncoder().encode(value) {
                storage.set(encoded, forKey: key)
            }
        } else {
            persistQueue.async {
                if let encoded = try? JSONEncoder().encode(value) {
                    storage.set(encoded, forKey: key)
                }
            }
        }
    }

    /// Blocks until any queued or debounced background persistence writes finish flushing to UserDefaults.
    public func flushPersistence() {
        if let pending = pendingPersistWorkItem {
            pending.cancel()
            pendingPersistWorkItem = nil
            if let snapshot = pendingPersistSnapshot {
                pendingPersistSnapshot = nil
                let storage = defaults
                let key = learnerStateKey
                persistQueue.sync {
                    if let encoded = try? JSONEncoder().encode(snapshot) {
                        storage.set(encoded, forKey: key)
                    }
                }
                return
            }
        }
        persistQueue.sync {}
    }

    private func persistLearnerState(writeLocalBackup: Bool = true, debounced: Bool = false) {
        let snapshot = learnerState
        let storage = defaults
        let key = learnerStateKey
        let manager = backupManager
        if persistSynchronously {
            if let encoded = try? JSONEncoder().encode(snapshot) {
                storage.set(encoded, forKey: key)
            }
            if writeLocalBackup {
                try? manager.writeSnapshot(snapshot)
            }
        } else if debounced && !writeLocalBackup {
            pendingPersistWorkItem?.cancel()
            pendingPersistSnapshot = snapshot
            let work = DispatchWorkItem { [weak self] in
                if let encoded = try? JSONEncoder().encode(snapshot) {
                    storage.set(encoded, forKey: key)
                }
                DispatchQueue.main.async {
                    if self?.pendingPersistSnapshot == snapshot {
                        self?.pendingPersistSnapshot = nil
                    }
                }
            }
            pendingPersistWorkItem = work
            persistQueue.asyncAfter(deadline: .now() + 0.14, execute: work)
        } else {
            pendingPersistWorkItem?.cancel()
            pendingPersistWorkItem = nil
            pendingPersistSnapshot = nil
            persistQueue.async {
                if let encoded = try? JSONEncoder().encode(snapshot) {
                    storage.set(encoded, forKey: key)
                }
                if writeLocalBackup {
                    try? manager.writeSnapshot(snapshot)
                }
            }
        }
    }

    public func saveAIConfig(_ nextConfig: AIProviderConfig) {
        self.aiConfig = nextConfig
        persistEncoded(nextConfig, forKey: aiConfigKey)
    }

    // MARK: - Overall App Font Size Controls

    public static func clampFontScale(_ value: Double) -> Double {
        let clamped = max(minFontScale, min(maxFontScale, value))
        return (clamped * 20.0).rounded() / 20.0 // clean 5% steps
    }

    public var fontScalePercent: Int {
        Int((fontScale * 100.0).rounded())
    }

    public func setFontScale(_ scale: Double) {
        fontScale = Self.clampFontScale(scale)
    }

    public func increaseFontScale() {
        setFontScale(fontScale + 0.10)
    }

    public func decreaseFontScale() {
        setFontScale(fontScale - 0.10)
    }

    public func resetFontScale() {
        setFontScale(1.0)
    }

    private static func todayKey(from date: Date = Date()) -> String {
        let comps = gregorianCalendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            comps.year ?? 1970,
            comps.month ?? 1,
            comps.day ?? 1
        )
    }

    private func touchStudyDay(date: Date = Date()) {
        let key = Self.todayKey(from: date)
        if !learnerState.studyDays.contains(key) {
            learnerState.studyDays.append(key)
            learnerState.studyDays.sort()
        }
    }

    private func appendActivity(_ entry: StudyActivityEntry) {
        learnerState.activityLog.insert(entry, at: 0)
        if learnerState.activityLog.count > 100 {
            learnerState.activityLog = Array(learnerState.activityLog.prefix(100))
        }
    }

    // MARK: - Intensive Courses & Exam References

    public func courses(for languageId: String) -> [IntensiveCourse] {
        let target = LearningLanguage.normalize(languageId)
        return coursesByLanguage[target] ?? []
    }

    public func course(for languageId: String, level: CEFRLevel) -> IntensiveCourse? {
        let target = LearningLanguage.normalize(languageId)
        return courseByKey[Self.courseIndexKey(languageId: target, level: level)]
    }

    public func examReferences(for course: IntensiveCourse, showAllForLanguage: Bool = false) -> [OfficialExamReference] {
        if showAllForLanguage {
            return examReferencesByLanguage[course.languageId] ?? []
        }
        return course.referenceIds.compactMap { examReferencesById[$0] }
    }

    public func isModuleCompleted(_ moduleId: String) -> Bool {
        completedModuleIdSet.contains(moduleId)
    }

    public func isCourseEnrolled(_ courseId: String) -> Bool {
        enrolledCourseIdSet.contains(courseId)
    }

    @discardableResult
    public func toggleModuleComplete(_ module: CourseModule, languageId: String, level: CEFRLevel) -> Bool {
        if completedModuleIdSet.contains(module.id),
           let idx = learnerState.completedModuleIds.firstIndex(of: module.id) {
            learnerState.completedModuleIds.remove(at: idx)
            completedModuleIdSet.remove(module.id)
            persistLearnerState()
            return false
        } else {
            if !completedModuleIdSet.contains(module.id) {
                learnerState.completedModuleIds.append(module.id)
                completedModuleIdSet.insert(module.id)
            }
            touchStudyDay()
            appendActivity(
                StudyActivityEntry(
                    type: "module-complete",
                    languageId: languageId,
                    level: level,
                    title: "Completed Unit: \(module.title)",
                    detail: "\(languageId.uppercased()) \(level.rawValue) intensive module"
                )
            )
            persistLearnerState()
            return true
        }
    }

    public func unitProgress(for moduleId: String) -> UnitStudyProgress? {
        learnerState.unitProgress[moduleId]
    }

    public func saveUnitProgress(_ progress: UnitStudyProgress) {
        learnerState.unitProgress[progress.moduleId] = progress
        touchStudyDay()
        persistLearnerState()
    }

    public func markModuleCompleted(
        _ module: CourseModule,
        languageId: String,
        level: CEFRLevel,
        score: Int? = nil
    ) {
        if !completedModuleIdSet.contains(module.id) {
            learnerState.completedModuleIds.append(module.id)
            completedModuleIdSet.insert(module.id)
        }
        touchStudyDay()
        let detail: String
        if let score {
            detail = "\(languageId.uppercased()) \(level.rawValue) guided unit completed · Checkpoint \(score)%"
        } else {
            detail = "\(languageId.uppercased()) \(level.rawValue) guided unit mastered"
        }
        appendActivity(
            StudyActivityEntry(
                type: "module-complete",
                languageId: languageId,
                level: level,
                title: "Completed Unit: \(module.title)",
                detail: detail,
                score: score
            )
        )
        persistLearnerState()
    }

    public func courseCompletionPercent(for course: IntensiveCourse) -> Int {
        guard !course.modules.isEmpty else { return 0 }
        let done = course.modules.filter { isModuleCompleted($0.id) }.count
        return Int((Double(done) / Double(course.modules.count) * 100.0).rounded())
    }

    public func languageZeroToHeroProgress(for languageId: String) -> (done: Int, total: Int, percent: Int) {
        let allMods = courses(for: languageId).flatMap(\.modules)
        guard !allMods.isEmpty else { return (0, 0, 0) }
        let done = allMods.filter { isModuleCompleted($0.id) }.count
        return (done, allMods.count, Int((Double(done) / Double(allMods.count) * 100.0).rounded()))
    }

    // MARK: - Scored Placement Pre-Test & Collective Course Recommender

    public func preTestQuestions(for languageId: String) -> [PreTestQuestion] {
        let target = LearningLanguage.normalize(languageId)
        return bundle.preTestQuestions.filter { $0.languageId == target }
    }

    public func evaluateAndRecordPreTest(languageId: String, answers: [String: Int]) -> PreTestResult {
        let target = LearningLanguage.normalize(languageId)
        let questions = preTestQuestions(for: target)

        var levelCorrect: [CEFRLevel: Int] = [:]
        var levelTotal: [CEFRLevel: Int] = [:]
        var skillCorrect: [SkillType: Int] = [:]
        var skillTotal: [SkillType: Int] = [:]
        var totalCorrect = 0

        for q in questions {
            levelTotal[q.level, default: 0] += 1
            skillTotal[q.skill, default: 0] += 1
            if answers[q.id] == q.correctIndex {
                totalCorrect += 1
                levelCorrect[q.level, default: 0] += 1
                skillCorrect[q.skill, default: 0] += 1
            }
        }

        let overall = questions.isEmpty ? 0 : Int((Double(totalCorrect) / Double(questions.count) * 100.0).rounded())

        let order = CEFRLevel.allCases
        var verifiedIdx = 0
        for (idx, lvl) in order.enumerated() {
            let tot = levelTotal[lvl, default: 0]
            let cor = levelCorrect[lvl, default: 0]
            let ratio = tot > 0 ? Double(cor) / Double(tot) : 0
            if ratio >= 0.5 {
                verifiedIdx = idx
            } else if idx >= 1 {
                break
            }
        }
        if totalCorrect == 0 { verifiedIdx = 0 }
        let verifiedLevel = order[verifiedIdx]

        var skillScores: [String: Int] = [:]
        for skill in SkillType.allCases {
            let tot = skillTotal[skill, default: 0]
            let cor = skillCorrect[skill, default: 0]
            skillScores[skill.rawValue] = tot > 0 ? Int((Double(cor) / Double(tot) * 100.0).rounded()) : 0
        }

        let sortedSkills = SkillType.allCases.sorted { (skillScores[$0.rawValue] ?? 0) < (skillScores[$1.rawValue] ?? 0) }
        let prioritySkills = Array(sortedSkills.prefix(2))
        let langCourses = courses(for: target)

        func findCourse(_ lvl: CEFRLevel) -> IntensiveCourse? {
            langCourses.first { $0.level == lvl } ?? langCourses.first
        }

        var recommendations: [CollectiveCourseStep] = []

        if verifiedIdx > 0, let weakest = sortedSkills.first, (skillScores[weakest.rawValue] ?? 0) < 60,
           let prevCourse = findCourse(order[verifiedIdx - 1]) {
            recommendations.append(
                CollectiveCourseStep(
                    role: "foundation",
                    courseId: prevCourse.id,
                    level: prevCourse.level,
                    title: prevCourse.title,
                    reason: "Close your \(weakest.displayName) gap (\(skillScores[weakest.rawValue] ?? 0)%) rapidly before advancing.",
                    prioritySkills: [weakest]
                )
            )
        }

        if let coreCourse = findCourse(verifiedLevel) {
            recommendations.append(
                CollectiveCourseStep(
                    role: "core",
                    courseId: coreCourse.id,
                    level: coreCourse.level,
                    title: coreCourse.title,
                    reason: "Consolidate full 4-skill exam readiness at your verified \(verifiedLevel.rawValue) tier (\(overall)% score).",
                    prioritySkills: prioritySkills
                )
            )
        }

        if verifiedIdx < order.count - 1, let nextCourse = findCourse(order[verifiedIdx + 1]) {
            recommendations.append(
                CollectiveCourseStep(
                    role: "bridge",
                    courseId: nextCourse.id,
                    level: nextCourse.level,
                    title: nextCourse.title,
                    reason: "Your bridge milestone to advance from \(verifiedLevel.rawValue) to \(nextCourse.level.rawValue) certification.",
                    prioritySkills: [.speaking, .listening]
                )
            )
        }

        let cert = findCourse(verifiedLevel)?.targetCertificates.first
            ?? LearningLanguage.from(target).defaultCertificate(for: verifiedLevel)

        let result = PreTestResult(
            id: "pre-\(UUID().uuidString.prefix(8))",
            timestamp: ISO8601DateFormatter().string(from: Date()),
            languageId: target,
            verifiedLevel: verifiedLevel,
            overallScore: overall,
            correctCount: totalCorrect,
            totalCount: questions.count,
            skillScores: skillScores,
            recommendedCourses: recommendations,
            suggestedCertificate: cert
        )

        learnerState.preTestHistory.insert(result, at: 0)
        if learnerState.preTestHistory.count > 50 {
            learnerState.preTestHistory = Array(learnerState.preTestHistory.prefix(50))
        }
        for step in recommendations where !enrolledCourseIdSet.contains(step.courseId) {
            learnerState.enrolledCourseIds.append(step.courseId)
            enrolledCourseIdSet.insert(step.courseId)
        }
        touchStudyDay()
        recordLearningSessionOutcome(accuracyPercent: overall)
        appendActivity(
            StudyActivityEntry(
                type: "pretest",
                languageId: target,
                level: verifiedLevel,
                title: "Placement Pre-Test Verified: \(verifiedLevel.rawValue)",
                detail: "\(totalCorrect)/\(questions.count) (\(overall)%) · Suggested \(recommendations.count) courses",
                score: overall
            )
        )
        persistLearnerState()
        return result
    }

    // MARK: - Simulated 4-Skill Exams & AI Sessions

    public func mockExam(for languageId: String, level: CEFRLevel) -> MockExam? {
        let target = LearningLanguage.normalize(languageId)
        return bundle.mockExams.first { $0.languageId == target && $0.level == level }
            ?? bundle.mockExams.first { $0.languageId == target }
    }

    public func exactExam(byId examId: String) -> MockExam? {
        if let generated = generatedExams.first(where: { $0.id == examId }) {
            return generated
        }
        return bundle.mockExams.first(where: { $0.id == examId })
    }

    public func exam(for attempt: ExamAttemptRecord) -> (exam: MockExam, isExactMatch: Bool)? {
        if let exact = exactExam(byId: attempt.examId) {
            return (exact, true)
        }
        if let fallback = mockExam(for: attempt.languageId, level: attempt.level) {
            return (fallback, false)
        }
        return nil
    }

    public func generatedExams(for languageId: String, level: CEFRLevel) -> [MockExam] {
        let target = LearningLanguage.normalize(languageId)
        return generatedExams.filter { $0.languageId == target && $0.level == level }
    }

    public func saveGeneratedExam(_ exam: MockExam) {
        generatedExams.removeAll { $0.id == exam.id }
        generatedExams.insert(exam, at: 0)
        if generatedExams.count > 24 {
            generatedExams = Array(generatedExams.prefix(24))
        }
        if let encoded = try? JSONEncoder().encode(generatedExams) {
            defaults.set(encoded, forKey: generatedExamsKey)
        }
    }

    public func deleteGeneratedExam(id: String) {
        generatedExams.removeAll { $0.id == id }
        if let encoded = try? JSONEncoder().encode(generatedExams) {
            defaults.set(encoded, forKey: generatedExamsKey)
        }
    }

    public func recordExamAttempt(_ attempt: ExamAttemptRecord) {
        learnerState.examHistory.insert(attempt, at: 0)
        if learnerState.examHistory.count > 50 {
            learnerState.examHistory = Array(learnerState.examHistory.prefix(50))
        }
        touchStudyDay()
        recordLearningSessionOutcome(accuracyPercent: attempt.overallScore)
        appendActivity(
            StudyActivityEntry(
                type: "mock-exam",
                languageId: attempt.languageId,
                level: attempt.level,
                title: "\(attempt.examTitle) (\(attempt.passed ? "PASSED" : "RETRY"))",
                detail: "\(attempt.mode.capitalized) mode · Overall \(attempt.overallScore)%",
                score: attempt.overallScore
            )
        )
        persistLearnerState()
        evaluateCollectorUnlocks()
        pendingExamAttempts.append(
            CloudExamAttemptPayload(
                attemptId: attempt.id,
                languageId: attempt.languageId,
                cefrLevel: attempt.level.rawValue,
                overallScore: attempt.overallScore,
                passed: attempt.passed,
                createdAt: attempt.timestamp
            )
        )
        scheduleCloudSync()
    }

    public func deleteExamAttempt(id: String) {
        learnerState.examHistory.removeAll { $0.id == id }
        persistLearnerState()
    }

    @discardableResult
    public func updateExamAttemptAssessment(
        attemptId: String,
        assessment: ExamAIAssessment
    ) -> ExamAttemptRecord? {
        guard let idx = learnerState.examHistory.firstIndex(where: { $0.id == attemptId }) else {
            return nil
        }
        let existing = learnerState.examHistory[idx]
        var updatedSkills = existing.skills
        for sk in SkillType.allCases {
            if let currentSkill = updatedSkills[sk.rawValue],
               assessment.insight(for: sk)?.aiAnalyzed == true {
                updatedSkills[sk.rawValue] = SkillExamScore(
                    score: currentSkill.score,
                    passed: currentSkill.passed,
                    feedback: currentSkill.feedback,
                    aiGraded: true,
                    rubric: currentSkill.rubric
                )
            }
        }
        let updated = ExamAttemptRecord(
            id: existing.id,
            timestamp: existing.timestamp,
            examId: existing.examId,
            examTitle: existing.examTitle,
            alignedCertificate: existing.alignedCertificate,
            languageId: existing.languageId,
            level: existing.level,
            mode: existing.mode,
            durationUsedSeconds: existing.durationUsedSeconds,
            overallScore: existing.overallScore,
            passed: existing.passed,
            officialGradeLabel: existing.officialGradeLabel,
            skills: updatedSkills,
            writingSubmission: existing.writingSubmission,
            speakingTranscript: existing.speakingTranscript,
            questionReviews: existing.questionReviews,
            writingNotes: existing.writingNotes,
            speakingNotes: existing.speakingNotes,
            aiAssessment: assessment
        )
        learnerState.examHistory[idx] = updated
        persistLearnerState()
        return updated
    }

    public func saveReadinessReport(_ report: ExamHistoryReadinessReport) {
        learnerState.latestReadinessReport = report
        persistLearnerState()
    }

    public func setLearnerName(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        learnerState.learnerName = trimmed.isEmpty ? nil : trimmed
        persistLearnerState()
    }

    // MARK: - Playful Learning, Profile Settings & Zero-Login Weekly League (Spec 004)

    public var displayLearnerName: String {
        if let name = learnerState.learnerName, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return name
        }
        return "Learner"
    }

    public var playProfile: PlayProfileState {
        learnerState.playProfile
    }

    public func isPlayLessonCompleted(_ lessonId: String) -> Bool {
        learnerState.playProfile.completedLessonIds.contains(lessonId)
    }

    public func isTopicChestClaimed(_ topicId: String) -> Bool {
        learnerState.playProfile.claimedChestTopicIds.contains(topicId)
    }

    public func playableLessons(in topic: PlayTopicUnit) -> [PlayLessonNode] {
        topic.lessons.filter { $0.kind != .bonusChest }
    }

    public func completedPlayableLessonCount(in topic: PlayTopicUnit) -> Int {
        playableLessons(in: topic).filter { isPlayLessonCompleted($0.id) }.count
    }

    public func isPlayTopicCompleted(_ topic: PlayTopicUnit) -> Bool {
        let required = playableLessons(in: topic)
        return !required.isEmpty && required.allSatisfy { isPlayLessonCompleted($0.id) }
    }

    private func levelStorageKey(_ level: CEFRLevel, languageId: String) -> String {
        let normalized = LearningLanguage.normalize(languageId)
        return normalized == "german" ? level.rawValue : "\(normalized):\(level.rawValue)"
    }

    /// Returns the 12 Play Path topics for any academy language (`german`, `english`, `french`, `japanese`)
    /// and CEFR level (`A1`–`C2`), cached in memory for O(1) SwiftUI reads.
    public func playTopics(for level: CEFRLevel, languageId: String? = nil) -> [PlayTopicUnit] {
        let normalized = LearningLanguage.normalize(languageId ?? courseLanguageId)
        let cacheKey = "\(normalized):\(level.rawValue)"
        if let cached = playTopicsCache[cacheKey] {
            return cached
        }
        let topics = PlayCatalogService.topics(for: normalized, level: level, courses: bundle.intensiveCourses)
        playTopicsCache[cacheKey] = topics
        return topics
    }

    public func isPlayAIReady(for languageId: String? = nil) -> Bool {
        let lang = LearningLanguage.normalize(languageId ?? courseLanguageId)
        return aiConfig.resolved(for: lang).isReady
    }

    public func activePlayAIModelLabel(for languageId: String? = nil) -> String {
        let lang = LearningLanguage.normalize(languageId ?? courseLanguageId)
        let resolved = aiConfig.resolved(for: lang)
        guard resolved.isReady else { return "AI Not Connected" }
        return "\(resolved.provider.label) · \(resolved.model)"
    }

    public func aiRemixRounds(for topicId: String, kind: PlayLessonKind, subStep: Int? = nil) -> [PlayAIRemixRound] {
        playAICache.rounds(for: topicId, kind: kind, subStep: subStep)
    }

    public func saveAIRemixRound(_ round: PlayAIRemixRound) {
        playAICache.saveRound(round)
    }

    public func aiGuidebookPhrases(for topicId: String) -> [GuidebookPhrase] {
        playAICache.guidebookPhrases(for: topicId)
    }

    @discardableResult
    public func appendAIGuidebookPhrases(
        _ phrases: [GuidebookPhrase],
        topicId: String,
        languageId: String
    ) -> [GuidebookPhrase] {
        playAICache.appendGuidebookPhrases(phrases, topicId: topicId, languageId: languageId)
    }

    /// Returns 0...3 sub-lesson completion count for a playable node.
    /// Legacy completed lessons without an explicit sub-step count default to 1 so unlocked progress is preserved.
    public func subLessonProgress(for lessonId: String) -> Int {
        let recorded = min(3, max(0, learnerState.playProfile.lessonSubStepProgress[lessonId] ?? 0))
        if recorded > 0 { return recorded }
        return learnerState.playProfile.completedLessonIds.contains(lessonId) ? 1 : 0
    }

    /// Records completion of sub-lesson `subStep` (1...3). Completing 1/3 unlocks the next node immediately; 3/3 marks Gold Mastery.
    @discardableResult
    public func completePlaySubLesson(
        lessonId: String,
        kind: PlayLessonKind,
        subStep: Int,
        baseXP: Int = 20,
        comboMultiplier: Int = 1,
        today: Date = Date()
    ) -> Int {
        let clamped = min(3, max(1, subStep))
        let key = PlaySessionCheckpoint.storageKey(lessonId: lessonId, subStep: clamped)
        learnerState.playProfile.activeSessionCheckpoints.removeValue(forKey: key)
        learnerState.playProfile.activeStoryCheckpoints.removeValue(forKey: key)
        learnerState.playProfile.activeQuestCheckpoints.removeValue(forKey: key)
        learnerState.playProfile.lessonSessionPlayCounts[key, default: 0] += 1

        let existing = subLessonProgress(for: lessonId)
        if clamped > existing {
            learnerState.playProfile.lessonSubStepProgress[lessonId] = clamped
        }
        return completePlayLesson(
            lessonId: lessonId,
            kind: kind,
            baseXP: baseXP,
            comboMultiplier: comboMultiplier,
            today: today
        )
    }

    // MARK: - Mid-Session Checkpoints & Prompt Anti-Repetition History

    public func playSessionCheckpoint(lessonId: String, subStep: Int) -> PlaySessionCheckpoint? {
        let key = PlaySessionCheckpoint.storageKey(lessonId: lessonId, subStep: subStep)
        guard let cp = learnerState.playProfile.activeSessionCheckpoints[key],
              cp.hasMeaningfulProgress,
              !cp.activeQueue.isEmpty else {
            return nil
        }
        return cp
    }

    private static func isSameCheckpointProgress(_ lhs: PlaySessionCheckpoint?, _ rhs: PlaySessionCheckpoint) -> Bool {
        guard let lhs else { return false }
        return lhs.lessonId == rhs.lessonId &&
            lhs.subStep == rhs.subStep &&
            lhs.deck.id == rhs.deck.id &&
            lhs.currentIndex == rhs.currentIndex &&
            lhs.isReviewingMistakes == rhs.isReviewingMistakes &&
            lhs.activeQueue.count == rhs.activeQueue.count &&
            lhs.mistakeQueue.count == rhs.mistakeQueue.count &&
            lhs.firstTryCorrectCount == rhs.firstTryCorrectCount &&
            lhs.firstTryAttemptedIds == rhs.firstTryAttemptedIds &&
            lhs.currentCombo == rhs.currentCombo &&
            lhs.bestCombo == rhs.bestCombo
    }

    /// Batches mid-session checkpoint saving and seen-prompt history into a single state update + coalesced write,
    /// avoiding redundant SwiftUI invalidations during lesson card transitions.
    public func recordPlayCardProgress(checkpoint: PlaySessionCheckpoint?, seenPrompt: String?) {
        var didMutate = false

        if let checkpoint, checkpoint.hasMeaningfulProgress, !checkpoint.activeQueue.isEmpty {
            let key = PlaySessionCheckpoint.storageKey(lessonId: checkpoint.lessonId, subStep: checkpoint.subStep)
            if !Self.isSameCheckpointProgress(learnerState.playProfile.activeSessionCheckpoints[key], checkpoint) {
                learnerState.playProfile.activeSessionCheckpoints[key] = checkpoint
                pruneCheckpointsIfNeeded()
                didMutate = true
            }
        }

        if let rawSig = seenPrompt?.trimmingCharacters(in: .whitespacesAndNewlines), !rawSig.isEmpty {
            var recent = learnerState.playProfile.recentPlayPromptKeys
            if recent.last != rawSig {
                recent.removeAll { $0 == rawSig }
                recent.append(rawSig)
                let maxRecent = 96
                if recent.count > maxRecent {
                    recent = Array(recent.suffix(maxRecent))
                }
                learnerState.playProfile.recentPlayPromptKeys = recent
                didMutate = true
            }
        }

        if didMutate {
            persistLearnerState(writeLocalBackup: false, debounced: true)
        }
    }

    public func savePlaySessionCheckpoint(_ checkpoint: PlaySessionCheckpoint) {
        let key = PlaySessionCheckpoint.storageKey(lessonId: checkpoint.lessonId, subStep: checkpoint.subStep)
        guard checkpoint.hasMeaningfulProgress, !checkpoint.activeQueue.isEmpty else {
            clearPlaySessionCheckpoint(lessonId: checkpoint.lessonId, subStep: checkpoint.subStep)
            return
        }
        guard !Self.isSameCheckpointProgress(learnerState.playProfile.activeSessionCheckpoints[key], checkpoint) else { return }
        learnerState.playProfile.activeSessionCheckpoints[key] = checkpoint
        pruneCheckpointsIfNeeded()
        persistLearnerState(writeLocalBackup: false, debounced: true)
    }

    public func clearPlaySessionCheckpoint(lessonId: String, subStep: Int) {
        let key = PlaySessionCheckpoint.storageKey(lessonId: lessonId, subStep: subStep)
        if learnerState.playProfile.activeSessionCheckpoints.removeValue(forKey: key) != nil {
            persistLearnerState(writeLocalBackup: false)
        }
    }

    public func playStoryCheckpoint(lessonId: String, subStep: Int) -> PlayStoryCheckpoint? {
        let key = PlaySessionCheckpoint.storageKey(lessonId: lessonId, subStep: subStep)
        guard let cp = learnerState.playProfile.activeStoryCheckpoints[key],
              cp.hasMeaningfulProgress else {
            return nil
        }
        return cp
    }

    public func savePlayStoryCheckpoint(_ checkpoint: PlayStoryCheckpoint) {
        let key = PlaySessionCheckpoint.storageKey(lessonId: checkpoint.lessonId, subStep: checkpoint.subStep)
        guard checkpoint.hasMeaningfulProgress else {
            clearPlayStoryCheckpoint(lessonId: checkpoint.lessonId, subStep: checkpoint.subStep)
            return
        }
        learnerState.playProfile.activeStoryCheckpoints[key] = checkpoint
        persistLearnerState(writeLocalBackup: false, debounced: true)
    }

    public func clearPlayStoryCheckpoint(lessonId: String, subStep: Int) {
        let key = PlaySessionCheckpoint.storageKey(lessonId: lessonId, subStep: subStep)
        if learnerState.playProfile.activeStoryCheckpoints.removeValue(forKey: key) != nil {
            persistLearnerState(writeLocalBackup: false)
        }
    }

    public func playQuestCheckpoint(lessonId: String, subStep: Int) -> PlayQuestCheckpoint? {
        let key = PlaySessionCheckpoint.storageKey(lessonId: lessonId, subStep: subStep)
        guard let cp = learnerState.playProfile.activeQuestCheckpoints[key],
              cp.hasMeaningfulProgress else {
            return nil
        }
        return cp
    }

    public func savePlayQuestCheckpoint(_ checkpoint: PlayQuestCheckpoint) {
        let key = PlaySessionCheckpoint.storageKey(lessonId: checkpoint.lessonId, subStep: checkpoint.subStep)
        guard checkpoint.hasMeaningfulProgress else {
            clearPlayQuestCheckpoint(lessonId: checkpoint.lessonId, subStep: checkpoint.subStep)
            return
        }
        learnerState.playProfile.activeQuestCheckpoints[key] = checkpoint
        persistLearnerState(writeLocalBackup: false, debounced: true)
    }

    public func clearPlayQuestCheckpoint(lessonId: String, subStep: Int) {
        let key = PlaySessionCheckpoint.storageKey(lessonId: lessonId, subStep: subStep)
        if learnerState.playProfile.activeQuestCheckpoints.removeValue(forKey: key) != nil {
            persistLearnerState(writeLocalBackup: false)
        }
    }

    public func hasSavedCheckpoint(lessonId: String, subStep: Int) -> Bool {
        savedCheckpointBadge(lessonId: lessonId, subStep: subStep) != nil
    }

    public func savedCheckpointBadge(lessonId: String, subStep: Int) -> String? {
        if let cp = playSessionCheckpoint(lessonId: lessonId, subStep: subStep) {
            if cp.isReviewingMistakes {
                return "Resume Review (\(cp.currentIndex + 1)/\(max(1, cp.activeQueue.count)))"
            }
            let cardNum = min(max(1, cp.activeQueue.count), cp.currentIndex + 1)
            return "Resume Card \(cardNum)/\(max(1, cp.activeQueue.count))"
        }
        if let story = playStoryCheckpoint(lessonId: lessonId, subStep: subStep) {
            return "Resume Story (\(story.bubbles.count) lines)"
        }
        if let quest = playQuestCheckpoint(lessonId: lessonId, subStep: subStep) {
            return "Resume Boss (\(quest.metObjectiveIds.count)/3 goals)"
        }
        return nil
    }

    public func playSessionPlayCount(lessonId: String, subStep: Int) -> Int {
        let key = PlaySessionCheckpoint.storageKey(lessonId: lessonId, subStep: subStep)
        return learnerState.playProfile.lessonSessionPlayCounts[key] ?? 0
    }

    public func recordSeenPlayPrompts(_ signatures: [String]) {
        let cleaned = signatures
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !cleaned.isEmpty else { return }

        var recent = learnerState.playProfile.recentPlayPromptKeys
        for sig in cleaned {
            recent.removeAll { $0 == sig }
            recent.append(sig)
        }
        let maxRecent = 96
        if recent.count > maxRecent {
            recent = Array(recent.suffix(maxRecent))
        }
        if recent != learnerState.playProfile.recentPlayPromptKeys {
            learnerState.playProfile.recentPlayPromptKeys = recent
            persistLearnerState(writeLocalBackup: false)
        }
    }

    public func matchingIntensiveCourse(for languageId: String, level: CEFRLevel) -> IntensiveCourse? {
        let norm = LearningLanguage.normalize(languageId)
        return bundle.intensiveCourses.first {
            LearningLanguage.normalize($0.languageId) == norm && $0.level == level
        }
    }

    private func pruneCheckpointsIfNeeded(maxCount: Int = 24) {
        let sessions = learnerState.playProfile.activeSessionCheckpoints
        if sessions.count > maxCount {
            let sortedKeys = sessions
                .sorted { $0.value.savedAt > $1.value.savedAt }
                .prefix(maxCount)
                .map(\.key)
            let keep = Set(sortedKeys)
            learnerState.playProfile.activeSessionCheckpoints = sessions.filter { keep.contains($0.key) }
        }
    }

    /// Science-backed sub-lesson completion using `PlayXPCalculator` (skill-weighted XP, anti-farming replay cap,
    /// CEFR scaling, soft daily taper, active RPG companion perks, and permanent collector unlock evaluation).
    @discardableResult
    public func completePlaySubLessonWithEconomy(
        lessonId: String,
        kind: PlayLessonKind,
        subStep: Int,
        languageId: String,
        cefrLevel: CEFRLevel,
        accuracyPercent: Int,
        today: Date = Date()
    ) -> PlayXPAwardBreakdown {
        let clamped = min(3, max(1, subStep))
        let key = PlaySessionCheckpoint.storageKey(lessonId: lessonId, subStep: clamped)
        learnerState.playProfile.activeSessionCheckpoints.removeValue(forKey: key)
        learnerState.playProfile.activeStoryCheckpoints.removeValue(forKey: key)
        learnerState.playProfile.activeQuestCheckpoints.removeValue(forKey: key)
        learnerState.playProfile.lessonSessionPlayCounts[key, default: 0] += 1

        let existing = subLessonProgress(for: lessonId)
        let isReplayOfMastered = existing >= 3
        if clamped > existing {
            learnerState.playProfile.lessonSubStepProgress[lessonId] = clamped
        }

        let normLang = LearningLanguage.normalize(languageId)
        let todayISO = Self.todayKey(from: today)
        let dailyBefore = (learnerState.playProfile.lastPlayDateISO == todayISO)
            ? learnerState.playProfile.dailyXPEarned : 0
        let firstLangToday = (learnerState.playProfile.lastPlayDateISO == todayISO)
            ? learnerState.playProfile.firstLanguageStudiedToday : nil
        let canPolyglotSpark = firstLangToday != nil
            && firstLangToday != normLang
            && learnerState.playProfile.lastPolyglotBonusDateISO != todayISO

        let breakdown = PlayXPCalculator.lessonXP(
            for: PlayXPLessonInput(
                lessonKind: kind,
                subStep: clamped,
                cefrLevel: cefrLevel,
                accuracyPercent: accuracyPercent,
                isReplayOfMastered: isReplayOfMastered,
                isMistakesBankPractice: false,
                equippedAvatar: learnerState.playProfile.avatarId,
                dailyXPEarnedBefore: dailyBefore,
                isSecondLanguageTodayBonus: canPolyglotSpark
            )
        )

        if accuracyPercent >= 100 && !isReplayOfMastered {
            learnerState.playProfile.perfectLessonCount += 1
        }
        if canPolyglotSpark && learnerState.playProfile.avatarId == .kyotoKitsune {
            learnerState.playProfile.lastPolyglotBonusDateISO = todayISO
        }

        recordLearningSessionOutcome(accuracyPercent: accuracyPercent, xpEarned: breakdown.totalXP)
        appendActivity(
            StudyActivityEntry(
                type: "play-lesson",
                languageId: normLang,
                level: cefrLevel,
                title: "Play Path · \(kind.displayLabel) (\(clamped)/3)",
                detail: "\(LearningLanguage.from(normLang).name) \(cefrLevel.rawValue) · \(accuracyPercent)% accuracy · +\(breakdown.totalXP) XP",
                score: accuracyPercent
            )
        )

        _ = completePlayLesson(
            lessonId: lessonId,
            kind: kind,
            baseXP: breakdown.totalXP,
            comboMultiplier: 1,
            languageId: normLang,
            today: today
        )
        return breakdown
    }

    /// Science-backed Practice Hub session completion (Mistakes Bank / Listen-Only workouts).
    @discardableResult
    public func completePracticeSession(
        languageId: String,
        cefrLevel: CEFRLevel,
        accuracyPercent: Int,
        isMistakesBank: Bool,
        today: Date = Date()
    ) -> PlayXPAwardBreakdown {
        let normLang = LearningLanguage.normalize(languageId)
        let todayISO = Self.todayKey(from: today)
        let dailyBefore = (learnerState.playProfile.lastPlayDateISO == todayISO)
            ? learnerState.playProfile.dailyXPEarned : 0
        let firstLangToday = (learnerState.playProfile.lastPlayDateISO == todayISO)
            ? learnerState.playProfile.firstLanguageStudiedToday : nil
        let canPolyglotSpark = firstLangToday != nil
            && firstLangToday != normLang
            && learnerState.playProfile.lastPolyglotBonusDateISO != todayISO

        let breakdown = PlayXPCalculator.lessonXP(
            for: PlayXPLessonInput(
                lessonKind: .audioCloze,
                subStep: 1,
                cefrLevel: cefrLevel,
                accuracyPercent: accuracyPercent,
                isReplayOfMastered: false,
                isMistakesBankPractice: isMistakesBank,
                equippedAvatar: learnerState.playProfile.avatarId,
                dailyXPEarnedBefore: dailyBefore,
                isSecondLanguageTodayBonus: canPolyglotSpark
            )
        )

        if canPolyglotSpark && learnerState.playProfile.avatarId == .kyotoKitsune {
            learnerState.playProfile.lastPolyglotBonusDateISO = todayISO
        }
        recordLearningSessionOutcome(accuracyPercent: accuracyPercent, xpEarned: breakdown.totalXP)
        appendActivity(
            StudyActivityEntry(
                type: "play-practice",
                languageId: normLang,
                level: cefrLevel,
                title: isMistakesBank ? "Practice Hub · Mistakes Bank" : "Practice Hub · Listen-Only",
                detail: "\(LearningLanguage.from(normLang).name) \(cefrLevel.rawValue) · \(accuracyPercent)% accuracy · +\(breakdown.totalXP) XP",
                score: accuracyPercent
            )
        )
        _ = awardPlayXP(breakdown.totalXP, comboMultiplier: 1, languageId: normLang, today: today)
        return breakdown
    }

    /// Silently prefetches the next AI remix round for `subStep` (2 = Guided Practice, 3 = Mastery Challenge)
    /// so 2/3 & 3/3 open in 0ms with level-calibrated content.
    public func prefetchPlaySubLesson(topic: PlayTopicUnit, kind: PlayLessonKind, subStep: Int = 2) {
        guard kind != .bonusChest else { return }
        guard isPlayAIReady(for: topic.languageId) else { return }
        let targetStep = min(3, max(2, subStep))
        let existingStepRounds = aiRemixRounds(for: topic.id, kind: kind, subStep: targetStep)
        guard existingStepRounds.isEmpty else { return }

        let key = "\(topic.id)::\(kind.rawValue)::step\(targetStep)"
        guard inFlightPlayPrefetches.insert(key).inserted else { return }

        let allExisting = aiRemixRounds(for: topic.id, kind: kind)
        let configSnapshot = aiConfig
        let service = aiPlayService
        let cache = playAICache
        let levelSafeVibe = PlayRemixVibe.defaultVibe(for: topic.level, subStep: targetStep)
        let avoid: [String] = {
            switch kind {
            case .audioCloze:
                return [topic.cloze.spokenGerman] + allExisting.compactMap { $0.cloze?.spokenGerman }
            case .sentenceBuilder:
                return [topic.builder.spokenGerman] + allExisting.compactMap { $0.builder?.spokenGerman }
            case .vocabBlitz:
                return topic.matchPairs.map(\.german) + allExisting.flatMap { ($0.matchPairs ?? []).map(\.german) }
            case .storyEpisode:
                return [topic.story.title] + allExisting.compactMap { $0.story?.title }
            case .bossQuest:
                return [topic.bossQuest.title] + allExisting.compactMap { $0.bossQuest?.title }
            case .bonusChest:
                return []
            }
        }()

        Task.detached(priority: .utility) { [weak self] in
            defer {
                Task { @MainActor [weak self] in
                    self?.inFlightPlayPrefetches.remove(key)
                }
            }
            if targetStep == 2 && (kind == .audioCloze || kind == .sentenceBuilder || kind == .vocabBlitz) {
                let pack = await service.generateAIMixPack(
                    config: configSnapshot,
                    topic: topic,
                    vibe: levelSafeVibe,
                    avoidTexts: avoid
                )
                if pack.isAIGenerated {
                    let round = PlayAIRemixRound(
                        topicId: topic.id,
                        languageId: topic.languageId,
                        cefrLevel: topic.level,
                        subStep: 2,
                        kind: kind,
                        vibe: levelSafeVibe.label,
                        modelLabel: pack.modelLabel,
                        mixPack: pack
                    )
                    cache.saveRound(round)
                }
            } else if let round = try? await service.generateRemixRound(
                config: configSnapshot,
                topic: topic,
                kind: kind,
                subStep: targetStep,
                vibe: levelSafeVibe,
                avoidTexts: avoid
            ) {
                cache.saveRound(round)
            }
        }
    }

    public func isPlayLevelUnlocked(_ level: CEFRLevel, languageId: String? = nil) -> Bool {
        if level == .A1 { return true }
        let lang = LearningLanguage.normalize(languageId ?? courseLanguageId)
        let levels = CEFRLevel.allCases
        guard let targetIdx = levels.firstIndex(of: level) else { return false }

        // Unlocked directly or because a higher level was unlocked
        for idx in targetIdx..<levels.count {
            let key = levelStorageKey(levels[idx], languageId: lang)
            if learnerState.playProfile.unlockedLevelRawValues.contains(key) {
                return true
            }
        }

        // Naturally unlocked by completing the final topic of the previous level
        let prevLevel = levels[targetIdx - 1]
        if let prevLastTopic = playTopics(for: prevLevel, languageId: lang).last,
           isPlayTopicCompleted(prevLastTopic) {
            return true
        }
        return false
    }

    public func isPlayTopicUnlocked(_ topic: PlayTopicUnit) -> Bool {
        guard isPlayLevelUnlocked(topic.level, languageId: topic.languageId) else { return false }
        if topic.topicNumber <= 1 { return true }

        let levelTopics = playTopics(for: topic.level, languageId: topic.languageId)
        // Directly unlocked or any later topic in the same level was unlocked via jump test
        if levelTopics.contains(where: {
            $0.topicNumber >= topic.topicNumber &&
            learnerState.playProfile.unlockedTopicIds.contains($0.id)
        }) {
            return true
        }

        // Naturally unlocked by completing the previous topic in the same level
        if let prev = levelTopics.first(where: { $0.topicNumber == topic.topicNumber - 1 }),
           isPlayTopicCompleted(prev) {
            return true
        }
        return false
    }

    public func isPlayLessonUnlocked(_ lesson: PlayLessonNode, in topic: PlayTopicUnit) -> Bool {
        guard isPlayTopicUnlocked(topic) else { return false }
        if isPlayLessonCompleted(lesson.id) { return true }
        guard let idx = topic.lessons.firstIndex(where: { $0.id == lesson.id }) else { return false }
        return topic.lessons.prefix(idx).allSatisfy { prior in
            prior.kind == .bonusChest || isPlayLessonCompleted(prior.id)
        }
    }

    /// Returns the recommended focus topic number for a CEFR level (highest unlocked incomplete topic).
    public func activePlayTopicNumber(for level: CEFRLevel, languageId: String? = nil) -> Int {
        let lang = LearningLanguage.normalize(languageId ?? courseLanguageId)
        let topics = playTopics(for: level, languageId: lang)
        guard isPlayLevelUnlocked(level, languageId: lang) else { return 1 }
        if let latestUnlockedIncomplete = topics.last(where: { isPlayTopicUnlocked($0) && !isPlayTopicCompleted($0) }) {
            return latestUnlockedIncomplete.topicNumber
        }
        return topics.last(where: { isPlayTopicUnlocked($0) })?.topicNumber ?? 1
    }

    @discardableResult
    public func unlockPlayLevelViaPlacement(
        _ level: CEFRLevel,
        languageId: String? = nil,
        today: Date = Date()
    ) -> Int {
        let lang = LearningLanguage.normalize(languageId ?? courseLanguageId)
        let levels = CEFRLevel.allCases
        if let targetIdx = levels.firstIndex(of: level) {
            for idx in 0...targetIdx {
                let key = levelStorageKey(levels[idx], languageId: lang)
                if !learnerState.playProfile.unlockedLevelRawValues.contains(key) {
                    learnerState.playProfile.unlockedLevelRawValues.append(key)
                }
            }
        }
        courseLevel = level
        return awardPlayXP(PlayJumpTestTarget.level(level).rewardXP, comboMultiplier: 1, today: today)
    }

    @discardableResult
    public func unlockPlayTopicViaJumpTest(_ topic: PlayTopicUnit, today: Date = Date()) -> Int {
        let levels = CEFRLevel.allCases
        if let targetIdx = levels.firstIndex(of: topic.level) {
            for idx in 0...targetIdx {
                let key = levelStorageKey(levels[idx], languageId: topic.languageId)
                if !learnerState.playProfile.unlockedLevelRawValues.contains(key) {
                    learnerState.playProfile.unlockedLevelRawValues.append(key)
                }
            }
        }
        let levelTopics = playTopics(for: topic.level, languageId: topic.languageId)
        for t in levelTopics where t.topicNumber <= topic.topicNumber {
            if !learnerState.playProfile.unlockedTopicIds.contains(t.id) {
                learnerState.playProfile.unlockedTopicIds.append(t.id)
            }
        }
        return awardPlayXP(PlayJumpTestTarget.topic(topic).rewardXP, comboMultiplier: 1, today: today)
    }

    // MARK: - Collector Avatars & Prestige Frames

    public func avatarProgress(for avatar: PlayAvatarID, referenceDate: Date = Date()) -> CollectorProgressSnapshot {
        PlayCollectorUnlockEvaluator.progress(
            for: avatar,
            profile: learnerState.playProfile,
            activeStudyDays: learnerState.studyDays.count,
            effectiveStreak: studyStreak(referenceDate: referenceDate),
            examHistory: learnerState.examHistory
        )
    }

    public func frameProgress(for frame: PlayAvatarFrameID, referenceDate: Date = Date()) -> CollectorProgressSnapshot {
        PlayCollectorUnlockEvaluator.progress(
            for: frame,
            profile: learnerState.playProfile,
            effectiveStreak: studyStreak(referenceDate: referenceDate)
        )
    }

    public func isAvatarUnlocked(_ avatar: PlayAvatarID, referenceDate: Date = Date()) -> Bool {
        avatarProgress(for: avatar, referenceDate: referenceDate).isUnlocked
    }

    public func isFrameUnlocked(_ frame: PlayAvatarFrameID, referenceDate: Date = Date()) -> Bool {
        frameProgress(for: frame, referenceDate: referenceDate).isUnlocked
    }

    public func equipCollectorIdentity(avatarId: PlayAvatarID? = nil, frameId: PlayAvatarFrameID? = nil) {
        if let avatarId, isAvatarUnlocked(avatarId) {
            learnerState.playProfile.avatarId = avatarId
        }
        if let frameId, isFrameUnlocked(frameId) {
            learnerState.playProfile.avatarFrameId = frameId
        }
        persistLearnerState()
        scheduleCloudSync()
    }

    public func dismissPendingCollectorUnlock() {
        pendingCollectorUnlock = nil
    }

    public func evaluateCollectorUnlocks(referenceDate: Date = Date()) {
        let effectiveStreak = studyStreak(referenceDate: referenceDate)
        let result = PlayCollectorUnlockEvaluator.newlyUnlockedEvents(
            profile: learnerState.playProfile,
            activeStudyDays: learnerState.studyDays.count,
            effectiveStreak: effectiveStreak,
            examHistory: learnerState.examHistory
        )
        guard !result.newAvatars.isEmpty || !result.newFrames.isEmpty else { return }

        for av in result.newAvatars where !learnerState.playProfile.unlockedAvatarIds.contains(av.rawValue) {
            learnerState.playProfile.unlockedAvatarIds.append(av.rawValue)
        }
        for fr in result.newFrames where !learnerState.playProfile.unlockedFrameIds.contains(fr.rawValue) {
            learnerState.playProfile.unlockedFrameIds.append(fr.rawValue)
        }

        if let firstAvatar = result.newAvatars.first {
            let perkNote = firstAvatar.perk.map { "⚡ \($0.title): \($0.shortBadge)" } ?? firstAvatar.unlockSummary
            pendingCollectorUnlock = CollectorUnlockEvent(
                avatarId: firstAvatar,
                title: "\(firstAvatar.displayName) Unlocked!",
                subtitle: perkNote
            )
        } else if let firstFrame = result.newFrames.first {
            pendingCollectorUnlock = CollectorUnlockEvent(
                frameId: firstFrame,
                title: "\(firstFrame.displayName) Unlocked!",
                subtitle: "Equip your new prestige ring in Profile."
            )
        }
        persistLearnerState()
    }

    public func updatePlayProfile(
        name: String,
        avatarId: PlayAvatarID,
        avatarFrameId: PlayAvatarFrameID? = nil,
        dailyXPGoal: Int,
        soundEffectsEnabled: Bool,
        roomCode: String? = nil,
        cloudSyncEnabled: Bool? = nil
    ) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        learnerState.learnerName = trimmed.isEmpty ? nil : trimmed
        if isAvatarUnlocked(avatarId) {
            learnerState.playProfile.avatarId = avatarId
        }
        if let avatarFrameId, isFrameUnlocked(avatarFrameId) {
            learnerState.playProfile.avatarFrameId = avatarFrameId
        }
        learnerState.playProfile.dailyXPGoal = max(20, min(200, dailyXPGoal))
        learnerState.playProfile.soundEffectsEnabled = soundEffectsEnabled
        if let roomCode {
            learnerState.playProfile.cloudRoomCode = CloudSyncService.sanitizeRoomCode(roomCode)
        }
        if let cloudSyncEnabled {
            learnerState.playProfile.cloudSyncEnabled = cloudSyncEnabled
            if !cloudSyncEnabled {
                isUsingCloudLeague = false
                cloudSyncStatus = .idle
            }
        }
        persistLearnerState()
        scheduleCloudSync()
    }

    @discardableResult
    public func awardPlayXP(
        _ baseXP: Int,
        comboMultiplier: Int = 1,
        languageId: String? = nil,
        today: Date = Date()
    ) -> Int {
        guard baseXP > 0 else { return 0 }
        let clampedCombo = max(1, min(4, comboMultiplier))
        let gained = baseXP * clampedCombo
        let todayISO = Self.todayKey(from: today)
        let normLang = LearningLanguage.normalize(languageId ?? courseLanguageId)

        if learnerState.playProfile.lastPlayDateISO != todayISO {
            learnerState.playProfile.dailyXPEarned = 0
            learnerState.playProfile.dailyQuests = DailyQuestProgress.defaultQuests()
            learnerState.playProfile.lastPlayDateISO = todayISO
            learnerState.playProfile.firstLanguageStudiedToday = normLang
        } else if learnerState.playProfile.firstLanguageStudiedToday == nil {
            learnerState.playProfile.firstLanguageStudiedToday = normLang
        }

        learnerState.playProfile.dailyXPEarned += gained
        learnerState.playProfile.weeklyXP += gained
        learnerState.playProfile.totalXP += gained
        learnerState.playProfile.xpByLanguage[normLang, default: 0] += gained
        learnerState.playProfile.leagueTier = LeagueTier.tier(forTotalXP: learnerState.playProfile.totalXP)
        touchStudyDay(date: today)
        learnerState.playProfile.currentStreak = max(1, studyStreak(referenceDate: today))
        evaluateCollectorUnlocks(referenceDate: today)
        persistLearnerState()
        scheduleCloudSync()
        return gained
    }

    @discardableResult
    public func completePlayLesson(
        lessonId: String,
        kind: PlayLessonKind,
        baseXP: Int = 20,
        comboMultiplier: Int = 1,
        languageId: String? = nil,
        today: Date = Date()
    ) -> Int {
        if !learnerState.playProfile.completedLessonIds.contains(lessonId) {
            learnerState.playProfile.completedLessonIds.append(lessonId)
        }
        let gained = awardPlayXP(baseXP, comboMultiplier: comboMultiplier, languageId: languageId, today: today)
        let topicId = lessonId.components(separatedBy: "-l").first ?? lessonId
        pendingLessonAttempts.append(
            CloudLessonAttemptPayload(
                topicId: topicId,
                lessonId: lessonId,
                kind: kind.rawValue,
                xpEarned: gained
            )
        )
        switch kind {
        case .sentenceBuilder, .audioCloze:
            advanceDailyQuest(questId: "q_builder", by: 1)
        case .vocabBlitz:
            advanceDailyQuest(questId: "q_match", by: 3)
        case .storyEpisode, .bossQuest:
            advanceDailyQuest(questId: "q_story", by: 1)
        case .bonusChest:
            break
        }
        evaluateCollectorUnlocks(referenceDate: today)
        scheduleCloudSync()
        return gained
    }

    @discardableResult
    public func claimTopicChest(topicId: String, today: Date = Date()) -> Int {
        guard !learnerState.playProfile.claimedChestTopicIds.contains(topicId) else {
            return 0
        }
        let rewardXP = PlayXPCalculator.topicChestXP(equippedAvatar: learnerState.playProfile.avatarId)
        learnerState.playProfile.claimedChestTopicIds.append(topicId)
        pendingLessonAttempts.append(
            CloudLessonAttemptPayload(
                topicId: topicId,
                lessonId: "\(topicId)-chest",
                kind: PlayLessonKind.bonusChest.rawValue,
                xpEarned: rewardXP
            )
        )
        return awardPlayXP(rewardXP, comboMultiplier: 1, today: today)
    }

    public func completedPlayTopicCount(in level: CEFRLevel, languageId: String? = nil) -> Int {
        let lang = LearningLanguage.normalize(languageId ?? courseLanguageId)
        return playTopics(for: level, languageId: lang).filter { isPlayTopicCompleted($0) }.count
    }

    public func isPlayLevelCompleted(_ level: CEFRLevel, languageId: String? = nil) -> Bool {
        let lang = LearningLanguage.normalize(languageId ?? courseLanguageId)
        let topics = playTopics(for: level, languageId: lang)
        return !topics.isEmpty && topics.allSatisfy { isPlayTopicCompleted($0) }
    }

    public func isPlayLevelFinaleClaimed(_ level: CEFRLevel, languageId: String? = nil) -> Bool {
        let lang = LearningLanguage.normalize(languageId ?? courseLanguageId)
        return learnerState.playProfile.claimedLevelFinaleRawValues.contains(levelStorageKey(level, languageId: lang))
    }

    @discardableResult
    public func claimPlayLevelFinale(for level: CEFRLevel, languageId: String? = nil, today: Date = Date()) -> Int {
        let lang = LearningLanguage.normalize(languageId ?? courseLanguageId)
        guard isPlayLevelCompleted(level, languageId: lang),
              !isPlayLevelFinaleClaimed(level, languageId: lang) else { return 0 }
        learnerState.playProfile.claimedLevelFinaleRawValues.append(levelStorageKey(level, languageId: lang))

        // Ensure next CEFR level + its Topic 1 are unlocked
        let levels = CEFRLevel.allCases
        if let idx = levels.firstIndex(of: level), idx + 1 < levels.count {
            let nextLevel = levels[idx + 1]
            let nextKey = levelStorageKey(nextLevel, languageId: lang)
            if !learnerState.playProfile.unlockedLevelRawValues.contains(nextKey) {
                learnerState.playProfile.unlockedLevelRawValues.append(nextKey)
            }
            if let firstNextTopic = playTopics(for: nextLevel, languageId: lang).first,
               !learnerState.playProfile.unlockedTopicIds.contains(firstNextTopic.id) {
                learnerState.playProfile.unlockedTopicIds.append(firstNextTopic.id)
            }
        }

        let finaleSlug = lang == "german"
            ? "cefr-\(level.rawValue.lowercased())-finale"
            : "\(lang)-cefr-\(level.rawValue.lowercased())-finale"
        let finaleXP = PlayXPCalculator.levelFinaleXP(for: level, equippedAvatar: learnerState.playProfile.avatarId)
        pendingLessonAttempts.append(
            CloudLessonAttemptPayload(
                topicId: finaleSlug,
                lessonId: "\(finaleSlug)-crest",
                kind: "levelFinale",
                xpEarned: finaleXP
            )
        )
        appendActivity(
            StudyActivityEntry(
                type: "level-finale",
                languageId: lang,
                level: level,
                title: "\(LearningLanguage.from(lang).name) \(level.rawValue) Level Finale Claimed",
                detail: "+\(finaleXP) XP · Milestone crest unlocked",
                score: 100
            )
        )
        return awardPlayXP(finaleXP, comboMultiplier: 1, languageId: lang, today: today)
    }

    public func advanceDailyQuest(questId: String, by delta: Int = 1) {
        guard delta > 0,
              let idx = learnerState.playProfile.dailyQuests.firstIndex(where: { $0.id == questId }),
              !learnerState.playProfile.dailyQuests[idx].isCompleted else {
            return
        }
        var quest = learnerState.playProfile.dailyQuests[idx]
        quest.progress = min(quest.goal, quest.progress + delta)
        if quest.progress >= quest.goal {
            quest.isCompleted = true
            learnerState.playProfile.dailyXPEarned += quest.rewardXP
            learnerState.playProfile.weeklyXP += quest.rewardXP
            learnerState.playProfile.totalXP += quest.rewardXP
            learnerState.playProfile.leagueTier = LeagueTier.tier(forTotalXP: learnerState.playProfile.totalXP)
        }
        learnerState.playProfile.dailyQuests[idx] = quest
        persistLearnerState()
        scheduleCloudSync()
    }

    /// Stress-free zero-heart Play Path: hearts are never deducted on mistakes.
    public func deductPlayHeart() {
        // Intentionally a no-op to preserve backwards API compatibility while keeping hearts penalty-free.
    }

    public func refillPlayHearts() {
        learnerState.playProfile.hearts = 5
        persistLearnerState()
    }

    // MARK: - Free Practice Hub: Mistakes Bank & 15-Minute Listening Mute

    public func recordPlayMistake(_ record: PlayMistakeRecord) {
        var list = learnerState.playProfile.mistakesBank
        list.removeAll { $0.id == record.id }
        list.insert(record, at: 0)
        if list.count > 60 {
            list = Array(list.prefix(60))
        }
        learnerState.playProfile.mistakesBank = list
        persistLearnerState()
    }

    public func resolvePlayMistake(id: String) {
        let before = learnerState.playProfile.mistakesBank.count
        learnerState.playProfile.mistakesBank.removeAll { $0.id == id }
        if learnerState.playProfile.mistakesBank.count != before {
            learnerState.playProfile.resolvedMistakesCount += (before - learnerState.playProfile.mistakesBank.count)
            evaluateCollectorUnlocks()
            persistLearnerState()
        }
    }

    public func clearPlayMistakes(for languageId: String? = nil) {
        if let languageId {
            let norm = LearningLanguage.normalize(languageId)
            learnerState.playProfile.mistakesBank.removeAll { $0.languageId == norm }
        } else {
            learnerState.playProfile.mistakesBank = []
        }
        persistLearnerState()
    }

    public func playMistakes(for languageId: String? = nil) -> [PlayMistakeRecord] {
        let norm = LearningLanguage.normalize(languageId ?? courseLanguageId)
        return learnerState.playProfile.mistakesBank.filter { $0.languageId == norm }
    }

    public func mutePlayListeningFor15Minutes(now: Date = Date()) {
        learnerState.playProfile.listeningMutedUntil = now.addingTimeInterval(15 * 60)
        persistLearnerState()
    }

    public func unmutePlayListening() {
        learnerState.playProfile.listeningMutedUntil = nil
        persistLearnerState()
    }

    public func isPlayListeningMuted(now: Date = Date()) -> Bool {
        guard let until = learnerState.playProfile.listeningMutedUntil else { return false }
        return until > now
    }

    // MARK: - Practice Lounge & Cozy Mini-Games (Spec 005 · Issue #8)

    public var practiceLoungeState: PracticeLoungeState {
        learnerState.playProfile.practiceLounge
    }

    public func practiceTodayISO(from date: Date = Date()) -> String {
        Self.todayKey(from: date)
    }

    public func dailyPracticeStamps(today: Date = Date()) -> [PracticeLoungeGameKind] {
        let iso = Self.todayKey(from: today)
        guard learnerState.playProfile.practiceLounge.dailyStampDateISO == iso else { return [] }
        return PracticeLoungeGameKind.allCases.filter {
            learnerState.playProfile.practiceLounge.dailyStampedGames.contains($0.rawValue)
        }
    }

    public func isPracticeGameStampedToday(_ kind: PracticeLoungeGameKind, today: Date = Date()) -> Bool {
        learnerState.playProfile.practiceLounge.isStampedToday(kind, todayISO: Self.todayKey(from: today))
    }

    public func setPracticePaceMode(_ mode: PracticePaceMode) {
        guard learnerState.playProfile.practiceLounge.paceMode != mode else { return }
        learnerState.playProfile.practiceLounge.paceMode = mode
        persistLearnerState()
    }

    public func setStealthMistakesEnabled(_ enabled: Bool) {
        guard learnerState.playProfile.practiceLounge.stealthMistakesEnabled != enabled else { return }
        learnerState.playProfile.practiceLounge.stealthMistakesEnabled = enabled
        persistLearnerState()
    }

    public func saveLoungeWord(languageId: String, word: String, meaning: String) {
        let record = SavedLoungeWord(languageId: languageId, word: word, meaning: meaning)
        guard !record.word.isEmpty else { return }
        var list = learnerState.playProfile.practiceLounge.savedLoungeWords
        list.removeAll { $0.id == record.id }
        list.insert(record, at: 0)
        if list.count > 120 {
            list = Array(list.prefix(120))
        }
        learnerState.playProfile.practiceLounge.savedLoungeWords = list
        persistLearnerState()
    }

    public func removeSavedLoungeWord(id: String) {
        let before = learnerState.playProfile.practiceLounge.savedLoungeWords.count
        learnerState.playProfile.practiceLounge.savedLoungeWords.removeAll { $0.id == id }
        if learnerState.playProfile.practiceLounge.savedLoungeWords.count != before {
            persistLearnerState()
        }
    }

    public func savedLoungeWords(for languageId: String? = nil) -> [SavedLoungeWord] {
        let norm = LearningLanguage.normalize(languageId ?? courseLanguageId)
        return learnerState.playProfile.practiceLounge.savedLoungeWords.filter { $0.languageId == norm }
    }

    @discardableResult
    public func completePracticeLoungeGame(
        kind: PracticeLoungeGameKind,
        puzzleId: String,
        languageId: String,
        cefrLevel: CEFRLevel,
        overrideBaseXP: Int? = nil,
        arcadeRushBonusXP: Int = 0,
        clearedMistakeIds: [String] = [],
        stampToday: Bool = true,
        today: Date = Date()
    ) -> PlayXPAwardBreakdown {
        let todayISO = Self.todayKey(from: today)
        let normLang = LearningLanguage.normalize(languageId)

        if learnerState.playProfile.lastPlayDateISO != todayISO {
            learnerState.playProfile.dailyXPEarned = 0
            learnerState.playProfile.dailyQuests = DailyQuestProgress.defaultQuests()
            learnerState.playProfile.lastPlayDateISO = todayISO
            learnerState.playProfile.firstLanguageStudiedToday = normLang
        } else if learnerState.playProfile.firstLanguageStudiedToday == nil {
            learnerState.playProfile.firstLanguageStudiedToday = normLang
        }

        if learnerState.playProfile.practiceLounge.dailyStampDateISO != todayISO {
            learnerState.playProfile.practiceLounge.dailyStampDateISO = todayISO
            learnerState.playProfile.practiceLounge.dailyStampedGames = []
        }

        let isFirstStamp = stampToday && !learnerState.playProfile.practiceLounge.dailyStampedGames.contains(kind.rawValue)
        let isSecondLanguageBonus = (learnerState.playProfile.firstLanguageStudiedToday != normLang)
            && (learnerState.playProfile.lastPolyglotBonusDateISO != todayISO)

        let breakdown = PlayXPCalculator.practiceLoungeXP(
            for: kind,
            cefrLevel: cefrLevel,
            isFirstStampToday: isFirstStamp,
            overrideBaseXP: overrideBaseXP,
            arcadeRushBonusXP: arcadeRushBonusXP,
            includedWeakWords: !clearedMistakeIds.isEmpty,
            equippedAvatar: learnerState.playProfile.avatarId,
            dailyXPEarnedBefore: learnerState.playProfile.dailyXPEarned,
            isSecondLanguageTodayBonus: isSecondLanguageBonus
        )

        if isFirstStamp {
            learnerState.playProfile.practiceLounge.dailyStampedGames.append(kind.rawValue)
        }
        if isSecondLanguageBonus && learnerState.playProfile.avatarId.perk == .polyglotSpark {
            learnerState.playProfile.lastPolyglotBonusDateISO = todayISO
        }

        if !puzzleId.isEmpty {
            var completed = learnerState.playProfile.practiceLounge.completedPuzzleIds
            completed.removeAll { $0 == puzzleId }
            completed.insert(puzzleId, at: 0)
            if completed.count > 120 {
                completed = Array(completed.prefix(120))
            }
            learnerState.playProfile.practiceLounge.completedPuzzleIds = completed
        }
        learnerState.playProfile.practiceLounge.totalGamesPlayed += 1

        // Stealth weak-word mastery: 2 clean in-game hits resolves the mistake automatically
        for mistakeId in clearedMistakeIds {
            let nextHits = (learnerState.playProfile.practiceLounge.stealthWordClearCounts[mistakeId] ?? 0) + 1
            if nextHits >= 2 {
                learnerState.playProfile.practiceLounge.stealthWordClearCounts.removeValue(forKey: mistakeId)
                let before = learnerState.playProfile.mistakesBank.count
                learnerState.playProfile.mistakesBank.removeAll { $0.id == mistakeId }
                if learnerState.playProfile.mistakesBank.count != before {
                    learnerState.playProfile.resolvedMistakesCount += (before - learnerState.playProfile.mistakesBank.count)
                }
            } else {
                learnerState.playProfile.practiceLounge.stealthWordClearCounts[mistakeId] = nextHits
            }
        }

        learnerState.playProfile.dailyXPEarned += breakdown.totalXP
        learnerState.playProfile.weeklyXP += breakdown.totalXP
        learnerState.playProfile.totalXP += breakdown.totalXP
        learnerState.playProfile.xpByLanguage[normLang, default: 0] += breakdown.totalXP
        learnerState.playProfile.leagueTier = LeagueTier.tier(forTotalXP: learnerState.playProfile.totalXP)
        touchStudyDay(date: today)
        learnerState.playProfile.currentStreak = max(1, studyStreak(referenceDate: today))
        evaluateCollectorUnlocks(referenceDate: today)
        persistLearnerState()
        scheduleCloudSync()
        return breakdown
    }

    /// Resets Play Path XP, streak, hearts, completed lessons, chests, quests, and level/topic unlocks to fresh defaults.
    public func resetPlayProgress() {
        let keptAvatar = learnerState.playProfile.avatarId
        let keptFrame = learnerState.playProfile.avatarFrameId
        let keptUnlockedAvatars = learnerState.playProfile.unlockedAvatarIds
        let keptUnlockedFrames = learnerState.playProfile.unlockedFrameIds
        let keptGoal = learnerState.playProfile.dailyXPGoal
        let keptSound = learnerState.playProfile.soundEffectsEnabled
        let keptLearnerId = learnerState.playProfile.cloudLearnerId
        let keptToken = learnerState.playProfile.cloudWriteToken
        let keptRoom = learnerState.playProfile.cloudRoomCode
        let keptSync = learnerState.playProfile.cloudSyncEnabled
        learnerState.playProfile = PlayProfileState(
            avatarId: keptAvatar,
            avatarFrameId: keptFrame,
            unlockedAvatarIds: keptUnlockedAvatars,
            unlockedFrameIds: keptUnlockedFrames,
            dailyXPGoal: keptGoal,
            soundEffectsEnabled: keptSound,
            cloudLearnerId: keptLearnerId,
            cloudWriteToken: keptToken,
            cloudRoomCode: keptRoom,
            cloudSyncEnabled: keptSync
        )
        learnerState.studyDays = []
        courseLevel = .A1
        persistLearnerState()
        scheduleCloudSync()
    }

    // MARK: - Live Cloudflare D1 Sync & Real-Player League

    public func scheduleCloudSync(debounceMs: UInt64 = 250) {
        guard !persistSynchronously, learnerState.playProfile.cloudSyncEnabled else { return }
        pendingSyncTask?.cancel()
        pendingSyncTask = Task { @MainActor in
            if debounceMs > 0 {
                try? await Task.sleep(nanoseconds: debounceMs * 1_000_000)
                if Task.isCancelled { return }
            }
            await self.syncAndRefreshCloudLeague()
        }
    }

    @MainActor
    public func syncAndRefreshCloudLeague() async {
        guard learnerState.playProfile.cloudSyncEnabled else {
            isUsingCloudLeague = false
            cloudSyncStatus = .idle
            return
        }
        if isCloudSyncInFlight {
            needsFollowUpCloudSync = true
            return
        }
        isCloudSyncInFlight = true
        defer {
            isCloudSyncInFlight = false
            if needsFollowUpCloudSync {
                needsFollowUpCloudSync = false
                scheduleCloudSync(debounceMs: 250)
            }
        }

        cloudSyncStatus = .syncing
        let profile = learnerState.playProfile
        let room = CloudSyncService.sanitizeRoomCode(profile.cloudRoomCode)
        let lessonBatch = Array(pendingLessonAttempts.prefix(25))
        let examBatch = Array(pendingExamAttempts.prefix(10))

        let payload = CloudSyncRequestPayload(
            learnerId: profile.cloudLearnerId,
            displayName: displayLearnerName,
            avatarId: profile.avatarId.rawValue,
            avatarFrameId: profile.avatarFrameId.rawValue,
            cefrLevel: courseLevel.rawValue,
            roomCode: room,
            weekKey: CloudSyncService.isoWeekKey(),
            weeklyXP: profile.weeklyXP,
            totalXP: profile.totalXP,
            currentStreak: max(studyStreak(), profile.currentStreak),
            leagueTier: profile.leagueTier.rawValue,
            completedLessonsCount: profile.completedLessonIds.count,
            lessonAttempts: lessonBatch,
            examAttempts: examBatch
        )

        do {
            try await CloudSyncService.shared.syncProfile(payload: payload, writeToken: profile.cloudWriteToken)
            if !lessonBatch.isEmpty {
                pendingLessonAttempts.removeFirst(min(lessonBatch.count, pendingLessonAttempts.count))
            }
            if !examBatch.isEmpty {
                pendingExamAttempts.removeFirst(min(examBatch.count, pendingExamAttempts.count))
            }
            let league = try await CloudSyncService.shared.fetchLeague(roomCode: room)
            let mapped = league.standings.enumerated().map { idx, entry in
                let rankSnap = LeagueTier.rankProgress(forTotalXP: entry.totalXP)
                return LeagueStandingRow(
                    id: entry.learnerId,
                    rank: idx + 1,
                    name: entry.displayName,
                    avatarId: PlayAvatarID(rawValue: entry.avatarId) ?? .owl,
                    avatarFrameId: entry.avatarFrameId.flatMap(PlayAvatarFrameID.init(rawValue:)) ?? .classic,
                    weeklyXP: entry.totalXP,
                    tag: "\(rankSnap.divisionTitle) · Deutsch \(entry.cefrLevel)",
                    isCurrentUser: entry.learnerId == profile.cloudLearnerId
                )
            }
            cloudLeagueStandings = mapped
            isUsingCloudLeague = true
            cloudSyncStatus = .live(Date())
        } catch {
            cloudSyncStatus = .offline(error.localizedDescription)
        }
    }

    public var currentRankProgress: RankProgressSnapshot {
        LeagueTier.rankProgress(forTotalXP: learnerState.playProfile.totalXP)
    }

    public func sortedLeagueStandings() -> [LeagueStandingRow] {
        let myRank = currentRankProgress
        // Real players only when connected to Cloudflare D1 (ranked by Lifetime Total XP)
        if isUsingCloudLeague && !cloudLeagueStandings.isEmpty {
            let myId = learnerState.playProfile.cloudLearnerId
            var rows: [(id: String, name: String, avatar: PlayAvatarID, frame: PlayAvatarFrameID, xp: Int, tag: String, isUser: Bool)] =
                cloudLeagueStandings.map { row in
                    if row.id == myId {
                        return (
                            id: myId,
                            name: displayLearnerName,
                            avatar: learnerState.playProfile.avatarId,
                            frame: learnerState.playProfile.avatarFrameId,
                            xp: learnerState.playProfile.totalXP,
                            tag: "\(myRank.divisionTitle) · Deutsch \(courseLevel.rawValue)",
                            isUser: true
                        )
                    }
                    return (row.id, row.name, row.avatarId, row.avatarFrameId, row.weeklyXP, row.tag, false)
                }

            if !rows.contains(where: \.isUser) {
                rows.append((
                    id: myId,
                    name: displayLearnerName,
                    avatar: learnerState.playProfile.avatarId,
                    frame: learnerState.playProfile.avatarFrameId,
                    xp: learnerState.playProfile.totalXP,
                    tag: "\(myRank.divisionTitle) · Deutsch \(courseLevel.rawValue)",
                    isUser: true
                ))
            }

            rows.sort { lhs, rhs in
                if lhs.xp != rhs.xp { return lhs.xp > rhs.xp }
                if lhs.isUser != rhs.isUser { return lhs.isUser }
                return lhs.name < rhs.name
            }

            return rows.enumerated().map { idx, item in
                LeagueStandingRow(
                    id: item.id,
                    rank: idx + 1,
                    name: item.name,
                    avatarId: item.avatar,
                    avatarFrameId: item.frame,
                    weeklyXP: item.xp,
                    tag: item.tag,
                    isCurrentUser: item.isUser
                )
            }
        }

        // Offline fallback cohort when disconnected from D1
        var rows: [(id: String, name: String, avatar: PlayAvatarID, frame: PlayAvatarFrameID, xp: Int, tag: String, isUser: Bool)] =
            learnerState.playProfile.leagueRivals.map {
                let r = LeagueTier.rankProgress(forTotalXP: $0.weeklyXP)
                return ($0.id, $0.name, $0.avatarId, .classic, $0.weeklyXP, "\(r.divisionTitle) · \($0.cityTag)", false)
            }
        rows.append((
            id: "current-user",
            name: displayLearnerName,
            avatar: learnerState.playProfile.avatarId,
            frame: learnerState.playProfile.avatarFrameId,
            xp: learnerState.playProfile.totalXP,
            tag: "\(myRank.divisionTitle) · Deutsch \(courseLevel.rawValue)",
            isUser: true
        ))
        rows.sort { lhs, rhs in
            if lhs.xp != rhs.xp { return lhs.xp > rhs.xp }
            if lhs.isUser != rhs.isUser { return lhs.isUser }
            return lhs.name < rhs.name
        }
        return rows.enumerated().map { idx, item in
            LeagueStandingRow(
                id: item.id,
                rank: idx + 1,
                name: item.name,
                avatarId: item.avatar,
                avatarFrameId: item.frame,
                weeklyXP: item.xp,
                tag: item.tag,
                isCurrentUser: item.isUser
            )
        }
    }

    public var currentLeagueRank: Int {
        sortedLeagueStandings().first(where: \.isCurrentUser)?.rank ?? 1
    }

    public var rivalPasscode: String {
        let cleaned = displayLearnerName
            .unicodeScalars
            .filter { CharacterSet.alphanumerics.contains($0) }
            .map(String.init)
            .joined()
            .prefix(8)
            .uppercased()
        let slug = cleaned.isEmpty ? "LEARNER" : String(cleaned)
        return "LV-\(slug)-\(courseLevel.rawValue)-\(learnerState.playProfile.weeklyXP)XP"
    }

    @discardableResult
    public func simulateLeagueCohortTick() -> String? {
        guard !learnerState.playProfile.leagueRivals.isEmpty else { return nil }
        let idx = Int.random(in: 0..<learnerState.playProfile.leagueRivals.count)
        learnerState.playProfile.leagueRivals[idx].weeklyXP += 15
        let name = learnerState.playProfile.leagueRivals[idx].name
        persistLearnerState()
        return name
    }

    public var passedExamHistory: [ExamAttemptRecord] {
        learnerState.examHistory.filter(\.passed)
    }

    public func recordAISession(_ session: AISessionRecord) {
        learnerState.aiSessionHistory.insert(session, at: 0)
        if learnerState.aiSessionHistory.count > 60 {
            learnerState.aiSessionHistory = Array(learnerState.aiSessionHistory.prefix(60))
        }
        touchStudyDay()
        appendActivity(
            StudyActivityEntry(
                type: "ai-session",
                languageId: session.languageId,
                level: session.level,
                title: "AI \(session.skill.shortName) Coach (\(session.level.rawValue))",
                detail: "\(session.provider) · \(session.summary)",
                score: session.score
            )
        )
        persistLearnerState()
    }

    public func studyStreak(referenceDate: Date = Date()) -> Int {
        guard !learnerState.studyDays.isEmpty else { return 0 }
        let daySet = Set(learnerState.studyDays)
        let cal = Calendar(identifier: .gregorian)
        var cursor = referenceDate

        let hasStreakShield = learnerState.playProfile.avatarId == .flamePhoenix
        let currentWeekKey = CloudSyncService.isoWeekKey(for: referenceDate)
        var shieldAvailable = hasStreakShield && learnerState.playProfile.lastStreakShieldWeekISO != currentWeekKey

        if !daySet.contains(Self.todayKey(from: cursor)) {
            if let yesterday = cal.date(byAdding: .day, value: -1, to: cursor),
               daySet.contains(Self.todayKey(from: yesterday)) {
                cursor = yesterday
            } else if shieldAvailable,
                      let twoDaysAgo = cal.date(byAdding: .day, value: -2, to: cursor),
                      daySet.contains(Self.todayKey(from: twoDaysAgo)) {
                // Flame Phoenix Streak Shield bridges a single missed day once per week
                shieldAvailable = false
                cursor = twoDaysAgo
            } else {
                return 0
            }
        }

        var streak = 0
        while true {
            if daySet.contains(Self.todayKey(from: cursor)) {
                streak += 1
                guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { break }
                cursor = prev
            } else if shieldAvailable,
                      let prev = cal.date(byAdding: .day, value: -1, to: cursor),
                      daySet.contains(Self.todayKey(from: prev)) {
                shieldAvailable = false
                cursor = prev
            } else {
                break
            }
        }
        return streak
    }

    public func skillAverages(languageId: String = "all") -> [SkillType: (average: Int, samples: Int)] {
        var sums: [SkillType: Int] = [:]
        var counts: [SkillType: Int] = [:]

        for attempt in learnerState.examHistory {
            if languageId != "all" && attempt.languageId != languageId { continue }
            for skill in SkillType.allCases {
                if let s = attempt.skills[skill.rawValue] {
                    sums[skill, default: 0] += s.score
                    counts[skill, default: 0] += 1
                }
            }
        }

        for pre in learnerState.preTestHistory {
            if languageId != "all" && pre.languageId != languageId { continue }
            for skill in SkillType.allCases {
                if let s = pre.skillScores[skill.rawValue] {
                    sums[skill, default: 0] += s
                    counts[skill, default: 0] += 1
                }
            }
        }

        var result: [SkillType: (average: Int, samples: Int)] = [:]
        for skill in SkillType.allCases {
            let count = counts[skill, default: 0]
            let avg = count > 0 ? Int((Double(sums[skill, default: 0]) / Double(count)).rounded()) : 0
            result[skill] = (avg, count)
        }
        return result
    }

    public func exportProgressJSON() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(learnerState),
              let str = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return str
    }

    public func importProgressJSON(_ json: String) throws {
        guard let data = json.data(using: .utf8) else {
            throw NSError(domain: "LinguaVerve", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid UTF-8 JSON"])
        }
        struct Wrapper: Decodable { let state: LearnerProgressState }
        if let wrapped = try? JSONDecoder().decode(Wrapper.self, from: data) {
            self.learnerState = wrapped.state
        } else {
            self.learnerState = try JSONDecoder().decode(LearnerProgressState.self, from: data)
        }
        rebuildLearnerIndices()
        persistLearnerState()
    }

    public func importProgressFile(from url: URL) throws {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }
        let restored = try backupManager.loadState(from: url)
        self.learnerState = restored
        rebuildLearnerIndices()
        persistLearnerState()
    }

    public func restoreLatestLocalBackup() throws {
        guard let restored = backupManager.loadLatestSnapshot() else {
            throw NSError(
                domain: "LinguaVerve",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "No local backup file found yet."]
            )
        }
        self.learnerState = restored
        rebuildLearnerIndices()
        persistLearnerState(writeLocalBackup: false)
    }

    public func resetLearnerProgress() {
        self.learnerState = LearnerProgressState()
        rebuildLearnerIndices()
        persistLearnerState(writeLocalBackup: false)
    }

    // MARK: - Cross-Workspace Navigation Shortcuts

    public func openCourse(languageId: String, level: CEFRLevel) {
        self.courseLanguageId = LearningLanguage.normalize(languageId)
        self.courseLevel = level
        self.activeLessonModuleId = nil
        self.activeWorkspace = .courses
    }

    public func openUnitLesson(moduleId: String, languageId: String, level: CEFRLevel) {
        self.courseLanguageId = LearningLanguage.normalize(languageId)
        self.courseLevel = level
        self.activeLessonModuleId = moduleId
        self.activeWorkspace = .courses
    }

    public func closeUnitLesson() {
        self.activeLessonModuleId = nil
    }

    public func openExamSimulator(languageId: String, level: CEFRLevel) {
        self.courseLanguageId = LearningLanguage.normalize(languageId)
        self.examTargetLevel = level
        self.activeWorkspace = .simulator
    }

    public func openAICoach(languageId: String, level: CEFRLevel, skill: SkillType, seedPrompt: String = "") {
        self.courseLanguageId = LearningLanguage.normalize(languageId)
        self.aiCoachLevel = level
        self.aiCoachSkill = skill
        self.aiCoachSeedPrompt = seedPrompt
        self.activeWorkspace = .aiCoach
    }

    // MARK: - Field Manual Tips Filtering & Bookmarks

    public var filteredTips: [TipItem] {
        Self.filterTips(
            tips: bundle.tips,
            languageId: activeLanguageId,
            level: activeLevel,
            category: selectedCategory,
            searchQuery: searchQuery,
            bookmarkedIds: bookmarkedIds,
            masteredIds: masteredIds,
            viewMode: viewMode
        )
    }

    public static func filterTips(
        tips: [TipItem],
        languageId: String = "all",
        level: String = "ALL",
        category: String = "all",
        searchQuery: String = "",
        bookmarkedIds: Set<String> = [],
        masteredIds: Set<String> = [],
        viewMode: ViewModeFilter = .all
    ) -> [TipItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return tips.filter { tip in
            if languageId != "all" {
                if tip.languageId != languageId && tip.languageId != "meta" {
                    return false
                }
            }
            if level != "ALL" {
                if tip.level != level && tip.level != "ALL" {
                    return false
                }
            }
            if category != "all" {
                if tip.category.rawValue != category {
                    return false
                }
            }
            switch viewMode {
            case .all: break
            case .saved:
                if !bookmarkedIds.contains(tip.id) { return false }
            case .mastered:
                if !masteredIds.contains(tip.id) { return false }
            }
            if !q.isEmpty {
                let matchesTitle = tip.title.lowercased().contains(q)
                let matchesSummary = tip.summary.lowercased().contains(q)
                let matchesRule = tip.goldenRule.lowercased().contains(q)
                let matchesTags = tip.tags.contains { $0.lowercased().contains(q) }
                let matchesTactics = tip.tactics.contains { $0.lowercased().contains(q) }
                if !matchesTitle && !matchesSummary && !matchesRule && !matchesTags && !matchesTactics {
                    return false
                }
            }
            return true
        }
    }

    public func filteredFalseFriends(query: String = "", languageId: String = "all") -> [FalseFriendItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return bundle.falseFriends.filter { item in
            if languageId != "all" && item.languageId != languageId {
                return false
            }
            if q.isEmpty { return true }
            return item.word.lowercased().contains(q)
                || item.confusedWith.lowercased().contains(q)
                || item.actualMeaning.lowercased().contains(q)
                || item.memoryHack.lowercased().contains(q)
        }
    }

    public var tipsCountByLevel: [String: Int] {
        var counts: [String: Int] = ["ALL": 0]
        for tip in bundle.tips {
            if activeLanguageId != "all" && tip.languageId != activeLanguageId && tip.languageId != "meta" {
                continue
            }
            counts["ALL", default: 0] += 1
            counts[tip.level, default: 0] += 1
        }
        return counts
    }

    public var hasActiveFilters: Bool {
        activeLevel != "ALL" || selectedCategory != "all" || !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewMode != .all
    }

    public func resetFilters() {
        activeLevel = "ALL"
        selectedCategory = "all"
        searchQuery = ""
        viewMode = .all
    }

    public func toggleBookmark(_ id: String) {
        if bookmarkedIds.contains(id) {
            bookmarkedIds.remove(id)
        } else {
            bookmarkedIds.insert(id)
        }
        defaults.set(Array(bookmarkedIds), forKey: bookmarksKey)
    }

    public func toggleMastered(_ id: String) -> Bool {
        let nowMastered: Bool
        if masteredIds.contains(id) {
            masteredIds.remove(id)
            nowMastered = false
        } else {
            masteredIds.insert(id)
            nowMastered = true
        }
        defaults.set(Array(masteredIds), forKey: masteredKey)
        return nowMastered
    }

    public func isBookmarked(_ id: String) -> Bool {
        bookmarkedIds.contains(id)
    }

    public func isMastered(_ id: String) -> Bool {
        masteredIds.contains(id)
    }

    public func randomTip(for languageId: String? = nil) -> TipItem? {
        let lang = languageId ?? activeLanguageId
        let pool = lang != "all"
            ? bundle.tips.filter { $0.languageId == lang || $0.languageId == "meta" }
            : bundle.tips
        return pool.randomElement() ?? bundle.tips.first
    }

    public func language(for id: String) -> LanguageItem? {
        bundle.languages.first { $0.id == id }
    }

    public func levelDetail(for levelId: String) -> LevelDetail? {
        bundle.levels.first { $0.id.rawValue == levelId }
    }

    public static func calculateDiagnosticLevel(answers: [String: CEFRLevel]) -> CEFRLevel {
        guard !answers.isEmpty else { return .A1 }
        let sum = answers.values.reduce(0) { $0 + $1.numericRank }
        let avg = Int((Double(sum) / Double(answers.count)).rounded())
        return CEFRLevel.fromRank(avg)
    }

    // MARK: - Software Updates (GitHub Releases)

    public var isUpdateAvailable: Bool {
        availableUpdate != nil
    }

    public var shouldShowUpdateBanner: Bool {
        availableUpdate != nil && !isUpdateBannerDismissed
    }

    @MainActor
    public func checkForUpdates(manual: Bool = false) async {
        guard !isCheckingForUpdates else { return }
        if !manual && !autoCheckForUpdates {
            return
        }

        isCheckingForUpdates = true
        updateCheckError = nil
        defer { isCheckingForUpdates = false }

        do {
            let outcome = try await updateService.checkForUpdates(
                currentVersion: currentAppVersion,
                etag: cachedReleaseETag,
                force: manual || latestReleaseURL == nil
            )
            lastUpdateCheckDate = Date()

            switch outcome {
            case .notModified(let etag):
                if let etag { cachedReleaseETag = etag }
                if manual { isUpdateSheetPresented = true }

            case .upToDate(_, let latestVersion, let releaseName, let releaseNotes, let releaseURL, _, let asset, let etag):
                availableUpdate = nil
                latestKnownVersion = latestVersion
                latestReleaseName = releaseName
                latestReleaseNotes = releaseNotes
                latestReleaseURL = releaseURL
                latestReleaseAsset = asset
                if let etag { cachedReleaseETag = etag }
                if manual { isUpdateSheetPresented = true }

            case .updateAvailable(let update):
                availableUpdate = update
                latestKnownVersion = update.latestVersion
                latestReleaseName = update.releaseName
                latestReleaseNotes = update.releaseNotes
                latestReleaseURL = update.releaseURL
                latestReleaseAsset = update.asset
                latestChecksumsAsset = update.checksumsAsset
                if let etag = update.etag { cachedReleaseETag = etag }
                isUpdateBannerDismissed = false
                if manual { isUpdateSheetPresented = true }
            }
        } catch {
            updateCheckError = error.localizedDescription
            if manual { isUpdateSheetPresented = true }
        }
    }

    /// Runs an initial GitHub Releases check on launch (when auto-check is enabled)
    /// and re-checks periodically while the app stays open.
    @MainActor
    public func startPeriodicUpdateChecks(intervalSeconds: TimeInterval = 6 * 3600) async {
        if autoCheckForUpdates && lastUpdateCheckDate == nil {
            await checkForUpdates(manual: false)
        }
        let sleepNs = UInt64(max(60, intervalSeconds) * 1_000_000_000)
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: sleepNs)
            guard !Task.isCancelled else { break }
            if autoCheckForUpdates {
                await checkForUpdates(manual: false)
            }
        }
    }

    @MainActor
    public func downloadUpdate() async {
        switch updateDownloadState {
        case .downloading, .verifying, .installing:
            return
        case .idle, .ready, .failed:
            break
        }

        if availableUpdate == nil && latestReleaseAsset == nil {
            await checkForUpdates(manual: false)
        }

        let targetAsset = availableUpdate?.asset ?? latestReleaseAsset
        guard let asset = targetAsset else {
            let msg = "No native macOS download asset found on the latest release. Opening GitHub Releases page."
            updateDownloadState = .failed(msg)
            openReleasePage()
            return
        }

        updateDownloadState = .downloading(progress: 0)
        do {
            let fileURL = try await updateService.downloadAsset(
                from: asset.browser_download_url,
                assetName: asset.name
            ) { [weak self] pct in
                Task { @MainActor in
                    guard let self else { return }
                    if case .downloading = self.updateDownloadState {
                        self.updateDownloadState = .downloading(progress: pct)
                    }
                }
            }

            let checksumsAsset = availableUpdate?.checksumsAsset ?? latestChecksumsAsset
            if checksumsAsset != nil {
                updateDownloadState = .verifying
                _ = try await updateService.verifyChecksum(
                    of: fileURL,
                    assetName: asset.name,
                    checksumsAsset: checksumsAsset
                )
            }

            updateDownloadState = .ready(fileURL: fileURL)
        } catch {
            updateDownloadState = .failed(error.localizedDescription)
        }
    }

    /// Downloads the latest GitHub Release artifact, verifies its SHA-256 checksum,
    /// spawns the detached updater helper, and closes the current app to apply the update & relaunch.
    @MainActor
    public func downloadAndInstallUpdate() async {
        await downloadUpdate()
        if case .ready = updateDownloadState {
            installReadyUpdate()
        }
    }

    #if os(macOS)
    /// Dismisses any attached window-modal sheets (which otherwise silently block `NSApp.terminate`),
    /// requests clean termination, and arms a short `exit(0)` failsafe so a detached updater never stalls.
    @MainActor
    public static func terminateMacOSAppCleanly(forceExitAfterSeconds: TimeInterval? = 1.0) {
        let app = NSApplication.shared
        for window in app.windows {
            if let sheet = window.attachedSheet {
                window.endSheet(sheet)
                sheet.orderOut(nil)
            }
            if window.isSheet {
                window.orderOut(nil)
            }
        }
        if app.modalWindow != nil {
            app.abortModal()
        }
        app.terminate(nil)
        if let delay = forceExitAfterSeconds {
            DispatchQueue.main.asyncAfter(deadline: .now() + max(0.2, delay)) {
                exit(0)
            }
        }
    }
    #endif

    @MainActor
    public func installReadyUpdate() {
        guard case .ready(let fileURL) = updateDownloadState else { return }
        #if os(macOS)
        do {
            updateDownloadState = .installing
            flushAllBeforeTermination()
            try updateService.installAndRelaunch(
                downloadedFile: fileURL,
                currentBundlePath: Bundle.main.bundlePath,
                parentPID: ProcessInfo.processInfo.processIdentifier
            )
            // Dismiss the modal update sheet before terminating so AppKit never blocks `NSApp.terminate(nil)`.
            isUpdateSheetPresented = false
            if terminationDelayMs == 0 {
                terminateAppHandler()
            } else {
                let delayNs = terminationDelayMs * 1_000_000
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: delayNs)
                    self?.terminateAppHandler()
                }
            }
        } catch {
            updateDownloadState = .failed(error.localizedDescription)
        }
        #else
        openReleasePage()
        #endif
    }

    public func dismissUpdateBanner() {
        isUpdateBannerDismissed = true
    }

    public func openReleasePage() {
        let urlString = availableUpdate?.releaseURL
            ?? latestReleaseURL
            ?? UpdateService.releasesPageURL.absoluteString
        let resolvedURL: URL = {
            if UpdateService.isAllowedReleasePageURL(urlString), let url = URL(string: urlString) {
                return url
            }
            return UpdateService.releasesPageURL
        }()

        #if os(macOS)
        NSWorkspace.shared.open(resolvedURL)
        #elseif canImport(UIKit)
        DispatchQueue.main.async {
            UIApplication.shared.open(resolvedURL)
        }
        #endif
    }

    // MARK: - Learning Hours Active-Time Tracker & Analytics (Issue #1)

    /// Starts tracking a foreground learning session. Any existing active session is cleanly flushed first so time is never double-counted.
    @discardableResult
    public func beginLearningSession(
        activity: StudyActivityKind,
        languageId: String? = nil,
        cefrLevel: CEFRLevel? = nil,
        now: Date = Date(),
        uptime: TimeInterval = ProcessInfo.processInfo.systemUptime
    ) -> UUID {
        if let existing = activeStudySession {
            endLearningSession(token: existing.token, now: now, uptime: uptime)
        }
        let token = UUID()
        let resolvedLang = LearningLanguage.normalize(languageId ?? courseLanguageId)
        activeStudySession = ActiveStudySessionState(
            token: token,
            sessionId: token.uuidString,
            activityKind: activity,
            languageId: resolvedLang,
            cefrLevel: cefrLevel,
            startedAt: now,
            startedUptime: uptime,
            accumulatedSeconds: 0,
            lastFlushedSeconds: 0,
            lastTickUptime: uptime,
            lastInteractionUptime: uptime,
            isPaused: false,
            accuracyPercent: nil,
            xpEarned: 0
        )
        activeStudyActivityKind = activity
        liveStudySessionSeconds = 0
        return token
    }

    /// Advances the active session using monotonic uptime, respecting the 3-minute idle timeout.
    public func tickLearningSession(
        now: Date? = nil,
        uptime: TimeInterval = ProcessInfo.processInfo.systemUptime,
        calendar: Calendar = .current
    ) {
        guard var session = activeStudySession, !session.isPaused else { return }
        let delta = max(0, uptime - session.lastTickUptime)
        guard delta > 0 else { return }

        // Cap any single delta to the idle window so unexpected stalls never inflate hours
        let idleAge = max(0, uptime - session.lastInteractionUptime)
        if idleAge <= Self.learningSessionIdleTimeoutSeconds {
            session.accumulatedSeconds += min(delta, Self.learningSessionIdleTimeoutSeconds)
        } else {
            let activeBeforeIdle = max(0, (session.lastInteractionUptime + Self.learningSessionIdleTimeoutSeconds) - session.lastTickUptime)
            session.accumulatedSeconds += min(delta, activeBeforeIdle)
            session.isPaused = true
        }
        session.lastTickUptime = uptime
        activeStudySession = session
        liveStudySessionSeconds = Int(session.accumulatedSeconds)

        // Crash-safe periodic checkpoint every 60 active seconds (upserts same sessionId in place)
        if Int(session.accumulatedSeconds) - session.lastFlushedSeconds >= 60 {
            let checkpointDate = now ?? session.startedAt.addingTimeInterval(max(0, uptime - session.startedUptime))
            checkpointActiveLearningSession(now: checkpointDate, calendar: calendar)
        }
    }

    /// Records a learner interaction (tap, keypress, audio play, answer check), resuming automatically if idle-paused.
    public func recordLearningInteraction(
        now: Date? = nil,
        uptime: TimeInterval = ProcessInfo.processInfo.systemUptime,
        calendar: Calendar = .current
    ) {
        guard var session = activeStudySession else { return }
        if !session.isPaused {
            tickLearningSession(now: now, uptime: uptime, calendar: calendar)
            session = activeStudySession ?? session
        } else {
            session.isPaused = false
            session.lastTickUptime = uptime
        }
        session.lastInteractionUptime = uptime
        activeStudySession = session
    }

    /// Pauses accumulation immediately when the app backgrounds, resigns active, or screen sleeps,
    /// and checkpoints any accumulated >= 15s progress to disk so background termination never loses data.
    public func pauseLearningSession(
        now: Date? = nil,
        uptime: TimeInterval = ProcessInfo.processInfo.systemUptime,
        calendar: Calendar = .current
    ) {
        guard var session = activeStudySession else {
            flushPersistence()
            return
        }
        let resolvedNow = now ?? session.startedAt.addingTimeInterval(max(0, uptime - session.startedUptime))
        if !session.isPaused {
            tickLearningSession(now: resolvedNow, uptime: uptime, calendar: calendar)
            session = activeStudySession ?? session
            session.isPaused = true
            session.lastTickUptime = uptime
            activeStudySession = session
        }
        checkpointActiveLearningSession(now: resolvedNow, calendar: calendar)
        flushPersistence()
    }

    /// Upserts the currently active learning session in place (by `sessionId`) without ending it,
    /// ensuring even a sudden crash or force-quit loses zero completed minutes.
    public func checkpointActiveLearningSession(
        now: Date = Date(),
        calendar: Calendar = .current
    ) {
        guard var session = activeStudySession else { return }
        let activeSeconds = Int(session.accumulatedSeconds.rounded())
        guard activeSeconds >= Self.minimumPersistedSessionSeconds,
              activeSeconds > session.lastFlushedSeconds else { return }

        upsertSessionEntries(
            for: session,
            activeSeconds: activeSeconds,
            endedAt: now,
            calendar: calendar
        )
        session.lastFlushedSeconds = activeSeconds
        activeStudySession = session
        touchStudyDay()
        persistLearnerState()
    }

    /// Synchronously flushes any active learning session and pending persistence writes before app termination.
    public func flushAllBeforeTermination(
        now: Date = Date(),
        uptime: TimeInterval = ProcessInfo.processInfo.systemUptime,
        calendar: Calendar = .current
    ) {
        if let current = activeStudySession {
            endLearningSession(token: current.token, now: now, uptime: uptime, calendar: calendar)
        }
        flushPersistence()
        defaults.synchronize()
    }

    /// Resumes accumulation when the app returns to the foreground without counting backgrounded time.
    public func resumeLearningSession(uptime: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard var session = activeStudySession else { return }
        session.isPaused = false
        session.lastTickUptime = uptime
        session.lastInteractionUptime = uptime
        activeStudySession = session
    }

    /// Attaches an outcome accuracy (0–100) and/or XP reward to the active session before it flushes.
    public func recordLearningSessionOutcome(accuracyPercent: Int? = nil, xpEarned: Int = 0) {
        guard var session = activeStudySession else { return }
        if let acc = accuracyPercent {
            let clamped = min(100, max(0, acc))
            if let existing = session.accuracyPercent {
                session.accuracyPercent = (existing + clamped) / 2
            } else {
                session.accuracyPercent = clamped
            }
        }
        session.xpEarned += max(0, xpEarned)
        activeStudySession = session
    }

    /// Ends and flushes the matching active session if it meets the 15-second minimum threshold.
    public func endLearningSession(
        token: UUID? = nil,
        now: Date = Date(),
        uptime: TimeInterval = ProcessInfo.processInfo.systemUptime,
        calendar: Calendar = .current
    ) {
        guard let current = activeStudySession else { return }
        if let token, current.token != token { return }

        if !current.isPaused {
            tickLearningSession(now: now, uptime: uptime, calendar: calendar)
        }
        let finalSession = activeStudySession ?? current
        activeStudySession = nil
        activeStudyActivityKind = nil
        liveStudySessionSeconds = 0

        let activeSeconds = Int(finalSession.accumulatedSeconds.rounded())
        guard activeSeconds >= Self.minimumPersistedSessionSeconds else { return }

        upsertSessionEntries(
            for: finalSession,
            activeSeconds: activeSeconds,
            endedAt: now,
            calendar: calendar
        )
        let compacted = LearningPatternAnalyzer.compactOldSessions(
            sessions: learnerState.studyTimeSessions,
            rollups: learnerState.dailyStudyRollups,
            retentionDays: 90,
            referenceDate: now,
            calendar: calendar
        )
        learnerState.studyTimeSessions = compacted.sessions
        learnerState.dailyStudyRollups = compacted.rollups
        touchStudyDay()
        persistLearnerState()
    }

    private func upsertSessionEntries(
        for session: ActiveStudySessionState,
        activeSeconds: Int,
        endedAt: Date,
        calendar: Calendar
    ) {
        let splitEntries = LearningPatternAnalyzer.splitAcrossMidnight(
            startedAt: session.startedAt,
            endedAt: endedAt,
            activeSeconds: activeSeconds,
            activityKind: session.activityKind,
            languageId: session.languageId,
            cefrLevel: session.cefrLevel,
            accuracyPercent: session.accuracyPercent,
            xpEarned: session.xpEarned,
            calendar: calendar
        )
        guard !splitEntries.isEmpty else { return }

        // Remove any prior checkpoint entries for this same live session before inserting updated entries
        let prefix = "\(session.sessionId)::"
        learnerState.studyTimeSessions.removeAll { $0.id == session.sessionId || $0.id.hasPrefix(prefix) }

        let keyedEntries: [StudyTimeSession] = splitEntries.enumerated().map { idx, entry in
            StudyTimeSession(
                id: splitEntries.count == 1 ? session.sessionId : "\(prefix)\(idx)",
                startedAt: entry.startedAt,
                endedAt: entry.endedAt,
                dayKey: entry.dayKey,
                activeSeconds: entry.activeSeconds,
                activityKind: entry.activityKind,
                languageId: entry.languageId,
                cefrLevel: entry.cefrLevel,
                accuracyPercent: entry.accuracyPercent,
                xpEarned: entry.xpEarned
            )
        }
        learnerState.studyTimeSessions.append(contentsOf: keyedEntries)
    }

    /// Updates the user's personalized daily learning goal (in minutes) and persists locally.
    public func setDailyLearningGoal(minutes: Int) {
        let clamped = max(5, min(240, minutes))
        guard learnerState.dailyLearningGoalMinutes != clamped else { return }
        learnerState.dailyLearningGoalMinutes = clamped
        persistLearnerState()
    }

    /// Computes unified CEFR completion % for a language's Play Path level.
    public func playLevelCompletionPercent(for level: CEFRLevel, languageId: String) -> Int {
        let topics = playTopics(for: level, languageId: languageId)
        let coreLessons = topics.flatMap { $0.lessons.filter { $0.kind != .bonusChest } }
        guard !coreLessons.isEmpty else { return 0 }
        let completed = coreLessons.filter { isPlayLessonCompleted($0.id) || subLessonProgress(for: $0.id) >= 1 }.count
        return Int((Double(completed) / Double(coreLessons.count) * 100.0).rounded())
    }

    /// Computes a unified Next Milestone & Play Path Mastery snapshot for Issue #7 (`1B / 2A / 3A`).
    public func progressMilestoneSnapshot(
        languageId: String? = nil,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> ProgressMilestoneSnapshot {
        let requested = languageId ?? courseLanguageId
        let normLang = requested == "all" ? LearningLanguage.normalize(courseLanguageId) : LearningLanguage.normalize(requested)
        let topicsForActive = playTopics(for: courseLevel, languageId: normLang)

        let levelBreakdown: [CEFRLevelUnifiedProgress] = CEFRLevel.allCases.map { lvl in
            let playPct = playLevelCompletionPercent(for: lvl, languageId: normLang)
            let classicPct = course(for: normLang, level: lvl).map { courseCompletionPercent(for: $0) } ?? 0
            return CEFRLevelUnifiedProgress(level: lvl, playPathPercent: playPct, classicCoursePercent: classicPct)
        }

        let hoursSnap = learningAnalyticsSnapshot(languageId: normLang, referenceDate: referenceDate, calendar: calendar)
        let activeDays = Set(learnerState.studyDays).union(learnerState.studyTimeSessions.map(\.dayKey)).count

        return LearningMilestoneAnalyzer.analyze(
            languageId: normLang,
            activeLevel: courseLevel,
            topicsForActiveLevel: topicsForActive,
            levelBreakdown: levelBreakdown,
            profile: learnerState.playProfile,
            effectiveStreak: studyStreak(referenceDate: referenceDate),
            activeStudyDays: activeDays,
            todayMinutes: hoursSnap.todayMinutes,
            dailyGoalMinutes: hoursSnap.dailyGoalMinutes,
            unresolvedMistakesCount: playMistakes(for: normLang).count,
            studySessions: learnerState.studyTimeSessions,
            examHistory: learnerState.examHistory,
            subStepLookup: { [weak self] id in self?.subLessonProgress(for: id) ?? 0 },
            isLessonCompleted: { [weak self] id in self?.isPlayLessonCompleted(id) ?? false }
        )
    }

    /// Computes a fresh pattern-analysis & smart-suggestion snapshot from local history, 4-skill diagnostics, and unflushed live seconds.
    public func learningAnalyticsSnapshot(
        languageId: String? = nil,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> LearningAnalyticsSnapshot {
        let effectiveLang = languageId ?? courseLanguageId
        let normLang = effectiveLang == "all" ? "all" : LearningLanguage.normalize(effectiveLang)
        let skillLang = normLang == "all" ? "all" : normLang
        let mistakesCount = normLang == "all"
            ? learnerState.playProfile.mistakesBank.count
            : playMistakes(for: normLang).count
        let readyGoldCount = playReadyForGoldLessonCount(languageId: normLang, level: normLang == "all" ? nil : courseLevel)
        let unflushedLiveSeconds = max(0, liveStudySessionSeconds - (activeStudySession?.lastFlushedSeconds ?? 0))
        return LearningPatternAnalyzer.analyze(
            sessions: learnerState.studyTimeSessions,
            rollups: learnerState.dailyStudyRollups,
            dailyGoalMinutes: learnerState.dailyLearningGoalMinutes,
            liveSessionSeconds: unflushedLiveSeconds,
            liveActivityKind: activeStudyActivityKind,
            skillAverages: skillAverages(languageId: skillLang),
            currentCEFRLevel: courseLevel,
            languageId: normLang,
            unresolvedMistakesCount: mistakesCount,
            readyForGoldCount: readyGoldCount,
            referenceDate: referenceDate,
            calendar: calendar
        )
    }

    /// Counts Play Path lessons currently at `2/3 Practice` (one step from `3/3 Gold` mastery).
    public func playReadyForGoldLessonCount(languageId: String = "all", level: CEFRLevel? = nil) -> Int {
        let normLang = languageId == "all" ? nil : LearningLanguage.normalize(languageId)
        let targetLevels = level.map { [$0] } ?? CEFRLevel.allCases
        let targetLanguages = normLang.map { [$0] } ?? LearningLanguage.allCases.map(\.rawValue)
        var count = 0
        for lang in targetLanguages {
            for lvl in targetLevels {
                for topic in playTopics(for: lvl, languageId: lang) {
                    for lesson in topic.lessons where lesson.kind != .bonusChest {
                        if subLessonProgress(for: lesson.id) == 2 {
                            count += 1
                        }
                    }
                }
            }
        }
        return count
    }

    /// Routes one-click Smart Suggestion CTAs directly to the recommended workspace and skill focus.
    public func navigateToSuggestion(_ suggestion: LearningSuggestion) {
        if let targetSkill = suggestion.targetSkill, suggestion.actionTarget == .aiCoach {
            aiCoachSkill = targetSkill
            aiCoachLevel = courseLevel
        }
        navigateToSuggestionTarget(suggestion.actionTarget)
    }

    /// Routes one-click Smart Suggestion CTAs directly to the recommended workspace.
    public func navigateToSuggestionTarget(_ target: SuggestionActionTarget) {
        switch target {
        case .playPath:
            courseWorkspaceMode = .playPath
            activeWorkspace = .courses
        case .practiceHub:
            courseWorkspaceMode = .practice
            activeWorkspace = .courses
        case .classicCourses:
            courseWorkspaceMode = .classic
            activeWorkspace = .courses
        case .aiCoach:
            activeWorkspace = .aiCoach
        case .examSimulator:
            activeWorkspace = .simulator
        case .preTest:
            activeWorkspace = .pretest
        case .resources:
            activeWorkspace = .resources
        case .fieldManual:
            activeWorkspace = .manual
        }
    }

    // MARK: - Learning Resources Library (Issue #2 — Local-First + JSON Backup)

    public enum ResourceValidationError: LocalizedError, Equatable {
        case emptyTitle
        case invalidHTTPSURL

        public var errorDescription: String? {
            switch self {
            case .emptyTitle:
                return "Please enter a title for your study material."
            case .invalidHTTPSURL:
                return "Please enter a valid https:// link (for example, a YouTube or web article URL)."
            }
        }
    }

    /// Returns all custom + curated learning resources for the requested language (German first).
    public func allLearningResources(languageId: String = "german") -> [LearningResourceItem] {
        let custom = learnerState.customResources.filter { $0.languageId.lowercased() == languageId.lowercased() }
        let curated = GermanLearningResourcesCatalog.curatedResources(for: languageId)
        return custom + curated
    }

    /// Contextually recommends matching videos/materials for a Play Path Topic Guidebook.
    public func recommendedResources(for topic: PlayTopicUnit, limit: Int = 2) -> [LearningResourceItem] {
        GermanLearningResourcesCatalog.recommendedResources(
            for: topic,
            customResources: learnerState.customResources,
            limit: limit
        )
    }

    /// Returns the persisted bookmark/completed/notes record for a resource.
    public func resourceRecord(for resourceId: String) -> ResourceUserRecord {
        learnerState.resourceRecords[resourceId] ?? ResourceUserRecord()
    }

    public func toggleResourceBookmark(_ resourceId: String) {
        var record = resourceRecord(for: resourceId)
        record.isBookmarked.toggle()
        learnerState.resourceRecords[resourceId] = record
        persistLearnerState()
    }

    public func toggleResourceCompleted(_ resourceId: String) {
        var record = resourceRecord(for: resourceId)
        record.isCompleted.toggle()
        learnerState.resourceRecords[resourceId] = record
        if record.isCompleted {
            touchStudyDay()
        }
        persistLearnerState()
    }

    public func setResourceNotes(_ notes: String, for resourceId: String) {
        var record = resourceRecord(for: resourceId)
        record.personalNotes = notes
        learnerState.resourceRecords[resourceId] = record
        persistLearnerState()
    }

    public func markResourceOpened(_ resourceId: String) {
        var record = resourceRecord(for: resourceId)
        record.lastOpenedAt = Date()
        learnerState.resourceRecords[resourceId] = record
        persistLearnerState()
    }

    public func setLastPlayedEpisode(_ videoId: String, for resourceId: String) {
        var record = resourceRecord(for: resourceId)
        guard record.lastEpisodeVideoId != videoId else { return }
        record.lastEpisodeVideoId = videoId
        record.lastOpenedAt = Date()
        learnerState.resourceRecords[resourceId] = record
        persistLearnerState()
    }

    public func toggleEpisodeWatched(_ videoId: String, for resourceId: String, totalEpisodes: Int = 0) {
        var record = resourceRecord(for: resourceId)
        if let idx = record.watchedEpisodeIds.firstIndex(of: videoId) {
            record.watchedEpisodeIds.remove(at: idx)
        } else {
            record.watchedEpisodeIds.append(videoId)
            touchStudyDay()
        }
        if totalEpisodes > 0 && record.watchedEpisodeIds.count >= totalEpisodes {
            record.isCompleted = true
        }
        learnerState.resourceRecords[resourceId] = record
        persistLearnerState()
    }

    /// Validates and saves a custom HTTPS YouTube video, podcast, or web material locally.
    @discardableResult
    public func addCustomLinkResource(
        title: String,
        provider: String = "My Library",
        summary: String = "",
        cefrLevel: CEFRLevel,
        format: LearningResourceFormat,
        urlString: String,
        languageId: String = "german"
    ) -> Result<LearningResourceItem, ResourceValidationError> {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return .failure(.emptyTitle) }
        guard let validURL = LearningResourceURLValidator.sanitizedHTTPSURL(from: urlString) else {
            return .failure(.invalidHTTPSURL)
        }

        let cleanProvider = provider.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanSummary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        let ytId = LearningResourceURLValidator.extractYouTubeVideoID(from: validURL.absoluteString)
        let ytPlaylistId = LearningResourceURLValidator.extractYouTubePlaylistID(from: validURL.absoluteString)
        let isYouTube = ytId != nil || ytPlaylistId != nil
        let effectiveFormat: LearningResourceFormat = isYouTube ? .video : format
        let host = validURL.host ?? "Web"

        let item = LearningResourceItem(
            languageId: languageId,
            title: cleanTitle,
            provider: cleanProvider.isEmpty ? (isYouTube ? "YouTube · My Library" : host) : cleanProvider,
            summary: cleanSummary.isEmpty ? "Saved to your personal \(LearningLanguage.from(languageId).name) library and backed up in local JSON snapshots." : cleanSummary,
            cefrLevel: cefrLevel,
            cefrRangeLabel: cefrLevel.rawValue,
            format: effectiveFormat,
            skills: effectiveFormat == .video ? [.listening, .vocabulary] : [.reading, .grammar],
            durationLabel: ytPlaylistId != nil && ytId == nil ? "YouTube · Playlist" : (isYouTube ? "YouTube · Custom" : "Web Link"),
            urlString: validURL.absoluteString,
            youtubeVideoId: ytId,
            youtubePlaylistId: ytPlaylistId,
            isCurated: false,
            isOfficial: false
        )

        learnerState.customResources.insert(item, at: 0)
        var rec = resourceRecord(for: item.id)
        rec.isBookmarked = true
        learnerState.resourceRecords[item.id] = rec
        persistLearnerState()
        return .success(item)
    }

    /// Imports a local `.pdf` textbook or study sheet into `Application Support/LinguaVerve/materials/`.
    @discardableResult
    public func addCustomPDFResource(
        title: String,
        summary: String = "",
        cefrLevel: CEFRLevel,
        sourceURL: URL,
        languageId: String = "german"
    ) -> Result<LearningResourceItem, Error> {
        let fallbackTitle = sourceURL.deletingPathExtension().lastPathComponent
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanTitle.isEmpty ? fallbackTitle : cleanTitle
        guard !finalTitle.isEmpty else {
            return .failure(ResourceValidationError.emptyTitle)
        }

        do {
            let storedName = try materialStorage.importPDF(from: sourceURL)
            let cleanSummary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
            let item = LearningResourceItem(
                languageId: languageId,
                title: finalTitle,
                provider: "Local PDF · PDFKit",
                summary: cleanSummary.isEmpty ? "Personal German PDF stored locally in Application Support with offline native PDFKit search & study notes." : cleanSummary,
                cefrLevel: cefrLevel,
                cefrRangeLabel: cefrLevel.rawValue,
                format: .personalMaterial,
                skills: [.reading, .grammar],
                durationLabel: "Local PDF · Offline",
                urlString: "",
                localPDFFileName: storedName,
                isCurated: false,
                isOfficial: false
            )
            learnerState.customResources.insert(item, at: 0)
            var rec = resourceRecord(for: item.id)
            rec.isBookmarked = true
            learnerState.resourceRecords[item.id] = rec
            persistLearnerState()
            return .success(item)
        } catch {
            return .failure(error)
        }
    }

    /// Removes a user-added custom resource (and deletes any stored local PDF file).
    public func deleteCustomResource(_ resourceId: String) {
        if let existing = learnerState.customResources.first(where: { $0.id == resourceId }),
           let fileName = existing.localPDFFileName {
            materialStorage.removePDF(named: fileName)
        }
        learnerState.customResources.removeAll { $0.id == resourceId }
        learnerState.resourceRecords.removeValue(forKey: resourceId)
        persistLearnerState()
    }

    /// Resolves the local file URL for a user-imported PDF resource.
    public func localPDFURL(for resource: LearningResourceItem) -> URL? {
        guard let name = resource.localPDFFileName else { return nil }
        return materialStorage.fileURL(for: name)
    }

    // MARK: - Rapid Immersion: News & Stories

    /// Returns merged saved (live adapted + AI stories + custom) and curated built-in News & Stories
    /// articles for the requested language and optional CEFR level.
    public func newsStoryArticles(
        for languageId: String,
        level: CEFRLevel? = nil
    ) -> [NewsStoryArticle] {
        let lang = LearningLanguage.normalize(languageId)
        let saved = newsStoriesSnapshot.articles
            .filter { article in
                article.languageId == lang && (level == nil || article.cefrLevel == level)
            }
            .map { NewsStoriesService.ensureMinimumQuizQuestions(for: $0, minimum: 3) }
        let curated = NewsStoryCuratedCatalog.articles(for: lang, level: level)
        var seen = Set(saved.map(\.id))
        let merged = saved + curated.filter { seen.insert($0.id).inserted }
        return merged
    }

    public func cachedNewsHeadlines(for languageId: String) -> [NewsHeadlineItem] {
        let lang = LearningLanguage.normalize(languageId)
        return newsStoriesSnapshot.cachedHeadlinesByLanguage[lang] ?? []
    }

    public func saveNewsHeadlines(_ headlines: [NewsHeadlineItem], languageId: String) {
        newsStoriesSnapshot = newsStoriesCache.saveHeadlines(headlines, languageId: languageId)
    }

    public func saveNewsStoryArticle(_ article: NewsStoryArticle) {
        newsStoriesSnapshot = newsStoriesCache.saveArticle(article)
    }

    public func deleteNewsStoryArticle(id: String) {
        newsStoriesSnapshot = newsStoriesCache.deleteArticle(id: id)
    }

    public func newsStoryProgress(for articleId: String) -> NewsStoryProgressRecord {
        newsStoriesSnapshot.progressByArticleId[articleId] ?? NewsStoryProgressRecord(articleId: articleId)
    }

    public func completedNewsStoryCount(for languageId: String? = nil) -> Int {
        let targetLang = languageId.map { LearningLanguage.normalize($0) }
        let allArticlesById = Dictionary(
            uniqueKeysWithValues: (newsStoriesSnapshot.articles + NewsStoryCuratedCatalog.allArticles).map { ($0.id, $0) }
        )
        return newsStoriesSnapshot.progressByArticleId.values.filter { rec in
            guard rec.isCompleted else { return false }
            guard let targetLang else { return true }
            return allArticlesById[rec.articleId]?.languageId == targetLang
        }.count
    }

    @discardableResult
    public func recordNewsStoryQuizCompletion(
        article: NewsStoryArticle,
        correctCount: Int,
        totalCount: Int,
        today: Date = Date()
    ) -> Int {
        let safeTotal = max(1, totalCount)
        let clampedCorrect = max(0, min(correctCount, safeTotal))
        let percent = Int((Double(clampedCorrect) / Double(safeTotal) * 100.0).rounded())

        var record = newsStoryProgress(for: article.id)
        let firstCompletion = !record.isCompleted
        record.attempts += 1
        record.bestQuizPercent = max(record.bestQuizPercent, percent)
        if percent >= 60 {
            record.isCompleted = true
        }
        record.lastStudiedISO = ISO8601DateFormatter().string(from: today)
        newsStoriesSnapshot = newsStoriesCache.saveProgress(record)

        let baseXP = firstCompletion ? (percent >= 80 ? 30 : 20) : 10
        let gained = awardPlayXP(baseXP, comboMultiplier: 1, languageId: article.languageId, today: today)
        recordLearningSessionOutcome(accuracyPercent: percent, xpEarned: gained)
        return gained
    }

    public func toggleNewsStoryKeywordMastered(articleId: String, keywordId: String) {
        var record = newsStoryProgress(for: articleId)
        if let idx = record.masteredKeywordIds.firstIndex(of: keywordId) {
            record.masteredKeywordIds.remove(at: idx)
        } else {
            record.masteredKeywordIds.append(keywordId)
        }
        record.lastStudiedISO = ISO8601DateFormatter().string(from: Date())
        newsStoriesSnapshot = newsStoriesCache.saveProgress(record)
    }

    public func toggleNewsStoryBookmark(articleId: String) {
        var record = newsStoryProgress(for: articleId)
        record.isBookmarked.toggle()
        record.lastStudiedISO = ISO8601DateFormatter().string(from: Date())
        newsStoriesSnapshot = newsStoriesCache.saveProgress(record)
    }
}

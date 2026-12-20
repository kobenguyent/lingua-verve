import SwiftUI
import UniformTypeIdentifiers
import LinguaVerveCore

private struct ProgressBackupJSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let str = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.text = str
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

public struct ProgressDashboardNativeView: View {
    private enum ProgressLanguageFilter: String, CaseIterable, Identifiable, Hashable {
        case all
        case english
        case german
        case french
        case japanese

        var id: String { rawValue }

        var title: String {
            switch self {
            case .all: return "All"
            case .english: return "🇬🇧 EN"
            case .german: return "🇩🇪 DE"
            case .french: return "🇫🇷 FR"
            case .japanese: return "🇯🇵 JA"
            }
        }
    }

    private enum ProgressTabSection: String, CaseIterable, Identifiable, Hashable {
        case overview
        case habits
        case exams

        var id: String { rawValue }

        var title: String {
            switch self {
            case .overview: return "Overview"
            case .habits: return "Study Habits"
            case .exams: return "Exams & History"
            }
        }

        var hint: String {
            switch self {
            case .overview: return "Your next milestone, highest-impact actions & roadmap"
            case .habits: return "Study time cadence, daily goal & best focus window"
            case .exams: return "Official 4-skill benchmarks, diplomas & full timeline"
            }
        }
    }

    @Bindable var store: CurriculumStore
    @Environment(\.appFontScale) private var fontScale
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedSection: ProgressTabSection = .overview
    @State private var copiedBackup = false
    @State private var showResetConfirm = false
    @State private var showBackupPopover = false
    @State private var showExportPicker = false
    @State private var showImportPicker = false
    @State private var exportDocument = ProgressBackupJSONDocument(text: "{}")
    @State private var backupStatusMessage: String? = nil
    @State private var filterLang: String = "all"
    @State private var selectedAttempt: ExamAttemptRecord? = nil
    @State private var certificateAttempt: ExamAttemptRecord? = nil

    public init(store: CurriculumStore) {
        self.store = store
    }

    public var body: some View {
        let skillAvgs = store.skillAverages(languageId: filterLang)
        let filteredExams = store.learnerState.examHistory.filter {
            filterLang == "all" || $0.languageId == filterLang
        }
        let passedFilteredExams = filteredExams.filter(\.passed)
        let filteredTimeline = store.learnerState.activityLog.filter {
            filterLang == "all" || $0.languageId == filterLang
        }
        let milestoneSnapshot = store.progressMilestoneSnapshot(languageId: filterLang)
        let hoursSnapshot = store.learningAnalyticsSnapshot(languageId: filterLang)

        ZStack {
            GoldenGateEditorialBackdrop()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Unified Editorial Header (Title + Standing | Language Pill + Backups)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .bottom, spacing: 16) {
                            titleBlock(standing: "\(milestoneSnapshot.standingLine) · \(hoursSnapshot.sevenDayHoursFormatted) this week")
                            Spacer(minLength: 12)
                            HStack(spacing: 10) {
                                languageFilterPicker
                                backupButtons
                            }
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            titleBlock(standing: "\(milestoneSnapshot.standingLine) · \(hoursSnapshot.sevenDayHoursFormatted) this week")
                            HStack(spacing: 10) {
                                languageFilterPicker
                                backupButtons
                            }
                        }
                    }

                    // 3-Tab Progressive Disclosure Navigation
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 16) {
                            sectionTabPicker
                            Spacer()
                            Text(selectedSection.hint)
                                .scaledFont(size: 13.5, weight: .medium)
                                .foregroundStyle(.tertiary)
                        }
                        sectionTabPicker
                    }

                    if let backupStatusMessage {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.shield.fill")
                                .foregroundStyle(BrandTheme.emeraldMint)
                            Text(backupStatusMessage)
                                .scaledFont(.footnote, weight: .semibold)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .goldenGateSurface(cornerRadius: 12)
                    }

                    switch selectedSection {
                    case .overview:
                        overviewSection(
                            milestoneSnapshot: milestoneSnapshot,
                            hoursSnapshot: hoursSnapshot
                        )
                    case .habits:
                        LearningHoursDashboardView(
                            store: store,
                            filterLang: filterLang,
                            displayMode: .habitsOnly
                        )
                    case .exams:
                        examsAndHistorySection(
                            skillAvgs: skillAvgs,
                            filteredExams: filteredExams,
                            passedFilteredExams: passedFilteredExams,
                            filteredTimeline: filteredTimeline
                        )
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 24)
                .frame(maxWidth: 1080, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .sheet(item: $selectedAttempt) { attempt in
            ExamAttemptDetailSheetView(store: store, attempt: attempt)
                .applyAppFontScale(store)
        }
        .sheet(item: $certificateAttempt) { attempt in
            LinguaVerveCertificateSheetView(store: store, attempt: attempt)
                .applyAppFontScale(store)
        }
        .confirmationDialog("Reset All Progress & Test History?", isPresented: $showResetConfirm) {
            Button("Reset Everything", role: .destructive) {
                store.resetLearnerProgress()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var sectionTabPicker: some View {
        GoldenGateSegmentedControl(
            items: ProgressTabSection.allCases,
            selection: $selectedSection,
            allowHorizontalScroll: true
        ) { tab, selected in
            Text(tab.title)
                .scaledFont(size: 14, weight: selected ? .semibold : .medium)
        }
    }

    // MARK: - Tab 1: Overview (Action-First)

    private func overviewSection(
        milestoneSnapshot: ProgressMilestoneSnapshot,
        hoursSnapshot: LearningAnalyticsSnapshot
    ) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            // 1. Unified Dual-Ring Hero (Next Milestone + Today's Goal + 7-Day Dots + Discrete Steps)
            ProgressMilestoneHeroView(
                store: store,
                snapshot: milestoneSnapshot,
                hoursSnapshot: hoursSnapshot
            )

            // 2. Action-First Recommended Next Steps (immediately below Hero)
            ProgressSuggestionsDeckView(
                store: store,
                suggestions: hoursSnapshot.suggestions
            )

            // 3. Play Path Mastery Strip (4-Col Hairline)
            PlayPathMasteryCardView(
                store: store,
                mastery: milestoneSnapshot.playPathMastery,
                sevenDayGoalHits: hoursSnapshot.sevenDayGoalHitCount
            )

            // 4. Smart Roadmap (Compact 4-Language Grid for "All", or Single Focused A1–C2 Ladder)
            roadmapSection(milestoneSnapshot: milestoneSnapshot)
        }
    }

    @ViewBuilder
    private func roadmapSection(milestoneSnapshot: ProgressMilestoneSnapshot) -> some View {
        if filterLang == "all" {
            VStack(alignment: .leading, spacing: 16) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("All Languages Overview")
                                .scaledFont(size: 20, weight: .bold, design: .rounded)
                            Text("Compact snapshot across your 4 languages — select one to view its full A1–C2 ladder.")
                                .scaledFont(size: 14.5)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("4 active tracks")
                            .scaledFont(size: 13.5, weight: .medium)
                            .foregroundStyle(.tertiary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("All Languages Overview")
                            .scaledFont(size: 20, weight: .bold, design: .rounded)
                        Text("Select a language to view its full A1–C2 ladder.")
                            .scaledFont(size: 14.5)
                            .foregroundStyle(.secondary)
                    }
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: AppTypography.scaledGridMinimum(215, scale: fontScale)), spacing: 12)], spacing: 12) {
                    ForEach(LearningLanguage.allCases) { lang in
                        let langSnap = store.progressMilestoneSnapshot(languageId: lang.rawValue)
                        let lvl = langSnap.activeLevel
                        let pct = langSnap.levelBreakdown.first(where: { $0.level == lvl })?.combinedPercent ?? 0
                        let lvlColor = BrandTheme.cefrColor(for: lvl.rawValue)
                        Button {
                            NativeAudioEngine.shared.playClickSound()
                            withAnimation(GoldenGateMetrics.snappySpring) {
                                filterLang = lang.rawValue
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(lang.name)
                                        .scaledFont(size: 15.5, weight: .bold)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Text(lvl.rawValue)
                                        .scaledFont(size: 13, weight: .bold)
                                        .foregroundStyle(lvlColor)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(lvlColor.opacity(0.14)))
                                }
                                LVAnimatedProgressBar(progress: Double(pct) / 100.0, color: lvlColor, height: 7.5)
                                HStack {
                                    Text("\(pct)% in \(lvl.rawValue)")
                                    Spacer()
                                    Text("\(store.playProfile.xpByLanguage[lang.rawValue, default: 0]) XP")
                                }
                                .scaledFont(size: 13, weight: .medium, monospacedDigit: true)
                                .foregroundStyle(.tertiary)
                            }
                            .padding(16)
                            .background(
                                RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous)
                                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.036 : 0.03))
                            )
                            .contentShape(RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(22)
            .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
        } else {
            let langName = LearningLanguage.from(filterLang).name
            let courses = store.courses(for: filterLang)
            VStack(alignment: .leading, spacing: 16) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(langName) Zero-to-Hero (A1–C2)")
                                .scaledFont(size: 20, weight: .bold, design: .rounded)
                            Text("Unified Play Path & Classic Course completion across all 6 CEFR levels.")
                                .scaledFont(size: 14.5)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("Click any level to jump in")
                            .scaledFont(size: 13.5, weight: .medium)
                            .foregroundStyle(.tertiary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(langName) Zero-to-Hero (A1–C2)")
                            .scaledFont(size: 20, weight: .bold, design: .rounded)
                        Text("Unified Play Path & Classic Course completion.")
                            .scaledFont(size: 14.5)
                            .foregroundStyle(.secondary)
                    }
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: AppTypography.scaledGridMinimum(250, scale: fontScale)), spacing: 12)], spacing: 12) {
                    ForEach(courses) { course in
                        let classicPct = store.courseCompletionPercent(for: course)
                        let playPct = store.playLevelCompletionPercent(for: course.level, languageId: filterLang)
                        let unified = CEFRLevelUnifiedProgress(level: course.level, playPathPercent: playPct, classicCoursePercent: classicPct)
                        let lvlColor = BrandTheme.cefrColor(for: course.level.rawValue)
                        let isActive = course.level == milestoneSnapshot.activeLevel

                        Button {
                            NativeAudioEngine.shared.playClickSound()
                            store.openCourse(languageId: filterLang, level: course.level)
                        } label: {
                            VStack(alignment: .leading, spacing: 9) {
                                HStack {
                                    Text(course.level.rawValue)
                                        .scaledFont(size: 15, weight: .bold)
                                        .foregroundStyle(lvlColor)
                                    Spacer()
                                    Text("\(unified.combinedPercent)%")
                                        .scaledFont(size: 15, weight: .bold, design: .rounded, monospacedDigit: true)
                                        .foregroundStyle(unified.combinedPercent > 0 ? .primary : .secondary)
                                }
                                LVAnimatedProgressBar(progress: Double(unified.combinedPercent) / 100.0, color: lvlColor, height: 7.5)
                                HStack {
                                    Text("Play \(playPct)%")
                                    Spacer()
                                    Text("Classic \(classicPct)%")
                                }
                                .scaledFont(size: 13.5, weight: .medium, monospacedDigit: true)
                                .foregroundStyle(.tertiary)
                            }
                            .padding(16)
                            .background(
                                RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous)
                                    .fill(isActive ? lvlColor.opacity(0.08) : Color.primary.opacity(colorScheme == .dark ? 0.036 : 0.03))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous)
                                            .strokeBorder(isActive ? lvlColor.opacity(0.40) : Color.clear, lineWidth: 1)
                                    )
                            )
                            .contentShape(RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(22)
            .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
        }
    }

    // MARK: - Tab 3: Exams & History

    private func examsAndHistorySection(
        skillAvgs: [SkillType: (average: Int, samples: Int)],
        filteredExams: [ExamAttemptRecord],
        passedFilteredExams: [ExamAttemptRecord],
        filteredTimeline: [StudyActivityEntry]
    ) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 18) {
                    examSkillsCard(skillAvgs: skillAvgs, filteredExamsCount: filteredExams.count)
                        .frame(maxWidth: .infinity)
                    ExamReadinessAdvisorCardView(store: store, filterLang: filterLang)
                        .frame(maxWidth: .infinity)
                }
                VStack(alignment: .leading, spacing: 18) {
                    examSkillsCard(skillAvgs: skillAvgs, filteredExamsCount: filteredExams.count)
                    ExamReadinessAdvisorCardView(store: store, filterLang: filterLang)
                }
            }

            if !passedFilteredExams.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("CREDENTIALS")
                            .scaledFont(size: 13, weight: .semibold)
                            .tracking(0.6)
                            .foregroundStyle(BrandTheme.deepGold)
                        Text("Earned LinguaVerve Diplomas (\(passedFilteredExams.count))")
                            .scaledFont(size: 20, weight: .bold, design: .rounded)
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: AppTypography.scaledGridMinimum(270, scale: fontScale)), spacing: 14)], spacing: 14) {
                        ForEach(passedFilteredExams) { passedAttempt in
                            let cert = CertificateService.buildCertificate(
                                for: passedAttempt,
                                learnerName: store.learnerState.learnerName,
                                passingScorePercent: store.exam(for: passedAttempt)?.exam.passingScorePercent ?? 60
                            )
                            Button {
                                NativeAudioEngine.shared.playSuccessChime()
                                certificateAttempt = passedAttempt
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text(cert.honorsTitle)
                                            .scaledFont(size: 13, weight: .semibold)
                                            .foregroundStyle(BrandTheme.deepGold)
                                        Spacer()
                                        Text("\(cert.overallScore)%")
                                            .scaledFont(size: 14, weight: .bold, monospacedDigit: true)
                                            .foregroundStyle(.primary)
                                    }
                                    Text("\(cert.language.name) · Level \(cert.level.rawValue)")
                                        .scaledFont(size: 17, weight: .bold, design: .rounded)
                                        .foregroundStyle(.primary)
                                    GoldenGateSectionHairline()
                                    HStack {
                                        Text(cert.certificateId)
                                            .scaledFont(size: 13, monospacedDigit: true)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                        Spacer()
                                        Text("Open Diploma →")
                                            .scaledFont(size: 13.5, weight: .semibold)
                                            .foregroundStyle(BrandTheme.deepGold)
                                    }
                                }
                                .padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous)
                                        .fill(BrandTheme.champagneGold.opacity(colorScheme == .dark ? 0.08 : 0.10))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous)
                                                .strokeBorder(BrandTheme.deepGold.opacity(0.28), lineWidth: 1)
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(22)
                .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
            }

            if !filteredExams.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Simulated Exam History (\(filteredExams.count))")
                            .scaledFont(size: 20, weight: .bold, design: .rounded)
                        Spacer()
                        Text("Click any exam for full report")
                            .scaledFont(size: 13.5, weight: .medium)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(filteredExams) { attempt in
                        examHistoryRowButton(attempt: attempt)
                    }
                }
                .padding(22)
                .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
            }

            // Language-Filtered Recent Study Timeline
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("ACTIVITY LOG")
                        .scaledFont(size: 13, weight: .semibold)
                        .tracking(0.6)
                        .foregroundStyle(PlayPalette.readableSky(for: colorScheme))
                    Text(filterLang == "all" ? "Recent Study Timeline" : "\(LearningLanguage.from(filterLang).name) Recent Study Timeline")
                        .scaledFont(size: 20, weight: .bold, design: .rounded)
                }

                if filteredTimeline.isEmpty {
                    Text("Complete a Play Path lesson, Practice Hub drill, or Pre-Test to start your study timeline.")
                        .scaledFont(size: 14.5)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredTimeline.prefix(15).enumerated()), id: \.element.id) { idx, entry in
                            let badge = timelineBadge(for: entry.type)
                            if idx > 0 { GoldenGateSectionHairline() }
                            HStack(alignment: .top, spacing: 12) {
                                Circle()
                                    .fill(badge.color)
                                    .frame(width: 9, height: 9)
                                    .padding(.top, 6)
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        Text(entry.title)
                                            .scaledFont(size: 15, weight: .semibold)
                                        Text(badge.label)
                                            .scaledFont(size: 12, weight: .semibold)
                                            .foregroundStyle(badge.color)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(badge.color.opacity(0.12)))
                                    }
                                    Text(entry.detail)
                                        .scaledFont(size: 14)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 11)
                        }
                    }
                }
            }
            .padding(22)
            .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
        }
    }

    private func timelineBadge(for type: String) -> (label: String, color: Color) {
        switch type {
        case "play-lesson": return ("Play Path", BrandTheme.emeraldMint)
        case "play-practice": return ("Practice Hub", BrandTheme.editorialBlue)
        case "level-finale": return ("Level Finale", BrandTheme.deepGold)
        case "mock-exam": return ("Mock Exam", BrandTheme.editorialBlue)
        case "pretest": return ("Pre-Test", BrandTheme.deepGold)
        case "ai-session": return ("AI Coach", .indigo)
        default: return ("Course", BrandTheme.emeraldMint)
        }
    }

    private var languageFilterPicker: some View {
        let binding = Binding<ProgressLanguageFilter>(
            get: { ProgressLanguageFilter(rawValue: filterLang) ?? .all },
            set: { filterLang = $0.rawValue }
        )

        return GoldenGateSegmentedControl(
            items: ProgressLanguageFilter.allCases,
            selection: binding,
            allowHorizontalScroll: true
        ) { option, selected in
            Text(option.title)
                .scaledFont(.footnote, weight: selected ? .semibold : .medium)
        }
    }

    private func examHistoryRowButton(attempt: ExamAttemptRecord) -> some View {
        let gradeLabel = attempt.officialGradeLabel ?? MockExam.officialGradeLabel(
            languageId: attempt.languageId,
            level: attempt.level,
            overallScore: attempt.overallScore,
            allModulesPassed: SkillType.allCases.allSatisfy { attempt.skills[$0.rawValue]?.passed ?? false },
            passingScorePercent: store.exam(for: attempt)?.exam.passingScorePercent ?? 60
        )
        let levelColor = BrandTheme.cefrColor(for: attempt.level.rawValue)

        return Button {
            NativeAudioEngine.shared.playClickSound()
            selectedAttempt = attempt
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text("\(LearningLanguage.from(attempt.languageId).flag) \(attempt.examTitle)")
                                .scaledFont(.subheadline, weight: .bold)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            Text(attempt.level.rawValue)
                                .scaledFont(.caption2, weight: .bold, design: .monospaced)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(levelColor.opacity(0.14)))
                                .foregroundStyle(levelColor)
                        }
                        Text(gradeLabel)
                            .scaledFont(.caption2, weight: .semibold, design: .monospaced)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(attempt.overallScore)% · \(attempt.passed ? "PASS" : "RETRY")")
                        .scaledFont(.caption, weight: .bold, design: .monospaced, monospacedDigit: true)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill((attempt.passed ? BrandTheme.emeraldMint : BrandTheme.deepGold).opacity(0.15)))
                        .foregroundStyle(attempt.passed ? BrandTheme.emeraldMint : BrandTheme.deepGold)
                }

                FlowLayout(spacing: 8, lineSpacing: 4) {
                    ForEach(SkillType.allCases) { sk in
                        let skillScore = attempt.skills[sk.rawValue]
                        let sc = skillScore?.score ?? 0
                        let passedSkill = skillScore?.passed ?? false
                        Text("\(sk.shortName): \(sc)%")
                            .scaledFont(.caption2, weight: .semibold, design: .monospaced, monospacedDigit: true)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 6).fill((passedSkill ? BrandTheme.emeraldMint : BrandTheme.deepGold).opacity(0.12)))
                            .foregroundStyle(passedSkill ? BrandTheme.emeraldMint : BrandTheme.deepGold)
                    }
                }

                HStack {
                    Text("\(ExamAttemptDetailSheetView.formattedTimestamp(attempt.timestamp)) · \(attempt.mode.uppercased()) · \(ExamAttemptDetailSheetView.formatClock(attempt.durationUsedSeconds))")
                        .scaledFont(.caption2, design: .monospaced, monospacedDigit: true)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if attempt.passed {
                        Label("Certificate", systemImage: "rosette")
                            .scaledFont(.caption2, weight: .bold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(BrandTheme.champagneGold.opacity(0.20)))
                            .foregroundStyle(BrandTheme.deepGold)
                    }
                    Label("Inspect Details", systemImage: "chevron.right")
                        .labelStyle(.titleAndIcon)
                        .scaledFont(.caption2, weight: .semibold)
                        .foregroundStyle(BrandTheme.editorialBlue)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .goldenGateSurface(cornerRadius: GoldenGateMetrics.nestedCornerRadius, interactive: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func titleBlock(standing: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("LEARNING DOSSIER")
                .scaledFont(size: 13, weight: .semibold)
                .tracking(0.8)
                .foregroundStyle(PlayPalette.readableSky(for: colorScheme))
            Text("Progress & Milestones")
                .scaledFont(size: 32, weight: .bold, design: .rounded)
            Text(standing)
                .scaledFont(size: 14.5, weight: .medium, monospacedDigit: true)
                .foregroundStyle(.secondary)
        }
    }

    private var backupButtons: some View {
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let sky = PlayPalette.readableSky(for: colorScheme)

        return Button {
            showBackupPopover.toggle()
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(emerald)
                    .frame(width: 7, height: 7)
                    .shadow(color: emerald.opacity(0.85), radius: 5)
                Text("Backups & Data")
                    .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                    .foregroundStyle(.primary)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 9)
            .background(
                Capsule()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.055 : 0.05))
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.10), lineWidth: 1)
                    )
            )
            .silkyHover(cornerRadius: 999, glowColor: sky, hoverScale: 1.025, showSheen: false)
        }
        .silkyTactile(pressedScale: 0.96)
        .popover(isPresented: $showBackupPopover, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle().fill(emerald).frame(width: 6, height: 6)
                    Text("AUTO-BACKUP ACTIVE · 7-DAY ROLLING")
                        .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                        .tracking(0.8)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.top, 6)
                .padding(.bottom, 4)

                backupPopoverRow(title: "Export .json File…", icon: "square.and.arrow.down", tint: sky) {
                    showBackupPopover = false
                    exportDocument = ProgressBackupJSONDocument(text: store.exportProgressJSON())
                    showExportPicker = true
                }

                backupPopoverRow(title: "Restore from .json File…", icon: "arrow.counterclockwise.circle", tint: emerald) {
                    showBackupPopover = false
                    showImportPicker = true
                }

                backupPopoverRow(title: copiedBackup ? "Copied to Clipboard" : "Copy JSON to Clipboard", icon: copiedBackup ? "checkmark" : "doc.on.doc", tint: .secondary) {
                    PlatformClipboard.copy(store.exportProgressJSON())
                    NativeAudioEngine.shared.playClickSound()
                    copiedBackup = true
                    showBackupPopover = false
                    flashBackupStatus("Copied full JSON backup to clipboard.")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copiedBackup = false }
                }

                Divider().opacity(0.35).padding(.vertical, 3)

                backupPopoverRow(title: "Reset Local Progress…", icon: "trash", tint: PlayPalette.readableRose(for: colorScheme)) {
                    showBackupPopover = false
                    showResetConfirm = true
                }
            }
            .padding(10)
            .frame(width: 264)
        }
        .fileExporter(
            isPresented: $showExportPicker,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "linguaverve-backup-\(LearningPatternAnalyzer.dayKey(from: Date()))"
        ) { result in
            switch result {
            case .success:
                flashBackupStatus("Backup exported cleanly to JSON.")
            case .failure(let error):
                flashBackupStatus("Export failed: \(error.localizedDescription)")
            }
        }
        .fileImporter(
            isPresented: $showImportPicker,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                do {
                    try store.importProgressFile(from: url)
                    flashBackupStatus("Restored progress & learning hours from \(url.lastPathComponent).")
                } catch {
                    flashBackupStatus("Restore failed: \(error.localizedDescription)")
                }
            case .failure(let error):
                flashBackupStatus("Import cancelled: \(error.localizedDescription)")
            }
        }
    }

    private func backupPopoverRow(title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 18)
                Text(title)
                    .scaledFont(size: 13, weight: .medium, design: .rounded)
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .silkyHover(cornerRadius: 9, glowColor: tint, hoverScale: 1.01, showSheen: false)
        }
        .buttonStyle(.plain)
    }

    private func flashBackupStatus(_ message: String) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
            backupStatusMessage = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            withAnimation(.easeOut(duration: 0.25)) {
                if backupStatusMessage == message {
                    backupStatusMessage = nil
                }
            }
        }
    }

    private func kpiCard(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(tint.opacity(0.13))
                    .frame(width: 26, height: 26)
                    .overlay {
                        Image(systemName: icon)
                            .scaledFont(.caption2, weight: .semibold)
                            .foregroundStyle(tint)
                    }
                Text(title)
                    .scaledFont(.caption, weight: .semibold)
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .scaledFont(.title2, weight: .bold, design: .monospaced, monospacedDigit: true)
                .foregroundStyle(.primary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.nestedCornerRadius)
    }

    private func examSkillsCard(skillAvgs: [SkillType: (average: Int, samples: Int)], filteredExamsCount: Int) -> some View {
        let sky = PlayPalette.readableSky(for: colorScheme)
        let reading = skillAvgs[.reading] ?? (0, 0)
        let listening = skillAvgs[.listening] ?? (0, 0)
        let writing = skillAvgs[.writing] ?? (0, 0)
        let speaking = skillAvgs[.speaking] ?? (0, 0)

        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("OFFICIAL BENCHMARK")
                        .scaledFont(size: 12.5, weight: .semibold)
                        .tracking(0.7)
                        .foregroundStyle(sky)
                    Text("4-Skill Exam Averages")
                        .scaledFont(size: 20, weight: .bold, design: .rounded)
                }
                Spacer()
                Text(filteredExamsCount == 0 ? "Pre-Test / None" : "\(filteredExamsCount) exam\(filteredExamsCount == 1 ? "" : "s")")
                    .scaledFont(size: 13.5, weight: .medium, monospacedDigit: true)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    examSkillCell(name: "Reading", stat: reading, color: sky)
                    Rectangle()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.07))
                        .frame(width: 1, height: 76)
                    examSkillCell(name: "Listening", stat: listening, color: .indigo)
                }
                GoldenGateSectionHairline()
                HStack(spacing: 0) {
                    examSkillCell(name: "Writing", stat: writing, color: BrandTheme.deepGold)
                    Rectangle()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.07))
                        .frame(width: 1, height: 76)
                    examSkillCell(name: "Speaking", stat: speaking, color: BrandTheme.emeraldMint)
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }

    private func examSkillCell(name: String, stat: (average: Int, samples: Int), color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(name)
                    .scaledFont(size: 14.5, weight: .semibold)
                Spacer()
                Text(stat.samples > 0 ? "\(stat.average)%" : "—")
                    .scaledFont(size: 16, weight: .bold, design: .rounded, monospacedDigit: true)
                    .foregroundStyle(stat.samples > 0 ? color : .secondary)
            }
            LVAnimatedProgressBar(progress: Double(stat.average) / 100.0, color: color, height: 7)
            Text(stat.samples > 0 ? "\(stat.samples) test\(stat.samples == 1 ? "" : "s")" : "No tests")
                .scaledFont(size: 13)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func zeroToHeroCard(languageId: String, title: String) -> some View {
        let courses = store.courses(for: languageId)
        return VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .scaledFont(.headline, weight: .bold, design: .rounded)

            ForEach(courses) { course in
                let classicPct = store.courseCompletionPercent(for: course)
                let playPct = store.playLevelCompletionPercent(for: course.level, languageId: languageId)
                let unified = CEFRLevelUnifiedProgress(level: course.level, playPathPercent: playPct, classicCoursePercent: classicPct)
                let lvlColor = BrandTheme.cefrColor(for: course.level.rawValue)
                Button {
                    NativeAudioEngine.shared.playClickSound()
                    store.openCourse(languageId: languageId, level: course.level)
                } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text("\(course.level.rawValue) · \(course.heroRole.components(separatedBy: "·").last?.trimmingCharacters(in: .whitespaces) ?? "")")
                                .scaledFont(size: 14, weight: .semibold)
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(unified.combinedPercent)%")
                                .scaledFont(size: 14, weight: .bold, design: .rounded, monospacedDigit: true)
                                .foregroundStyle(unified.combinedPercent > 0 ? lvlColor : .secondary)
                        }
                        LVAnimatedProgressBar(progress: Double(unified.combinedPercent) / 100.0, color: lvlColor, height: 7)
                        HStack {
                            Text("Play \(playPct)%")
                            Spacer()
                            Text("Classic \(classicPct)%")
                        }
                        .scaledFont(size: 12.5, weight: .medium, monospacedDigit: true)
                        .foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.primary.opacity(colorScheme == .dark ? 0.036 : 0.03))
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }
}

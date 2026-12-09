import SwiftUI
import LinguaVerveCore

/// Interactive DACH Story Episodes & 3-Objective Boss Roleplay Quests (Spec 004).
public struct PlayStoryAndQuestView: View {
    @Bindable var store: CurriculumStore
    public let topic: PlayTopicUnit
    public let lesson: PlayLessonNode
    public var onEarnedXP: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    // Story state
    private struct RenderedBubble: Identifiable {
        let id = UUID()
        let speaker: String
        let isLearner: Bool
        let line: String
        let gloss: String
    }
    @State private var storyCursor: Int = 0
    @State private var storyBubbles: [RenderedBubble] = []
    @State private var storyWrongHint: String? = nil
    @State private var storyDone: Bool = false

    // Boss Quest state
    private struct QuestMessage: Identifiable {
        let id = UUID()
        let isUser: Bool
        let text: String
    }
    @State private var questMessages: [QuestMessage] = []
    @State private var questTurn: Int = 0
    @State private var metObjectiveIds: Set<String> = []
    @State private var questInput: String = ""
    @State private var questRewarded: Bool = false

    public init(
        store: CurriculumStore,
        topic: PlayTopicUnit,
        lesson: PlayLessonNode,
        onEarnedXP: @escaping (Int) -> Void
    ) {
        self.store = store
        self.topic = topic
        self.lesson = lesson
        self.onEarnedXP = onEarnedXP
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if lesson.kind == .storyEpisode {
                        storyView
                    } else {
                        bossQuestView
                    }
                }
                .padding(28)
                .frame(maxWidth: 780, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .scaledFont(size: 13.5, weight: .semibold, design: .rounded)
                }
            }
        }
        .onAppear {
            if lesson.kind == .storyEpisode {
                resetStory()
            } else {
                resetQuest()
            }
        }
        .trackLearningSession(store: store, activity: .playPath, languageId: "german", cefrLevel: topic.level)
        .playAdaptiveLessonSheetFrame()
    }

    // MARK: - Interactive Story Episode

    private var storyView: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(topic.subStage) · \(topic.story.locationTag.uppercased()) STORY")
                    .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(PlayPalette.readableAmber(for: colorScheme))
                Text(topic.story.title)
                    .scaledFont(size: 22, weight: .bold, design: .rounded)
            }

            VStack(spacing: 12) {
                ForEach(storyBubbles) { bubble in
                    HStack {
                        if bubble.isLearner { Spacer(minLength: 40) }
                        VStack(alignment: bubble.isLearner ? .trailing : .leading, spacing: 4) {
                            Text(bubble.speaker)
                                .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                                .foregroundStyle(.secondary)
                            HStack(alignment: .top, spacing: 10) {
                                if !bubble.isLearner {
                                    FancyAudioOrbButton(text: bubble.line, showLabel: false, includeSlowButton: false)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(bubble.line)
                                        .scaledFont(size: 15, weight: .semibold, design: .rounded)
                                    Text(bubble.gloss)
                                        .scaledFont(size: 12.5, weight: .regular, design: .rounded)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(13)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(bubble.isLearner ? PlayPalette.readableSky(for: colorScheme).opacity(0.15) : Color.primary.opacity(0.05))
                            )
                        }
                        if !bubble.isLearner { Spacer(minLength: 40) }
                    }
                }
            }

            if storyDone {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Episode Completed!")
                            .scaledFont(size: 17, weight: .bold, design: .rounded)
                            .foregroundStyle(PlayPalette.readableEmerald(for: colorScheme))
                        Text("Natural DACH dialogue mastered by \(store.displayLearnerName).")
                            .scaledFont(size: 13, weight: .medium, design: .rounded)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Finish") { dismiss() }
                        .buttonStyle(.borderedProminent)
                        .tint(PlayPalette.primaryColor(for: .emerald))
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(PlayPalette.readableEmerald(for: colorScheme).opacity(0.12))
                )
            } else if storyCursor < topic.story.steps.count,
                      let prompt = topic.story.steps[storyCursor].choicePrompt {
                VStack(alignment: .leading, spacing: 10) {
                    Text(prompt)
                        .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                        .foregroundStyle(PlayPalette.readableSky(for: colorScheme))

                    ForEach(topic.story.steps[storyCursor].options) { option in
                        Button {
                            if option.isCorrect {
                                PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
                                storyWrongHint = nil
                                storyBubbles.append(RenderedBubble(
                                    speaker: store.displayLearnerName,
                                    isLearner: true,
                                    line: option.text,
                                    gloss: option.feedback
                                ))
                                storyCursor += 1
                                advanceStory()
                            } else {
                                PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
                                storyWrongHint = option.feedback
                            }
                        } label: {
                            Text(option.text)
                                .scaledFont(size: 14, weight: .semibold, design: .rounded)
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(13)
                                .background(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .fill(Color.primary.opacity(0.05))
                                        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
                                )
                        }
                        .buttonStyle(.plain)
                    }

                    if let hint = storyWrongHint {
                        Text(hint)
                            .scaledFont(size: 13, weight: .semibold, design: .rounded)
                            .foregroundStyle(PlayPalette.readableAmber(for: colorScheme))
                    }
                }
            }
        }
    }

    private func resetStory() {
        storyCursor = 0
        storyBubbles = []
        storyWrongHint = nil
        storyDone = false
        advanceStory()
    }

    private func advanceStory() {
        let steps = topic.story.steps
        while storyCursor < steps.count, let line = steps[storyCursor].line {
            let s = steps[storyCursor]
            storyBubbles.append(RenderedBubble(
                speaker: s.isLearner ? store.displayLearnerName : (s.speaker ?? "Speaker"),
                isLearner: s.isLearner,
                line: line,
                gloss: s.gloss ?? ""
            ))
            storyCursor += 1
        }
        if storyCursor >= steps.count && !storyDone {
            storyDone = true
            let gained = store.completePlayLesson(lessonId: lesson.id, kind: .storyEpisode, baseXP: 25, comboMultiplier: 1)
            onEarnedXP(gained)
        }
    }

    // MARK: - 3-Objective Boss Roleplay Quest

    private var bossQuestView: some View {
        let boss = topic.bossQuest
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(topic.subStage) · TOPIC \(topic.topicNumber) BOSS QUEST")
                    .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(PlayPalette.readableAmber(for: colorScheme))
                Text(boss.title)
                    .scaledFont(size: 22, weight: .bold, design: .rounded)
                Text(boss.scenario)
                    .scaledFont(size: 13.5, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
            }

            // Win Conditions Checklist
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Win Conditions")
                        .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                    Spacer()
                    Text("\(metObjectiveIds.count) / \(boss.objectives.count)")
                        .scaledFont(size: 12.5, weight: .bold, design: .monospaced)
                        .foregroundStyle(PlayPalette.readableEmerald(for: colorScheme))
                }
                ForEach(boss.objectives) { obj in
                    let met = metObjectiveIds.contains(obj.id)
                    HStack(spacing: 8) {
                        Image(systemName: met ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(met ? PlayPalette.readableEmerald(for: colorScheme) : .secondary)
                        Text(obj.label)
                            .scaledFont(size: 13, weight: met ? .bold : .medium, design: .rounded)
                            .foregroundStyle(met ? .primary : .secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(met ? PlayPalette.readableEmerald(for: colorScheme).opacity(0.12) : Color.primary.opacity(0.04))
                    )
                }
            }

            // Live Chat Stream
            VStack(spacing: 10) {
                ForEach(questMessages) { msg in
                    HStack {
                        if msg.isUser { Spacer(minLength: 40) }
                        HStack(spacing: 8) {
                            if !msg.isUser {
                                FancyAudioOrbButton(text: msg.text, showLabel: false, includeSlowButton: false)
                            }
                            Text(msg.text)
                                .scaledFont(size: 14, weight: .medium, design: .rounded)
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(msg.isUser ? PlayPalette.readableSky(for: colorScheme).opacity(0.16) : Color.primary.opacity(0.05))
                        )
                        if !msg.isUser { Spacer(minLength: 40) }
                    }
                }
            }

            // Tactic Chips
            VStack(alignment: .leading, spacing: 8) {
                Text("Tap a German tactic line or write your own:")
                    .scaledFont(size: 12, weight: .medium, design: .rounded)
                    .foregroundStyle(.secondary)
                FlowLayout(spacing: 8) {
                    ForEach(boss.tacticChips, id: \.self) { chip in
                        Button {
                            submitQuestResponse(chip)
                        } label: {
                            Text(chip)
                                .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(Color.primary.opacity(0.06))
                                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Free Text Composer
            HStack(spacing: 10) {
                TextField("Write your German reply…", text: $questInput)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { submitQuestResponse(questInput) }
                Button("Send") {
                    submitQuestResponse(questInput)
                }
                .buttonStyle(.borderedProminent)
                .tint(PlayPalette.primaryColor(for: .sky))
                .disabled(questInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if questRewarded {
                HStack {
                    Text("Boss Quest Conquered! All 3 objectives achieved.")
                        .scaledFont(size: 14, weight: .bold, design: .rounded)
                        .foregroundStyle(PlayPalette.readableEmerald(for: colorScheme))
                    Spacer()
                    Button("Claim & Close") { dismiss() }
                        .buttonStyle(.borderedProminent)
                        .tint(PlayPalette.primaryColor(for: .emerald))
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(PlayPalette.readableEmerald(for: colorScheme).opacity(0.12))
                )
            }
        }
    }

    private func resetQuest() {
        questTurn = 0
        metObjectiveIds = []
        questInput = ""
        questRewarded = false
        questMessages = [QuestMessage(isUser: false, text: topic.bossQuest.openingLine)]
    }

    private func submitQuestResponse(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        questMessages.append(QuestMessage(isUser: true, text: trimmed))
        questInput = ""

        for obj in topic.bossQuest.objectives where obj.isSatisfied(by: trimmed) {
            metObjectiveIds.insert(obj.id)
        }

        let replies = topic.bossQuest.replies
        if !replies.isEmpty {
            let reply = replies[min(questTurn, replies.count - 1)]
            questTurn += 1
            questMessages.append(QuestMessage(isUser: false, text: reply))
            NativeAudioEngine.shared.speak(reply, languageId: "german", slow: false)
        }

        if metObjectiveIds.count == topic.bossQuest.objectives.count && !questRewarded {
            questRewarded = true
            let gained = store.completePlayLesson(lessonId: lesson.id, kind: .bossQuest, baseXP: 35, comboMultiplier: 1)
            onEarnedXP(gained)
        }
    }
}

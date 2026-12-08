import SwiftUI
import Combine
import LinguaVerveCore

/// Minimalist LinguaVerve Focus Canvas for Listen & Fill Audio Cloze,
/// Sentence Builder (with drag-and-drop notebook lines), and 60s Vocab Blitz.
public struct PlayMiniGameView: View {
    @Bindable var store: CurriculumStore
    public let topic: PlayTopicUnit
    public let lesson: PlayLessonNode
    public var onEarnedXP: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var audio = NativeAudioEngine.shared

    // Sentence Builder state
    private struct WordTile: Identifiable, Hashable {
        let id: String
        let text: String
    }
    @State private var builderPool: [WordTile] = []
    @State private var builderSelected: [WordTile] = []
    @State private var builderCheckedCorrect: Bool? = nil
    @State private var peekedWordIndex: Int? = nil
    @State private var combo: Int = 1

    // 60s Vocab Blitz state
    @State private var leftPairs: [MatchBlitzPair] = []
    @State private var rightPairs: [MatchBlitzPair] = []
    @State private var selectedLeftId: String? = nil
    @State private var selectedRightId: String? = nil
    @State private var matchedPairIds: Set<String> = []
    @State private var secondsRemaining: Int = 60
    @State private var blitzFinished: Bool = false

    // Audio Cloze state
    @State private var clozeSlots: [String?] = [nil, nil]
    @State private var clozeSolved: Bool? = nil
    @State private var activeSlotPulse: Bool = false
    @State private var wavePhase: Bool = false
    @State private var earnedXP: Int = 0

    // Native Drag & Drop target states
    @State private var targetedBuilderTileId: String? = nil
    @State private var isBuilderTrayTargeted: Bool = false
    @State private var isBuilderBankTargeted: Bool = false
    @State private var targetedClozeSlotIndex: Int? = nil

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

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

    private var lessonProgress: Double {
        switch lesson.kind {
        case .audioCloze:
            if clozeSolved == true { return 1.0 }
            let filled = clozeSlots.compactMap { $0 }.count
            return max(0.06, Double(filled) / Double(max(1, clozeSlots.count)) * 0.82)
        case .sentenceBuilder:
            if builderCheckedCorrect == true { return 1.0 }
            return max(0.06, min(0.82, Double(builderSelected.count) / Double(max(1, topic.builder.targetTokens.count)) * 0.82))
        case .vocabBlitz:
            return max(0.06, Double(matchedPairIds.count) / Double(max(1, topic.matchPairs.count)))
        default:
            return 0.06
        }
    }

    private var isSpeakingCloze: Bool {
        audio.currentlySpeakingText == topic.cloze.spokenGerman.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Minimalist Top Chrome: Close · Sleek Progress Bar · Hearts
            minimalTopBar

            // Serene Centered Focus Canvas (Zero Card-in-Card Clutter)
            GeometryReader { geo in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        Spacer(minLength: 16)

                        VStack(alignment: .leading, spacing: 26) {
                            switch lesson.kind {
                            case .sentenceBuilder:
                                sentenceBuilderCanvas
                            case .vocabBlitz:
                                vocabBlitzCanvas
                            case .audioCloze:
                                audioClozeCanvas
                            default:
                                sentenceBuilderCanvas
                            }
                        }
                        .frame(maxWidth: 540, alignment: .leading)
                        .padding(.horizontal, 28)

                        Spacer(minLength: 20)
                    }
                    .frame(maxWidth: .infinity, minHeight: geo.size.height)
                }
            }

            // Full-Width Hairline Bottom Footer (Tints softly on Correct / Try Again)
            minimalBottomFooter
        }
        .onAppear {
            setupGame()
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                activeSlotPulse = true
            }
        }
        .onChange(of: isSpeakingCloze) { _, speaking in
            guard !reduceMotion else { return }
            if speaking {
                withAnimation(.easeInOut(duration: 0.42).repeatForever(autoreverses: true)) {
                    wavePhase = true
                }
            } else {
                withAnimation(.easeOut(duration: 0.2)) {
                    wavePhase = false
                }
            }
        }
        .onReceive(timer) { _ in
            guard lesson.kind == .vocabBlitz, !blitzFinished, secondsRemaining > 0 else { return }
            secondsRemaining -= 1
        }
        #if os(macOS)
        .frame(minWidth: 620, idealWidth: 700, minHeight: 520, idealHeight: 600)
        #endif
    }

    // MARK: - Minimal Top Chrome

    private var minimalTopBar: some View {
        let rose = PlayPalette.readableRose(for: colorScheme)

        return HStack(spacing: 18) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .contentShape(Circle())
                    .silkyHover(cornerRadius: 999, glowColor: .secondary, hoverScale: 1.08, showSheen: false)
            }
            .silkyTactile(pressedScale: 0.92)
            .help("Close lesson")

            // Ultra-clean continuous Sky -> Emerald progress rail
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.09))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [PlayPalette.primaryColor(for: .sky), PlayPalette.primaryColor(for: .emerald)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(14, geo.size.width * lessonProgress))
                        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: lessonProgress)
                }
            }
            .frame(height: 8)

            HStack(spacing: 5) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(rose)
                Text("\(store.playProfile.hearts)")
                    .scaledFont(size: 14, weight: .bold, design: .rounded)
                    .monospacedDigit()
                    .foregroundStyle(rose)
            }
        }
        .padding(.horizontal, 26)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    // MARK: - Sentence Builder Canvas (English Prompt -> 2 Notebook Hairlines -> Centered Tiles)

    private var sentenceBuilderCanvas: some View {
        let exercise = topic.builder
        let lilac = PlayPalette.readableFocusLilac(for: colorScheme)
        let sky = PlayPalette.readableSky(for: colorScheme)

        return VStack(alignment: .leading, spacing: 24) {
            // 1. Quiet Badge + Bold Prompt
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkle")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(lilac)
                    Text("TRANSLATE INTO GERMAN")
                        .scaledFont(size: 11, weight: .bold, design: .rounded)
                        .tracking(0.6)
                        .foregroundStyle(lilac)
                }

                Text("Write this in German")
                    .scaledFont(size: 24, weight: .bold, design: .rounded)
            }

            // 2. Scholar Owl + Clean Speech Pill (English Only while quizzing)
            HStack(alignment: .center, spacing: 16) {
                ScholarOwlCompanionView(size: 64)

                VStack(alignment: .leading, spacing: 10) {
                    Text(exercise.promptEnglish)
                        .scaledFont(size: 17, weight: .semibold, design: .rounded)
                        .fixedSize(horizontal: false, vertical: true)

                    // Post-check reveal: German sentence with inline floating word-gloss popover + audio
                    if builderCheckedCorrect != nil {
                        HStack(spacing: 10) {
                            FancyAudioOrbButton(text: exercise.spokenGerman, showLabel: false, includeSlowButton: true)

                            FlowLayout(spacing: 6) {
                                ForEach(Array(exercise.targetTokens.enumerated()), id: \.offset) { idx, word in
                                    let clean = word.trimmingCharacters(in: .punctuationCharacters)
                                    let gloss = exercise.wordGlosses[word] ?? exercise.wordGlosses[clean] ?? "Tap to hear"
                                    let isFocus = idx == exercise.focusWordIndex
                                    let isPeeking = peekedWordIndex == idx

                                    Button {
                                        NativeAudioEngine.shared.speak(clean, languageId: "german", slow: false)
                                        withAnimation(.spring(response: 0.25, dampingFraction: 0.84)) {
                                            peekedWordIndex = (peekedWordIndex == idx) ? nil : idx
                                        }
                                    } label: {
                                        Text(word)
                                            .scaledFont(size: 14.5, weight: isFocus ? .bold : .semibold, design: .rounded)
                                            .foregroundStyle(isFocus ? lilac : .primary)
                                            .overlay(alignment: .bottom) {
                                                Rectangle()
                                                    .stroke(style: StrokeStyle(lineWidth: 1.3, dash: [2, 2.5]))
                                                    .foregroundStyle(isFocus ? lilac.opacity(0.85) : Color.secondary.opacity(0.45))
                                                    .frame(height: 1)
                                                    .offset(y: 2)
                                            }
                                    }
                                    .buttonStyle(.plain)
                                    .overlay(alignment: .top) {
                                        if isPeeking {
                                            Text(gloss)
                                                .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                                                .foregroundStyle(.primary)
                                                .fixedSize()
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 5)
                                                .background(
                                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                        .fill(.ultraThickMaterial)
                                                        .overlay(
                                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                                .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                                                        )
                                                        .shadow(color: .black.opacity(0.22), radius: 8, y: 4)
                                                )
                                                .offset(y: -34)
                                                .transition(.scale(scale: 0.92).combined(with: .opacity))
                                                .zIndex(10)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.top, 2)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.primary.opacity(0.035))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                        )
                )
            }

            // 3. Clean 2-Line Notebook Answer Area (Drag & Drop Reorderable)
            VStack(alignment: .leading, spacing: 0) {
                Rectangle()
                    .fill(isBuilderTrayTargeted ? sky.opacity(0.65) : Color.primary.opacity(0.14))
                    .frame(height: isBuilderTrayTargeted ? 1.5 : 1)

                ZStack(alignment: .leading) {
                    if builderSelected.isEmpty {
                        Text("Tap or drag tiles here…")
                            .scaledFont(size: 14, weight: .regular, design: .rounded)
                            .foregroundStyle(.secondary.opacity(0.65))
                            .padding(.vertical, 18)
                    } else {
                        FlowLayout(spacing: 8) {
                            ForEach(builderSelected) { tile in
                                let isTargetedTile = targetedBuilderTileId == tile.id && builderCheckedCorrect != true
                                HStack(spacing: 4) {
                                    if isTargetedTile {
                                        Capsule()
                                            .fill(sky)
                                            .frame(width: 3, height: 28)
                                            .transition(.scale.combined(with: .opacity))
                                    }
                                    Button {
                                        guard builderCheckedCorrect != true else { return }
                                        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                            builderSelected.removeAll { $0.id == tile.id }
                                            builderCheckedCorrect = nil
                                        }
                                    } label: {
                                        minimalWordTile(tile.text, isPlaced: true, isUsed: false)
                                    }
                                    .silkyTactile(pressedScale: 0.95)
                                    .draggable(tile.id) {
                                        minimalWordTile(tile.text, isPlaced: true, isUsed: false)
                                    }
                                }
                                .dropDestination(for: String.self) { items, _ in
                                    guard builderCheckedCorrect != true,
                                          let draggedId = items.first else { return false }
                                    return handleBuilderDrop(draggedId: draggedId, beforeTileId: tile.id)
                                } isTargeted: { targeted in
                                    withAnimation(.spring(response: 0.22, dampingFraction: 0.84)) {
                                        targetedBuilderTileId = targeted ? tile.id : (targetedBuilderTileId == tile.id ? nil : targetedBuilderTileId)
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 12)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)

                Rectangle()
                    .fill(isBuilderTrayTargeted ? sky.opacity(0.65) : Color.primary.opacity(0.14))
                    .frame(height: isBuilderTrayTargeted ? 1.5 : 1)
            }
            .contentShape(Rectangle())
            .animation(.spring(response: 0.24, dampingFraction: 0.85), value: isBuilderTrayTargeted)
            .dropDestination(for: String.self) { items, _ in
                guard builderCheckedCorrect != true,
                      let draggedId = items.first else { return false }
                return handleBuilderDrop(draggedId: draggedId, beforeTileId: nil)
            } isTargeted: { targeted in
                isBuilderTrayTargeted = targeted
            }

            // 4. Centered Minimalist Word Bank (Tap or Drag; Drop back to remove)
            FlowLayout(spacing: 10) {
                ForEach(builderPool) { tile in
                    let isUsed = builderSelected.contains(tile)
                    Button {
                        guard !isUsed, builderCheckedCorrect != true else { return }
                        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                        NativeAudioEngine.shared.speak(tile.text, languageId: "german", slow: false)
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            builderSelected.append(tile)
                            builderCheckedCorrect = nil
                        }
                    } label: {
                        minimalWordTile(tile.text, isPlaced: false, isUsed: isUsed)
                    }
                    .silkyTactile(pressedScale: 0.95)
                    .disabled(isUsed || builderCheckedCorrect == true)
                    .draggable(isUsed ? "" : tile.id) {
                        minimalWordTile(tile.text, isPlaced: true, isUsed: false)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 4)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isBuilderBankTargeted ? PlayPalette.readableRose(for: colorScheme).opacity(0.07) : Color.clear)
            )
            .dropDestination(for: String.self) { items, _ in
                guard builderCheckedCorrect != true,
                      let draggedId = items.first,
                      builderSelected.contains(where: { $0.id == draggedId }) else { return false }
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    builderSelected.removeAll { $0.id == draggedId }
                    builderCheckedCorrect = nil
                }
                return true
            } isTargeted: { targeted in
                isBuilderBankTargeted = targeted
            }
        }
    }

    // MARK: - Audio Cloze Canvas (Owl + Audio Bubble -> Open Underlined Sentence -> Centered Tiles)

    private var audioClozeCanvas: some View {
        let cloze = topic.cloze
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let rose = PlayPalette.readableRose(for: colorScheme)
        let nextEmptySlotIndex = clozeSlots.firstIndex(where: { $0 == nil })

        return VStack(alignment: .leading, spacing: 26) {
            // 1. Quiet Badge + Bold Prompt
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "waveform")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(sky)
                    Text("LISTEN & COMPLETE")
                        .scaledFont(size: 11, weight: .bold, design: .rounded)
                        .tracking(0.6)
                        .foregroundStyle(sky)
                }

                Text("Fill in the missing German words")
                    .scaledFont(size: 24, weight: .bold, design: .rounded)
            }

            // 2. Scholar Owl + Clean Speech Bubble with Audio Controls & Meaning
            HStack(alignment: .center, spacing: 16) {
                ScholarOwlCompanionView(size: 64)

                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 10) {
                        Button {
                            NativeAudioEngine.shared.speak(cloze.spokenGerman, languageId: "german", slow: false)
                        } label: {
                            HStack(spacing: 8) {
                                heroWaveformBars(color: .white, isAnimating: isSpeakingCloze && wavePhase)
                                Text(isSpeakingCloze ? "Listening…" : "Listen")
                                    .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(PlayPalette.primaryColor(for: .sky))
                                    .shadow(color: PlayPalette.lipColor(for: .sky), radius: 0, y: 2.5)
                            )
                            .silkyHover(cornerRadius: 999, glowColor: PlayPalette.primaryColor(for: .sky), hoverScale: 1.03)
                        }
                        .silkyTactile(pressedScale: 0.96)

                        Button {
                            NativeAudioEngine.shared.speak(cloze.spokenGerman, languageId: "german", slow: true)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "tortoise.fill")
                                    .font(.system(size: 11.5, weight: .semibold))
                                Text("0.75×")
                                    .scaledFont(size: 12.5, weight: .bold, design: .monospaced)
                            }
                            .foregroundStyle(sky)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(sky.opacity(0.12))
                                    .overlay(Capsule().strokeBorder(sky.opacity(0.28), lineWidth: 1))
                            )
                            .silkyHover(cornerRadius: 999, glowColor: sky, hoverScale: 1.03)
                        }
                        .silkyTactile(pressedScale: 0.96)
                    }

                    Text("“\(cloze.translation)”")
                        .scaledFont(size: 14, weight: .medium, design: .rounded)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.primary.opacity(0.035))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                        )
                )
            }

            // 3. Open Hairline-Framed Cloze Sentence (Tap or Drag into any Blank)
            VStack(alignment: .leading, spacing: 0) {
                Rectangle().fill(Color.primary.opacity(0.14)).frame(height: 1)

                FlowLayout(spacing: 8) {
                    ForEach(Array(cloze.tokens.enumerated()), id: \.offset) { idx, tok in
                        if let word = tok {
                            Text(word)
                                .scaledFont(size: 19, weight: .semibold, design: .rounded)
                                .padding(.vertical, 6)
                        } else {
                            let slotIdx = cloze.tokens.prefix(idx).filter { $0 == nil }.count
                            let filled = slotIdx < clozeSlots.count ? clozeSlots[slotIdx] : nil
                            let isDropTarget = targetedClozeSlotIndex == slotIdx && clozeSolved != true
                            let isActiveTarget = ((slotIdx == nextEmptySlotIndex) && clozeSolved == nil) || isDropTarget
                            let slotAccent: Color = {
                                if clozeSolved == true { return emerald }
                                if clozeSolved == false { return rose }
                                return sky
                            }()

                            Button {
                                guard clozeSolved != true, slotIdx < clozeSlots.count, clozeSlots[slotIdx] != nil else { return }
                                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                    clozeSlots[slotIdx] = nil
                                    clozeSolved = nil
                                }
                            } label: {
                                Text(filled ?? "______")
                                    .scaledFont(size: 16, weight: .bold, design: .rounded)
                                    .foregroundStyle(filled != nil ? slotAccent : (isActiveTarget ? sky : .secondary.opacity(0.6)))
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 6)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(
                                                isDropTarget
                                                ? sky.opacity(0.24)
                                                : (filled != nil
                                                   ? slotAccent.opacity(0.15)
                                                   : (isActiveTarget ? sky.opacity(activeSlotPulse ? 0.13 : 0.06) : Color.primary.opacity(0.03)))
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .strokeBorder(
                                                        isDropTarget ? sky : (filled != nil ? slotAccent.opacity(0.55) : (isActiveTarget ? sky.opacity(0.70) : Color.primary.opacity(0.16))),
                                                        style: StrokeStyle(lineWidth: isDropTarget ? 1.8 : 1.2, dash: (filled == nil && !isDropTarget) ? [4, 3] : [])
                                                    )
                                            )
                                    )
                                    .scaleEffect(isDropTarget ? 1.06 : 1.0)
                                    .animation(.spring(response: 0.25, dampingFraction: 0.82), value: isDropTarget)
                                    .silkyHover(cornerRadius: 10, glowColor: slotAccent, hoverScale: 1.04, isEnabled: filled != nil && clozeSolved != true)
                            }
                            .silkyTactile(pressedScale: 0.96)
                            .draggable(filled ?? "") {
                                if let filled {
                                    minimalWordTile(filled, isPlaced: true, isUsed: false)
                                }
                            }
                            .dropDestination(for: String.self) { items, _ in
                                guard clozeSolved != true,
                                      let dropped = items.first,
                                      !dropped.isEmpty,
                                      cloze.options.contains(dropped),
                                      slotIdx < clozeSlots.count else { return false }
                                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                                NativeAudioEngine.shared.speak(dropped, languageId: "german", slow: false)
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    if let existingIdx = clozeSlots.firstIndex(of: dropped) {
                                        let previous = clozeSlots[slotIdx]
                                        clozeSlots[slotIdx] = dropped
                                        clozeSlots[existingIdx] = previous
                                    } else {
                                        clozeSlots[slotIdx] = dropped
                                    }
                                    clozeSolved = nil
                                }
                                return true
                            } isTargeted: { targeted in
                                targetedClozeSlotIndex = targeted ? slotIdx : (targetedClozeSlotIndex == slotIdx ? nil : targetedClozeSlotIndex)
                            }
                        }
                    }
                }
                .padding(.vertical, 16)

                Rectangle().fill(Color.primary.opacity(0.14)).frame(height: 1)
            }

            // 4. Centered Word Bank
            FlowLayout(spacing: 10) {
                ForEach(cloze.options, id: \.self) { option in
                    let used = clozeSlots.contains(option)
                    Button {
                        guard !used, clozeSolved != true,
                              let emptyIdx = clozeSlots.firstIndex(where: { $0 == nil }) else { return }
                        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                        NativeAudioEngine.shared.speak(option, languageId: "german", slow: false)
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                            clozeSlots[emptyIdx] = option
                            clozeSolved = nil
                        }
                    } label: {
                        minimalWordTile(option, isPlaced: false, isUsed: used)
                    }
                    .silkyTactile(pressedScale: 0.95)
                    .disabled(used || clozeSolved == true)
                    .draggable(option) {
                        minimalWordTile(option, isPlaced: true, isUsed: false)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    // MARK: - 60-Second Vocab Blitz Canvas

    private var vocabBlitzCanvas: some View {
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let rose = PlayPalette.readableRose(for: colorScheme)

        return VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(amber)
                        Text("SPEED MATCH")
                            .scaledFont(size: 11, weight: .bold, design: .rounded)
                            .tracking(0.6)
                            .foregroundStyle(amber)
                    }
                    Text("Tap the matching pairs")
                        .scaledFont(size: 24, weight: .bold, design: .rounded)
                }

                Spacer()

                HStack(spacing: 5) {
                    Image(systemName: "timer")
                        .font(.system(size: 12, weight: .bold))
                    Text("\(secondsRemaining)s")
                        .scaledFont(size: 13.5, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                }
                .foregroundStyle(secondsRemaining <= 10 ? rose : amber)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.primary.opacity(0.06)))
            }

            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 10) {
                    ForEach(leftPairs) { pair in
                        let matched = matchedPairIds.contains(pair.id)
                        let selected = selectedLeftId == pair.id
                        Button {
                            guard !matched, secondsRemaining > 0 else { return }
                            NativeAudioEngine.shared.speak(pair.german, languageId: "german", slow: false)
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                selectedLeftId = pair.id
                            }
                            evaluateBlitzMatch()
                        } label: {
                            matchCard(pair.german, matched: matched, selected: selected)
                        }
                        .silkyTactile(pressedScale: 0.97)
                        .disabled(matched || secondsRemaining == 0)
                    }
                }
                .frame(maxWidth: .infinity)

                VStack(spacing: 10) {
                    ForEach(rightPairs) { pair in
                        let matched = matchedPairIds.contains(pair.id)
                        let selected = selectedRightId == pair.id
                        Button {
                            guard !matched, secondsRemaining > 0 else { return }
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                selectedRightId = pair.id
                            }
                            evaluateBlitzMatch()
                        } label: {
                            matchCard(pair.english, matched: matched, selected: selected)
                        }
                        .silkyTactile(pressedScale: 0.97)
                        .disabled(matched || secondsRemaining == 0)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Minimal Full-Width Bottom Footer (Softly Tints on Feedback)

    private var minimalBottomFooter: some View {
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let rose = PlayPalette.readableRose(for: colorScheme)
        let feedback = currentFeedback

        let barTint: Color = {
            guard let feedback else { return Color.clear }
            return (feedback.isPositive ? emerald : rose).opacity(colorScheme == .dark ? 0.14 : 0.10)
        }()

        return VStack(spacing: 0) {
            Rectangle()
                .fill(
                    feedback != nil
                    ? (feedback!.isPositive ? emerald : rose).opacity(0.32)
                    : Color.primary.opacity(0.12)
                )
                .frame(height: 1)

            HStack(spacing: 14) {
                if let feedback {
                    HStack(spacing: 10) {
                        Image(systemName: feedback.isPositive ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 20, weight: .bold))
                        Text(feedback.message)
                            .scaledFont(size: 14, weight: .bold, design: .rounded)
                            .lineLimit(2)
                    }
                    .foregroundStyle(feedback.isPositive ? emerald : rose)
                    .transition(.opacity.combined(with: .move(edge: .leading)))
                } else {
                    leftFooterAction
                }

                Spacer(minLength: 12)

                rightFooterAction
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 18)
            .background(barTint)
            .animation(.spring(response: 0.32, dampingFraction: 0.86), value: feedback?.message)
        }
    }

    @ViewBuilder
    private var leftFooterAction: some View {
        switch lesson.kind {
        case .audioCloze:
            Button {
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    clozeSlots = Array(repeating: nil, count: max(1, topic.cloze.answers.count))
                    clozeSolved = nil
                }
            } label: {
                Text("RESET")
                    .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1.2)
                    )
                    .silkyHover(cornerRadius: 12, glowColor: .secondary, hoverScale: 1.025, showSheen: false)
            }
            .silkyTactile(pressedScale: 0.96)
            .disabled(clozeSlots.allSatisfy { $0 == nil })
            .opacity(clozeSlots.allSatisfy { $0 == nil } ? 0.45 : 1)

        case .sentenceBuilder:
            Button {
                let nextIdx = builderSelected.count
                guard nextIdx < topic.builder.targetTokens.count else { return }
                let needed = topic.builder.targetTokens[nextIdx]
                if let tile = builderPool.first(where: { $0.text == needed && !builderSelected.contains($0) }) {
                    PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        builderSelected.append(tile)
                    }
                }
            } label: {
                Text("HINT")
                    .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1.2)
                    )
                    .silkyHover(cornerRadius: 12, glowColor: PlayPalette.readableAmber(for: colorScheme), hoverScale: 1.025, showSheen: false)
            }
            .silkyTactile(pressedScale: 0.96)

        default:
            Text("\(topic.matchPairs.count - matchedPairIds.count) pairs left")
                .scaledFont(size: 13, weight: .semibold, design: .rounded)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var rightFooterAction: some View {
        switch lesson.kind {
        case .audioCloze:
            if clozeSolved == true {
                primaryFooterPill(title: "CONTINUE", tone: .emerald) { dismiss() }
            } else {
                let ready = !clozeSlots.contains(nil)
                primaryFooterPill(title: "CHECK", tone: .sky, enabled: ready) { checkClozeAnswer() }
            }

        case .sentenceBuilder:
            if builderCheckedCorrect == true {
                primaryFooterPill(title: "CONTINUE", tone: .emerald) { dismiss() }
            } else {
                primaryFooterPill(title: "CHECK", tone: .sky, enabled: !builderSelected.isEmpty) { checkBuilderAnswer() }
            }

        case .vocabBlitz:
            if blitzFinished {
                primaryFooterPill(title: "CONTINUE", tone: .emerald) { dismiss() }
            } else {
                EmptyView()
            }

        default:
            primaryFooterPill(title: "DONE", tone: .emerald) { dismiss() }
        }
    }

    private func primaryFooterPill(
        title: String,
        tone: TopicAccentTone,
        enabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        let fill = enabled ? PlayPalette.primaryColor(for: tone) : Color.primary.opacity(0.10)
        let lip = enabled ? PlayPalette.lipColor(for: tone) : Color.clear

        return Button(action: action) {
            Text(title)
                .scaledFont(size: 13, weight: .bold, design: .rounded)
                .tracking(0.6)
                .foregroundStyle(enabled ? .white : .secondary.opacity(0.55))
                .padding(.horizontal, 28)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(fill)
                        .shadow(color: lip, radius: 0, y: enabled ? 3 : 0)
                )
                .silkyHover(cornerRadius: 12, glowColor: fill, hoverScale: 1.03, isEnabled: enabled)
        }
        .silkyTactile(pressedScale: 0.96)
        .disabled(!enabled)
    }

    // MARK: - Minimal Tactile Word Tile & Match Card

    private func minimalWordTile(_ text: String, isPlaced: Bool, isUsed: Bool) -> some View {
        let sky = PlayPalette.readableSky(for: colorScheme)
        return Text(text)
            .scaledFont(size: 14.5, weight: .semibold, design: .rounded)
            .foregroundStyle(isPlaced ? .primary : .primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isPlaced ? sky.opacity(0.14) : Color.primary.opacity(0.045))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(
                                isPlaced ? sky.opacity(0.45) : Color.primary.opacity(0.16),
                                lineWidth: 1.2
                            )
                    )
                    .shadow(color: isUsed ? .clear : Color.black.opacity(0.14), radius: 0, y: 2.5)
            )
            .silkyHover(cornerRadius: 12, glowColor: sky, hoverScale: 1.035, isEnabled: !isUsed)
            .opacity(isUsed ? 0.22 : 1.0)
    }

    private func matchCard(_ text: String, matched: Bool, selected: Bool) -> some View {
        let sky = PlayPalette.primaryColor(for: .sky)
        return Text(text)
            .scaledFont(size: 14.5, weight: selected ? .bold : .semibold, design: .rounded)
            .foregroundStyle(selected ? .white : (matched ? .secondary : .primary))
            .strikethrough(matched)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 15)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(selected ? sky : Color.primary.opacity(matched ? 0.02 : 0.045))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(selected ? sky : Color.primary.opacity(0.15), lineWidth: 1.2)
                    )
                    .shadow(color: matched ? .clear : Color.black.opacity(0.14), radius: 0, y: 2.5)
            )
            .silkyHover(cornerRadius: 13, glowColor: sky, hoverScale: 1.02, isEnabled: !matched)
            .opacity(matched ? 0.32 : 1.0)
    }

    private func heroWaveformBars(color: Color, isAnimating: Bool) -> some View {
        HStack(spacing: 2.5) {
            Capsule().fill(color).frame(width: 2.5, height: isAnimating ? 13 : 6)
            Capsule().fill(color).frame(width: 2.5, height: isAnimating ? 7 : 14)
            Capsule().fill(color).frame(width: 2.5, height: isAnimating ? 14 : 8)
            Capsule().fill(color).frame(width: 2.5, height: isAnimating ? 6 : 11)
        }
        .frame(width: 18, height: 15)
    }

    private var currentFeedback: (isPositive: Bool, message: String)? {
        switch lesson.kind {
        case .audioCloze:
            guard let ok = clozeSolved else { return nil }
            return ok
                ? (true, "Sharp ear! +\(earnedXP) XP")
                : (false, "Not quite — tap or drag a blank to try again.")
        case .sentenceBuilder:
            guard let ok = builderCheckedCorrect else { return nil }
            return ok
                ? (true, "Great German! +\(earnedXP) XP")
                : (false, "Try reordering — tap any German word above for a hint.")
        case .vocabBlitz:
            guard blitzFinished else { return nil }
            return (true, "Cleared in \(60 - secondsRemaining)s! +\(earnedXP) XP")
        default:
            return nil
        }
    }

    // MARK: - Drag & Drop Reorder Helper

    private func handleBuilderDrop(draggedId: String, beforeTileId: String?) -> Bool {
        guard !draggedId.isEmpty else { return false }

        if let fromIdx = builderSelected.firstIndex(where: { $0.id == draggedId }) {
            let moving = builderSelected[fromIdx]
            if let beforeTileId,
               let targetIdx = builderSelected.firstIndex(where: { $0.id == beforeTileId }) {
                guard fromIdx != targetIdx else { return false }
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                    builderSelected.remove(at: fromIdx)
                    let adjustedIdx = fromIdx < targetIdx ? max(0, targetIdx - 1) : targetIdx
                    builderSelected.insert(moving, at: min(adjustedIdx, builderSelected.count))
                    builderCheckedCorrect = nil
                }
                return true
            } else {
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                    builderSelected.remove(at: fromIdx)
                    builderSelected.append(moving)
                    builderCheckedCorrect = nil
                }
                return true
            }
        }

        if let poolTile = builderPool.first(where: { $0.id == draggedId }) {
            PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
            NativeAudioEngine.shared.speak(poolTile.text, languageId: "german", slow: false)
            withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                if let beforeTileId,
                   let targetIdx = builderSelected.firstIndex(where: { $0.id == beforeTileId }) {
                    builderSelected.insert(poolTile, at: targetIdx)
                } else {
                    builderSelected.append(poolTile)
                }
                builderCheckedCorrect = nil
            }
            return true
        }
        return false
    }

    // MARK: - Evaluation & Setup

    private func checkClozeAnswer() {
        let ok = zip(clozeSlots, topic.cloze.answers).allSatisfy { $0.0 == $0.1 }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            clozeSolved = ok
        }
        if ok {
            combo = min(4, combo + 1)
            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
            let spoken = topic.cloze.spokenGerman
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 280_000_000)
                NativeAudioEngine.shared.speak(spoken, languageId: "german", slow: false)
            }
            let gained = store.completePlayLesson(lessonId: lesson.id, kind: .audioCloze, baseXP: 20, comboMultiplier: 1)
            earnedXP = gained
            onEarnedXP(gained)
        } else {
            combo = 1
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
            store.deductPlayHeart()
        }
    }

    private func checkBuilderAnswer() {
        let attempt = builderSelected.map(\.text).joined(separator: " ")
        let expected = topic.builder.targetTokens.joined(separator: " ")
        let ok = attempt == expected
        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            builderCheckedCorrect = ok
        }
        if ok {
            combo = min(4, combo + 1)
            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
            let spoken = topic.builder.spokenGerman
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 280_000_000)
                NativeAudioEngine.shared.speak(spoken, languageId: "german", slow: false)
            }
            let gained = store.completePlayLesson(lessonId: lesson.id, kind: .sentenceBuilder, baseXP: 20, comboMultiplier: combo)
            earnedXP = gained
            onEarnedXP(gained)
        } else {
            combo = 1
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
            store.deductPlayHeart()
        }
    }

    private func evaluateBlitzMatch() {
        guard let l = selectedLeftId, let r = selectedRightId else { return }
        if l == r {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                matchedPairIds.insert(l)
                selectedLeftId = nil
                selectedRightId = nil
                combo = min(4, combo + 1)
            }
            if matchedPairIds.count == topic.matchPairs.count {
                blitzFinished = true
                PlaySoundFXEngine.shared.play(.celebrate, enabled: store.playProfile.soundEffectsEnabled)
                let gained = store.completePlayLesson(lessonId: lesson.id, kind: .vocabBlitz, baseXP: 25, comboMultiplier: 1)
                earnedXP = gained
                onEarnedXP(gained)
            } else {
                PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
            }
        } else {
            combo = 1
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
            selectedLeftId = nil
            selectedRightId = nil
        }
    }

    private func setupGame() {
        let b = topic.builder
        builderPool = (b.targetTokens + b.distractors).enumerated().map { WordTile(id: "\($0.offset)-\($0.element)", text: $0.element) }.shuffled()
        builderSelected = []
        builderCheckedCorrect = nil
        peekedWordIndex = nil

        leftPairs = topic.matchPairs.shuffled()
        rightPairs = topic.matchPairs.shuffled()
        matchedPairIds = []
        selectedLeftId = nil
        selectedRightId = nil
        secondsRemaining = 60
        blitzFinished = false

        clozeSlots = Array(repeating: nil, count: max(1, topic.cloze.answers.count))
        clozeSolved = nil
        earnedXP = 0
    }
}

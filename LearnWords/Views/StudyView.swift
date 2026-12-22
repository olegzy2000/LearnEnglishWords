import SwiftUI
import AVFoundation
import UIKit

/// Вкладка «Учёба»: карточки, тест и прогресс.
struct StudyView: View {
    @State private var mode: Int = DemoMode.initialStudyMode

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker(L10n.t("study.title"), selection: $mode) {
                    Text(L10n.t("study.modeFlashcards")).tag(0)
                    Text(L10n.t("study.modeQuiz")).tag(1)
                    Text(L10n.t("study.modeProgress")).tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 6)

                switch mode {
                case 0:
                    FlashcardsView()
                case 1:
                    QuizView()
                default:
                    StudyProgressView()
                }
            }
            .screenBackground()
            .navigationTitle(L10n.t("study.title"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// Озвучка английских слов системным синтезатором (работает офлайн).
final class SpeechService {
    static let shared = SpeechService()

    private let synthesizer = AVSpeechSynthesizer()

    private init() {}

    func speak(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.45
        synthesizer.speak(utterance)
    }
}

// MARK: - Карточки

struct FlashcardsView: View {
    @EnvironmentObject private var library: LibraryViewModel

    @State private var selectedTopics: Set<String> = []
    @State private var favoritesOnly = false
    @State private var remainingIDs: [UUID] = []
    /// Сколько стадий карточки уже открыто (1 — только слово).
    @State private var revealedStages = DemoMode.initialRevealStage + 1
    @State private var answeredCorrect = 0
    @State private var answeredWrong = 0
    @State private var againCounts: [UUID: Int] = [:]
    @State private var isSessionFinished = false
    @State private var isStarted = false

    /// Стартовое число открытых стадий: 1 обычно, 2–3 в демо-режиме скриншотов.
    private var baseRevealed: Int { DemoMode.initialRevealStage + 1 }

    private var currentWord: Word? {
        guard let id = remainingIDs.first else { return nil }
        return library.words.first(where: { $0.id == id })
    }

    /// Стадии текущей карточки: слово → определение → перевод (если заполнен).
    private var stages: [CardStage] {
        guard let word = currentWord else { return [] }
        return StudyEngine.cardStages(for: word)
    }

    private var revealedCount: Int {
        min(revealedStages, max(1, stages.count))
    }

    private var isFullyRevealed: Bool {
        revealedCount >= stages.count
    }

    /// Следующая скрытая стадия карточки.
    private var nextStage: CardStage? {
        guard revealedCount < stages.count else { return nil }
        return stages[revealedCount]
    }

    private var progressValue: Double {
        let done = answeredCorrect + answeredWrong
        let total = done + remainingIDs.count
        guard total > 0 else { return 0 }
        return Double(done) / Double(total)
    }

    var body: some View {
        Group {
            if library.words.isEmpty {
                emptyState
            } else if isSessionFinished {
                sessionFinishedView
            } else if let word = currentWord {
                cardScreen(word)
            } else {
                nothingDueView
            }
        }
        .onAppear {
            guard !isStarted else { return }
            isStarted = true
            // «Все тематики» по умолчанию: выбраны все существующие тематики,
            // чипы снимают или добавляют тематику в текущую сессию.
            if selectedTopics.isEmpty {
                selectedTopics = Set(library.topics)
            }
            startSession()
        }
        .onChange(of: library.topics) { oldTopics, newTopics in
            // Новая тематика подхватывается выбранной, исчезнувшие убираются из выбора.
            let added = Set(newTopics).subtracting(Set(oldTopics))
            if !added.isEmpty {
                selectedTopics.formUnion(added)
            }
            selectedTopics.formIntersection(Set(newTopics))
            if selectedTopics.isEmpty, !newTopics.isEmpty {
                selectedTopics = Set(newTopics)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Spacer()
            IconBadge(systemName: "rectangle.on.rectangle", size: 76)
            Text(L10n.t("study.noWordsTitle"))
                .font(.system(.title2, design: .rounded).weight(.bold))
            Text(L10n.t("study.noWordsSubtitle"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Экран карточки

    private func cardScreen(_ word: Word) -> some View {
        VStack(spacing: 12) {
            topicFilterBar

            VStack(spacing: 6) {
                BrandProgressBar(value: progressValue)
                HStack {
                    Text(L10n.f("card.left", remainingIDs.count))
                    Spacer()
                    Text(L10n.f("card.knownAgain", answeredCorrect, answeredWrong))
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)

            ScrollView {
                VStack(spacing: 16) {
                    flashcard(word)
                    answerButtons(word)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .padding(.top, 4)
    }

    // MARK: Карточка (слово → определение → перевод)

    private func flashcard(_ word: Word) -> some View {
        let visible = Array(stages.prefix(revealedCount))
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(word.topic)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Theme.softFill)
                    .foregroundStyle(Theme.primaryMid)
                    .clipShape(Capsule())
                Spacer()
                cardIconButton(systemName: word.isFavorite ? "star.fill" : "star",
                               color: word.isFavorite ? Theme.star : Theme.primaryMid) {
                    library.toggleFavorite(word.id)
                }
                cardIconButton(systemName: "speaker.wave.2.fill", color: Theme.primaryMid) {
                    SpeechService.shared.speak(word.english)
                }
            }
            .padding(.bottom, 4)

            VStack(spacing: 16) {
                ForEach(visible) { stage in
                    stageView(stage, word: word, isFirst: stage == visible.first)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .contentShape(Rectangle())
            .onTapGesture { revealNext() }
            .animation(.easeInOut(duration: 0.2), value: revealedCount)

            if nextStage != nil {
                HStack(spacing: 6) {
                    Image(systemName: "hand.tap")
                    Text(L10n.t("card.tapHint"))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { revealNext() }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Theme.border, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.07), radius: 16, x: 0, y: 6)
    }

    private func cardIconButton(systemName: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 34, height: 34)
                .background(Theme.softFill)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func stageView(_ stage: CardStage, word: Word, isFirst: Bool) -> some View {
        switch stage {
        case .word:
            Text(word.english)
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
                .lineLimit(3)
                .padding(.horizontal, 4)
        case .definition:
            if !isFirst { stageDivider }
            VStack(spacing: 8) {
                stageLabel(L10n.t("card.definitionLabel"), color: Theme.primaryMid)
                Text(word.definition)
                    .font(.system(size: 19, weight: .medium))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                if !word.example.isEmpty {
                    Text(word.example)
                        .font(.footnote)
                        .italic()
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        case .translation:
            if !isFirst { stageDivider }
            VStack(spacing: 8) {
                stageLabel(L10n.t("card.translationLabel"), color: Theme.primaryMid)
                Text(word.translation)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                if !word.exampleTranslation.isEmpty {
                    Text(word.exampleTranslation)
                        .font(.footnote)
                        .italic()
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    private func stageLabel(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .tracking(0.8)
            .foregroundStyle(color)
    }

    private var stageDivider: some View {
        Rectangle()
            .fill(Theme.border)
            .frame(height: 1)
            .padding(.horizontal, 12)
    }

    // MARK: Кнопки ответа и логика сессии

    @ViewBuilder
    private func answerButtons(_ word: Word) -> some View {
        if isFullyRevealed {
            HStack(spacing: 12) {
                Button {
                    answer(word, correct: false)
                } label: {
                    Label(L10n.t("card.again"), systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(SoftButtonStyle(color: Theme.warning, fill: Theme.warning.opacity(0.16)))

                Button {
                    answer(word, correct: true)
                } label: {
                    Label(L10n.t("card.know"), systemImage: "checkmark")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        } else {
            Button {
                revealNext()
            } label: {
                Label(nextStageTitle, systemImage: "eye.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var nextStageTitle: String {
        guard let nextStage else { return L10n.t("card.tapHint") }
        switch nextStage {
        case .definition: return L10n.t("card.showDefinition")
        case .translation: return L10n.t("card.showTranslation")
        case .word: return L10n.t("card.tapHint")
        }
    }

    private func revealNext() {
        guard nextStage != nil else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            revealedStages = min(revealedCount + 1, stages.count)
        }
    }

    private func answer(_ word: Word, correct: Bool) {
        library.grade(word.id, correct: correct)
        if correct {
            answeredCorrect += 1
            if !remainingIDs.isEmpty {
                remainingIDs.removeFirst()
            }
        } else {
            answeredWrong += 1
            let count = (againCounts[word.id] ?? 0) + 1
            againCounts[word.id] = count
            if !remainingIDs.isEmpty {
                remainingIDs.removeFirst()
            }
            if count <= 2 {
                remainingIDs.append(word.id)
            }
        }
        revealedStages = baseRevealed
        if remainingIDs.isEmpty {
            isSessionFinished = true
        }
    }

    private func startSession() {
        let pool = library.studyPool(topics: selectedTopics, favoritesOnly: favoritesOnly)
        remainingIDs = StudyEngine.studyQueue(from: pool).map { $0.id }
        againCounts = [:]
        answeredCorrect = 0
        answeredWrong = 0
        revealedStages = baseRevealed
        isSessionFinished = false
    }

    private func repeatAll() {
        let pool = library.studyPool(topics: selectedTopics, favoritesOnly: favoritesOnly)
        var ids = pool.map { $0.id }
        ids.shuffle()
        remainingIDs = ids
        againCounts = [:]
        answeredCorrect = 0
        answeredWrong = 0
        revealedStages = baseRevealed
        isSessionFinished = false
    }

    // MARK: Фильтры и пустые состояния

    private var topicFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(library.topics, id: \.self) { topic in
                    Button {
                        toggleTopic(topic)
                    } label: {
                        ChipLabel(title: topic, isOn: selectedTopics.contains(topic))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    favoritesOnly.toggle()
                    startSession()
                } label: {
                    ChipLabel(title: L10n.t("study.favorites"), isOn: favoritesOnly)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
    }

    private func toggleTopic(_ topic: String) {
        if selectedTopics.contains(topic) {
            selectedTopics.remove(topic)
            // Пустой выбор не оставляем: сняли последнюю тематику — снова выбраны все.
            if selectedTopics.isEmpty {
                selectedTopics = Set(library.topics)
            }
        } else {
            selectedTopics.insert(topic)
        }
        startSession()
    }

    private var nothingDueView: some View {
        VStack(spacing: 14) {
            Spacer()
            IconBadge(systemName: "checkmark.seal.fill", size: 76)
            Text(L10n.t("study.nothingDueTitle"))
                .font(.system(.title2, design: .rounded).weight(.bold))
            Text(L10n.t("study.nothingDueSubtitle"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button {
                repeatAll()
            } label: {
                Label(L10n.t("study.reviewAll"), systemImage: "arrow.clockwise")
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 32)
            .padding(.top, 4)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var sessionFinishedView: some View {
        VStack(spacing: 14) {
            Spacer()
            IconBadge(systemName: "checkmark.circle.fill", color: Theme.success, size: 76)
            Text(L10n.t("study.sessionDoneTitle"))
                .font(.system(.title2, design: .rounded).weight(.bold))
            Text(L10n.f("study.sessionDoneDetails", answeredCorrect, answeredWrong))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button {
                startSession()
            } label: {
                Label(L10n.t("study.restart"), systemImage: "arrow.clockwise")
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 32)
            .padding(.top, 4)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Тест

struct QuizView: View {
    @EnvironmentObject private var library: LibraryViewModel

    @State private var questions: [StudyEngine.QuizQuestion] = []
    @State private var currentIndex = 0
    @State private var selectedOption: Int?
    @State private var results: [Bool] = []
    @State private var isFinished = false
    @State private var isStarted = false

    private var currentQuestion: StudyEngine.QuizQuestion? {
        guard currentIndex >= 0, currentIndex < questions.count else { return nil }
        return questions[currentIndex]
    }

    var body: some View {
        Group {
            if library.words.count < 2 {
                notEnoughWordsView
            } else if isFinished {
                resultView
            } else if let question = currentQuestion {
                questionView(question)
            } else {
                startView
            }
        }
        .onAppear {
            guard !isStarted else { return }
            isStarted = true
            if DemoMode.quizAutoStart {
                startQuiz()
            }
        }
    }

    private var notEnoughWordsView: some View {
        VStack(spacing: 14) {
            Spacer()
            IconBadge(systemName: "checklist", size: 76)
            Text(L10n.t("quiz.minWordsTitle"))
                .font(.system(.title2, design: .rounded).weight(.bold))
            Text(L10n.t("quiz.minWordsSubtitle"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var startView: some View {
        VStack(spacing: 14) {
            Spacer()
            IconBadge(systemName: "checklist", size: 76)
            Text(L10n.t("quiz.startTitle"))
                .font(.system(.title2, design: .rounded).weight(.bold))
            Text(L10n.t("quiz.startSubtitle"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button {
                startQuiz()
            } label: {
                Label(L10n.t("quiz.start"), systemImage: "play.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 32)
            .padding(.top, 4)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func questionView(_ question: StudyEngine.QuizQuestion) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(spacing: 6) {
                    BrandProgressBar(value: Double(currentIndex) / Double(max(1, questions.count)))
                    HStack {
                        Text(L10n.f("quiz.questionOf", currentIndex + 1, questions.count))
                        Spacer()
                        Text(L10n.f("quiz.correctCount", results.filter { $0 }.count))
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                }

                VStack(spacing: 8) {
                    Text(question.word.topic.uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(0.8)
                        .foregroundStyle(Theme.primaryMid)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Theme.softFill)
                        .clipShape(Capsule())
                    Text(question.word.english)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.6)
                        .lineLimit(3)
                    Text(L10n.t(question.usesTranslation ? "quiz.chooseTranslation" : "quiz.chooseMeaning"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)

                ForEach(Array(question.options.enumerated()), id: \.offset) { pair in
                    optionButton(question: question, index: pair.offset, option: pair.element)
                }

                if selectedOption != nil {
                    Button {
                        goNext()
                    } label: {
                        Label(currentIndex + 1 < questions.count ? L10n.t("quiz.next") : L10n.t("quiz.showResult"),
                              systemImage: "arrow.right")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 4)
                }
            }
            .padding(16)
        }
    }

    private func optionButton(question: StudyEngine.QuizQuestion, index: Int, option: String) -> some View {
        let revealed = selectedOption != nil
        let isSelected = selectedOption == index
        let isCorrect = index == question.correctIndex
        let letters = ["A", "B", "C", "D", "E", "F"]

        var background = Theme.card
        var border = Theme.border
        var badgeFill = Theme.softFill
        var badgeText: Color = Theme.textPrimary
        if revealed {
            if isCorrect {
                background = Theme.success.opacity(0.14)
                border = Theme.success
                badgeFill = Theme.success
                badgeText = .white
            } else if isSelected {
                background = Theme.danger.opacity(0.12)
                border = Theme.danger
                badgeFill = Theme.danger
                badgeText = .white
            }
        }

        return Button {
            select(option: index, question: question)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                Text(index < letters.count ? letters[index] : "\(index + 1)")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(badgeText)
                    .frame(width: 28, height: 28)
                    .background(badgeFill)
                    .clipShape(Circle())
                Text(option)
                    .font(.system(.body, design: .rounded).weight(.medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if revealed && isCorrect {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.success)
                } else if revealed && isSelected {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.danger)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(border, lineWidth: revealed && (isCorrect || isSelected) ? 2 : 1)
            )
            .opacity(revealed && !isCorrect && !isSelected ? 0.55 : 1)
        }
        .buttonStyle(.plain)
        .disabled(revealed)
    }

    private func select(option index: Int, question: StudyEngine.QuizQuestion) {
        guard selectedOption == nil else { return }
        selectedOption = index
        let correct = index == question.correctIndex
        results.append(correct)
        library.grade(question.word.id, correct: correct)
    }

    private func goNext() {
        selectedOption = nil
        if currentIndex + 1 < questions.count {
            currentIndex += 1
        } else {
            isFinished = true
        }
    }

    private func startQuiz() {
        questions = StudyEngine.makeQuiz(from: library.words, questionCount: 10)
        currentIndex = 0
        selectedOption = nil
        results = []
        isFinished = false
    }

    private var resultView: some View {
        let correctCount = results.filter { $0 }.count
        let total = max(1, results.count)
        let wrongQuestions = questions.enumerated()
            .filter { $0.offset < results.count && !results[$0.offset] }
            .map { $0.element }
        let allCorrect = correctCount == results.count && !results.isEmpty
        return ScrollView {
            VStack(spacing: 14) {
                IconBadge(systemName: allCorrect ? "trophy.fill" : "chart.bar.fill", size: 76)
                Text(L10n.f("quiz.resultOf", correctCount, results.count))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                Text(L10n.f("quiz.accuracy", Int((Double(correctCount) / Double(total) * 100).rounded())))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                if !wrongQuestions.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.t("quiz.wrongWords"))
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .padding(.top, 6)
                        ForEach(wrongQuestions) { question in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(question.word.english)
                                    .font(.subheadline.weight(.semibold))
                                Text(StudyEngine.answerText(for: question.word))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .cardStyle(padding: 12, radius: 14)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button {
                    startQuiz()
                } label: {
                    Label(L10n.t("quiz.tryAgain"), systemImage: "arrow.clockwise")
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 4)
            }
            .padding(16)
        }
    }
}

// MARK: - Прогресс

struct StudyProgressView: View {
    @EnvironmentObject private var library: LibraryViewModel

    var body: some View {
        let stats = library.studyStats()
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    statCard(title: L10n.t("progress.total"), value: "\(stats.total)", icon: "book.closed.fill", color: Theme.primary)
                    statCard(title: L10n.t("progress.new"), value: "\(stats.newCount)", icon: "sparkles", color: Theme.primaryMid)
                    statCard(title: L10n.t("progress.due"), value: "\(stats.dueCount)", icon: "arrow.clockwise", color: Theme.warning)
                    statCard(title: L10n.t("progress.learned"), value: "\(stats.learnedCount)", icon: "checkmark.seal.fill", color: Theme.success)
                    statCard(title: L10n.t("progress.accuracy"), value: "\(stats.accuracy)%", icon: "target", color: Theme.primaryMid)
                    statCard(title: L10n.t("progress.favorites"), value: "\(stats.favoriteCount)", icon: "star.fill", color: Theme.star)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.t("progress.path"))
                        .font(.system(.headline, design: .rounded).weight(.bold))
                    BrandProgressBar(value: stats.total > 0 ? Double(stats.learnedCount) / Double(stats.total) : 0)
                    Text(L10n.f("progress.pathDetails", stats.learnedCount, stats.total, stats.correct, stats.wrong))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()
            }
            .padding(16)
        }
    }

    private func statCard(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            IconBadge(systemName: icon, color: color, size: 36)
            Text(value)
                .font(.system(.title2, design: .rounded).weight(.bold))
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(padding: 14, radius: 18)
    }
}


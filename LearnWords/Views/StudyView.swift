import SwiftUI
import AVFoundation
import UIKit

/// Вкладка «Учёба»: карточки, тест и прогресс.
struct StudyView: View {
    @State private var mode: Int = DemoMode.initialStudyMode

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Режим", selection: $mode) {
                    Text("Карточки").tag(0)
                    Text("Тест").tag(1)
                    Text("Прогресс").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 4)

                switch mode {
                case 0:
                    FlashcardsView()
                case 1:
                    QuizView()
                default:
                    StudyProgressView()
                }
            }
            .navigationTitle("Учёба")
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
    @State private var isFlipped = DemoMode.flashcardsStartFlipped
    @State private var answeredCorrect = 0
    @State private var answeredWrong = 0
    @State private var againCounts: [UUID: Int] = [:]
    @State private var isSessionFinished = false
    @State private var isStarted = false

    private var currentWord: Word? {
        guard let id = remainingIDs.first else { return nil }
        return library.words.first(where: { $0.id == id })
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
                ContentUnavailableView {
                    Label("Слов пока нет", systemImage: "rectangle.on.rectangle")
                } description: {
                    Text("Добавьте слова на вкладке «Слова» или импортируйте файл — и возвращайтесь повторять.")
                }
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
            startSession()
        }
    }

    private func cardScreen(_ word: Word) -> some View {
        VStack(spacing: 12) {
            topicFilterBar

            ProgressView(value: progressValue)
                .padding(.horizontal)

            HStack {
                Text("Осталось: \(remainingIDs.count)")
                Spacer()
                Text("Знаю: \(answeredCorrect) · Ещё раз: \(answeredWrong)")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal)

            ScrollView {
                VStack(spacing: 16) {
                    flashcard(word)
                    answerButtons(word)
                }
                .padding(.horizontal)
                .padding(.bottom, 16)
            }
        }
        .padding(.top, 4)
    }

    // MARK: Карточка и ответы

    private func flashcard(_ word: Word) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(word.topic)
                    .font(.caption)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.15))
                    .clipShape(Capsule())
                Spacer()
                Button {
                    library.toggleFavorite(word.id)
                } label: {
                    Image(systemName: word.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(word.isFavorite ? Color.yellow : Color.secondary)
                }
                .buttonStyle(.plain)
                Button {
                    SpeechService.shared.speak(word.english)
                } label: {
                    Image(systemName: "speaker.wave.2")
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 8)
            Text(word.english)
                .font(.system(size: 34, weight: .bold))
                .minimumScaleFactor(0.5)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)

            if isFlipped {
                Divider()
                Text(word.translation)
                    .font(.title3.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
                if !word.example.isEmpty {
                    Text(word.example)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .multilineTextAlignment(.center)
                    if !word.exampleTranslation.isEmpty {
                        Text(word.exampleTranslation)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .multilineTextAlignment(.center)
                    }
                }
            } else {
                Text("Нажмите на карточку, чтобы увидеть перевод")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            Spacer(minLength: 8)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 320)
        .background(Color(UIColor.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) {
                isFlipped.toggle()
            }
        }
    }

    @ViewBuilder
    private func answerButtons(_ word: Word) -> some View {
        if isFlipped {
            HStack(spacing: 12) {
                Button {
                    answer(word, correct: false)
                } label: {
                    Label("Ещё раз", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)

                Button {
                    answer(word, correct: true)
                } label: {
                    Label("Знаю", systemImage: "checkmark")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
            }
            .controlSize(.large)
        } else {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isFlipped = true
                }
            } label: {
                Label("Показать перевод", systemImage: "eye")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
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
        isFlipped = DemoMode.flashcardsStartFlipped
        if remainingIDs.isEmpty {
            isSessionFinished = true
        }
    }

    // MARK: Сессия и фильтры

    private func startSession() {
        let pool = library.studyPool(topics: selectedTopics, favoritesOnly: favoritesOnly)
        remainingIDs = StudyEngine.studyQueue(from: pool).map { $0.id }
        againCounts = [:]
        answeredCorrect = 0
        answeredWrong = 0
        isFlipped = DemoMode.flashcardsStartFlipped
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
        isFlipped = DemoMode.flashcardsStartFlipped
        isSessionFinished = false
    }

    private var topicFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    selectedTopics = []
                    startSession()
                } label: {
                    filterChip(title: "Все тематики", isOn: selectedTopics.isEmpty)
                }
                .buttonStyle(.plain)

                ForEach(library.topics, id: \.self) { topic in
                    Button {
                        toggleTopic(topic)
                    } label: {
                        filterChip(title: topic, isOn: selectedTopics.contains(topic))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    favoritesOnly.toggle()
                    startSession()
                } label: {
                    filterChip(title: "★ Избранное", isOn: favoritesOnly)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal)
        }
    }

    private func filterChip(title: String, isOn: Bool) -> some View {
        Text(title)
            .font(.caption)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isOn ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.12))
            .clipShape(Capsule())
    }

    private func toggleTopic(_ topic: String) {
        if selectedTopics.contains(topic) {
            selectedTopics.remove(topic)
        } else {
            selectedTopics.insert(topic)
        }
        startSession()
    }

    private var nothingDueView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.seal")
                .font(.system(size: 44))
                .foregroundStyle(.green)
            Text("На сегодня всё")
                .font(.title2.weight(.semibold))
            Text("Нет слов к повторению. Можно повторить все слова из выбранных тематик.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button {
                repeatAll()
            } label: {
                Label("Повторить все слова", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Spacer()
        }
        .padding()
    }

    private var sessionFinishedView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 44))
                .foregroundStyle(.green)
            Text("Сессия завершена")
                .font(.title2.weight(.semibold))
            Text("Верных ответов: \(answeredCorrect)\n«Ещё раз»: \(answeredWrong)")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button {
                startSession()
            } label: {
                Label("Начать заново", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Spacer()
        }
        .padding()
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
                ContentUnavailableView {
                    Label("Нужно минимум 2 слова", systemImage: "checklist")
                } description: {
                    Text("Добавьте или импортируйте слова, чтобы пройти тест.")
                }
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

    private var startView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checklist")
                .font(.system(size: 44))
                .foregroundStyle(Color.accentColor)
            Text("Тест по словам")
                .font(.title2.weight(.semibold))
            Text("10 вопросов с вариантами перевода. Слова выбираются случайно из всех тематик.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button {
                startQuiz()
            } label: {
                Label("Начать тест", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 32)
            Spacer()
        }
        .padding()
    }

    private func questionView(_ question: StudyEngine.QuizQuestion) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Вопрос \(currentIndex + 1) из \(questions.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Верно: \(results.filter { $0 }.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: Double(currentIndex), total: Double(max(1, questions.count)))

                VStack(spacing: 6) {
                    Text(question.word.topic)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(question.word.english)
                        .font(.system(size: 30, weight: .bold))
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.6)
                    Text("Выберите перевод")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)

                ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                    optionButton(question: question, index: index, option: option)
                }

                if selectedOption != nil {
                    Button {
                        goNext()
                    } label: {
                        Label(currentIndex + 1 < questions.count ? "Далее" : "Показать результат", systemImage: "arrow.right")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
            .padding()
        }
    }

    private func optionButton(question: StudyEngine.QuizQuestion, index: Int, option: String) -> some View {
        let revealed = selectedOption != nil
        let isSelected = selectedOption == index
        let isCorrect = index == question.correctIndex

        var background = Color(UIColor.secondarySystemBackground)
        var border = Color.clear
        if revealed {
            if isCorrect {
                background = Color.green.opacity(0.25)
                border = Color.green
            } else if isSelected {
                background = Color.red.opacity(0.25)
                border = Color.red
            }
        }

        return Button {
            select(option: index, question: question)
        } label: {
            HStack {
                Text(option)
                    .multilineTextAlignment(.leading)
                Spacer()
                if revealed && isCorrect {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else if revealed && isSelected {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.red)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(border, lineWidth: 2)
            )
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
        return ScrollView {
            VStack(spacing: 16) {
                Image(systemName: correctCount == results.count && !results.isEmpty ? "trophy.fill" : "chart.bar.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Color.accentColor)
                Text("\(correctCount) из \(results.count)")
                    .font(.largeTitle.weight(.bold))
                Text("Точность: \(Int((Double(correctCount) / Double(total) * 100).rounded()))%")
                    .foregroundStyle(.secondary)
                if !wrongQuestions.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Слова с ошибками")
                            .font(.headline)
                        ForEach(wrongQuestions) { question in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(question.word.english)
                                    .font(.subheadline.weight(.semibold))
                                Text(question.word.translation)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(Color(UIColor.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button {
                    startQuiz()
                } label: {
                    Label("Пройти ещё раз", systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding()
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
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    statCard(title: "Всего слов", value: "\(stats.total)", icon: "book.closed", color: .accentColor)
                    statCard(title: "Новых", value: "\(stats.newCount)", icon: "sparkles", color: .blue)
                    statCard(title: "К повторению", value: "\(stats.dueCount)", icon: "arrow.clockwise", color: .orange)
                    statCard(title: "Выучено", value: "\(stats.learnedCount)", icon: "checkmark.seal.fill", color: .green)
                    statCard(title: "Точность", value: "\(stats.accuracy)%", icon: "target", color: .purple)
                    statCard(title: "В избранном", value: "\(stats.favoriteCount)", icon: "star.fill", color: .yellow)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Ход изучения")
                        .font(.headline)
                    ProgressView(value: stats.total > 0 ? Double(stats.learnedCount) / Double(stats.total) : 0)
                    Text("Выучено \(stats.learnedCount) из \(stats.total) слов. Верных ответов: \(stats.correct), ошибок: \(stats.wrong).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(UIColor.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                Text("Интервалы повторения: 10 минут → 1 день → 3 дня → 7 дней → 14 дней → 30 дней → 60 дней. Ответ «Ещё раз» возвращает слово в начало.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
    }

    private func statCard(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .foregroundStyle(color)
            Text(value)
                .font(.title2.weight(.bold))
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(UIColor.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

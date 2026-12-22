import Foundation

/// Логика изучения слов: интервальное повторение (упрощённый SM-2),
/// очередь на повторение, статистика и генерация вопросов теста.
enum StudyEngine {
    /// Интервалы после успешных ответов: 10 минут, 1, 3, 7, 14, 30 и 60 дней.
    static let reviewIntervals: [TimeInterval] = [
        10 * 60,
        24 * 60 * 60,
        3 * 24 * 60 * 60,
        7 * 24 * 60 * 60,
        14 * 24 * 60 * 60,
        30 * 24 * 60 * 60,
        60 * 24 * 60 * 60,
    ]

    // MARK: - Состояние слова

    static func isNew(_ word: Word) -> Bool {
        word.reviewLevel == 0 && word.reviewDueDate == nil
    }

    /// Слово выучено, если на него ответили верно (уровень ≥ 1). Ответ «Ещё раз»
    /// сбрасывает уровень к нулю — слово снова считается невыученным.
    static func isLearned(_ word: Word) -> Bool {
        word.reviewLevel >= 1
    }

    static func isDue(_ word: Word, now: Date = Date()) -> Bool {
        guard let due = word.reviewDueDate else { return true }
        return due <= now
    }

    static func status(for word: Word, now: Date = Date()) -> StudyStatus {
        if isNew(word) { return .new }
        if isDue(word, now: now) { return .due }
        if isLearned(word) { return .learned }
        return .reviewing
    }

    static func statusTitle(for word: Word, now: Date = Date()) -> String {
        status(for: word, now: now).title
    }

    // MARK: - Стадии карточки

    /// Стадии карточки: слово → определение на простом английском → русский перевод.
    /// Стадия перевода отсутствует, если перевод не заполнен.
    static func cardStages(for word: Word) -> [CardStage] {
        var stages: [CardStage] = [.word]
        if !word.definition.isEmpty { stages.append(.definition) }
        if !word.translation.isEmpty { stages.append(.translation) }
        return stages
    }

    // MARK: - Оценка ответа

    /// correct == true — «Знаю»: поднимаем ступень и ставим следующий срок.
    /// correct == false — «Ещё раз»: сбрасываем ступень, слово снова в очереди.
    static func applyAnswer(to word: inout Word, correct: Bool, now: Date = Date()) {
        if correct {
            word.correctCount += 1
            word.reviewLevel = min(word.reviewLevel + 1, reviewIntervals.count)
            let index = max(0, min(word.reviewLevel - 1, reviewIntervals.count - 1))
            word.reviewDueDate = now.addingTimeInterval(reviewIntervals[index])
        } else {
            word.wrongCount += 1
            word.reviewLevel = 0
            word.reviewDueDate = now
        }
    }

    // MARK: - Очередь на повторение

    /// Слова к повторению: сначала самые «просроченные» и новые.
    static func studyQueue(from words: [Word], now: Date = Date()) -> [Word] {
        words
            .filter { isDue($0, now: now) }
            .sorted { lhs, rhs in
                let left = lhs.reviewDueDate ?? .distantPast
                let right = rhs.reviewDueDate ?? .distantPast
                if left != right { return left < right }
                return lhs.english.localizedCaseInsensitiveCompare(rhs.english) == .orderedAscending
            }
    }

    // MARK: - Статистика

    struct StudyStats: Equatable {
        var total = 0
        var newCount = 0
        var dueCount = 0
        var learnedCount = 0
        var correct = 0
        var wrong = 0
        var favoriteCount = 0

        var accuracy: Int {
            let attempts = correct + wrong
            guard attempts > 0 else { return 0 }
            return Int((Double(correct) / Double(attempts) * 100).rounded())
        }
    }

    static func stats(for words: [Word], now: Date = Date()) -> StudyStats {
        var result = StudyStats()
        result.total = words.count
        for word in words {
            if isNew(word) {
                result.newCount += 1
            } else if isDue(word, now: now) {
                result.dueCount += 1
            }
            if isLearned(word) {
                result.learnedCount += 1
            }
            result.correct += word.correctCount
            result.wrong += word.wrongCount
            if word.isFavorite {
                result.favoriteCount += 1
            }
        }
        return result
    }

    // MARK: - Тест

    struct QuizQuestion: Identifiable, Equatable {
        let id = UUID()
        let word: Word
        /// true — вопрос на русский перевод; false — на английское определение.
        let usesTranslation: Bool
        let options: [String]
        let correctIndex: Int
    }

    /// Правильный ответ слова: русский перевод, а если его нет — определение.
    static func answerText(for word: Word) -> String {
        word.translation.isEmpty ? word.definition : word.translation
    }

    /// Случайные вопросы с 4 вариантами ответа: переводы (или определения) других слов.
    /// Если слов меньше двух или варианты не собираются — возвращает меньше вопросов.
    static func makeQuiz(from words: [Word], questionCount: Int = 10) -> [QuizQuestion] {
        let quizable = words.filter { !answerText(for: $0).isEmpty }
        guard quizable.count >= 2 else { return [] }
        var generator = SystemRandomNumberGenerator()
        let pool = quizable.shuffled(using: &generator)
        let chosen = Array(pool.prefix(min(questionCount, pool.count)))
        var questions: [QuizQuestion] = []
        for word in chosen {
            let answer = answerText(for: word)
            let usesTranslation = !word.translation.isEmpty

            /// Варианты ответа из других слов: sameTopic == true — только из тематики
            /// текущего слова, false — из остальных тематик.
            func candidates(translation: Bool, sameTopic: Bool) -> [String] {
                Set(quizable.compactMap { other -> String? in
                    guard other.id != word.id else { return nil }
                    guard sameTopic == (other.topic == word.topic) else { return nil }
                    guard (!other.translation.isEmpty) == translation else { return nil }
                    let text = answerText(for: other)
                    return text == answer ? nil : text
                }).map { $0 }
            }

            // Сначала варианты из той же тематики, затем — из остальных.
            var distractors = candidates(translation: usesTranslation, sameTopic: true)
            distractors.shuffle(using: &generator)
            var options = Array(distractors.prefix(3))
            if options.count < 3 {
                var sameTopicFallback = candidates(translation: !usesTranslation, sameTopic: true)
                sameTopicFallback.removeAll { options.contains($0) }
                sameTopicFallback.shuffle(using: &generator)
                options.append(contentsOf: sameTopicFallback.prefix(3 - options.count))
            }
            if options.count < 3 {
                var otherTopics = candidates(translation: usesTranslation, sameTopic: false)
                otherTopics.removeAll { options.contains($0) }
                otherTopics.shuffle(using: &generator)
                options.append(contentsOf: otherTopics.prefix(3 - options.count))
            }
            if options.count < 3 {
                var otherTopicsFallback = candidates(translation: !usesTranslation, sameTopic: false)
                otherTopicsFallback.removeAll { options.contains($0) }
                otherTopicsFallback.shuffle(using: &generator)
                options.append(contentsOf: otherTopicsFallback.prefix(3 - options.count))
            }
            options.append(answer)
            options.shuffle(using: &generator)
            guard let correctIndex = options.firstIndex(of: answer) else { continue }
            questions.append(QuizQuestion(word: word, usesTranslation: usesTranslation, options: options, correctIndex: correctIndex))
        }
        return questions
    }
}

/// Статус слова для списка и бейджей.
enum StudyStatus {
    case new, due, reviewing, learned

    var title: String {
        switch self {
        case .learned: return L10n.t("status.learned")
        case .new: return L10n.t("status.new")
        case .due: return L10n.t("status.due")
        case .reviewing: return L10n.t("status.reviewing")
        }
    }
}

/// Стадия показа карточки слова.
enum CardStage: Int, CaseIterable, Identifiable {
    case word = 0
    case definition = 1
    case translation = 2

    var id: Int { rawValue }
}

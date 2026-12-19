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

    static func isLearned(_ word: Word) -> Bool {
        word.reviewLevel >= reviewIntervals.count
    }

    static func isDue(_ word: Word, now: Date = Date()) -> Bool {
        guard let due = word.reviewDueDate else { return true }
        return due <= now
    }

    static func statusTitle(for word: Word, now: Date = Date()) -> String {
        if isLearned(word) { return "выучено" }
        if isNew(word) { return "новое" }
        if isDue(word, now: now) { return "к повторению" }
        return "повторение"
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
        let options: [String]
        let correctIndex: Int
    }

    /// Случайные вопросы с 4 вариантами перевода (переводы других слов).
    /// Если слов меньше двух или варианты не собираются — возвращает меньше вопросов.
    static func makeQuiz(from words: [Word], questionCount: Int = 10) -> [QuizQuestion] {
        guard words.count >= 2 else { return [] }
        var generator = SystemRandomNumberGenerator()
        let pool = words.shuffled(using: &generator)
        let chosen = Array(pool.prefix(min(questionCount, pool.count)))
        var questions: [QuizQuestion] = []
        for word in chosen {
            let translations = Set(words.filter { $0.id != word.id }.map { $0.translation })
            var distractors = Array(translations.filter { $0 != word.translation })
            distractors.shuffle(using: &generator)
            var options = Array(distractors.prefix(3))
            options.append(word.translation)
            options.shuffle(using: &generator)
            guard let correctIndex = options.firstIndex(of: word.translation) else { continue }
            questions.append(QuizQuestion(word: word, options: options, correctIndex: correctIndex))
        }
        return questions
    }
}

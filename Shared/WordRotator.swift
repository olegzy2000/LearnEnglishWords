import Foundation

/// Детерминированная ротация слов: одно и то же слово в один и тот же момент
/// времени для приложения и виджета (без хранения состояния).
enum WordRotator {
    /// Номер «слота» времени: слот меняется ровно каждые `interval` секунд.
    static func slot(for date: Date, interval: Int) -> Int {
        let step = max(AppConfig.minimumIntervalSeconds, interval)
        return Int(floor(date.timeIntervalSince1970 / Double(step)))
    }

    /// Индекс слова из отсортированного списка для указанного слота.
    static func wordIndex(slot: Int, count: Int, shuffle: Bool, seed: Int) -> Int {
        guard count > 1 else { return 0 }
        if !shuffle {
            let remainder = slot % count
            return remainder < 0 ? remainder + count : remainder
        }
        let cycle = floorDivide(slot, count)
        let offset = slot - cycle * count
        let order = permutation(count: count, cycle: cycle, seed: seed)
        return order[offset]
    }

    /// Момент, когда слово сменится на следующее.
    static func nextChangeDate(after date: Date, interval: Int) -> Date {
        let step = max(AppConfig.minimumIntervalSeconds, interval)
        let currentSlot = slot(for: date, interval: step)
        return Date(timeIntervalSince1970: Double(currentSlot + 1) * Double(step))
    }

    /// Детерминированная перестановка индексов 0..<count для цикла `cycle`.
    /// В пределах одного цикла каждое слово встречается ровно один раз.
    static func permutation(count: Int, cycle: Int, seed: Int) -> [Int] {
        var result = Array(0..<count)
        guard count > 1 else { return result }
        let mixedSeed = UInt64(bitPattern: Int64(seed)) ^ (UInt64(bitPattern: Int64(cycle)) &* 0x9E3779B97F4A7C15)
        var rng = SplitMix64(seed: mixedSeed)
        var i = count - 1
        while i > 0 {
            let j = rng.nextInt(upperBound: i + 1)
            result.swapAt(i, j)
            i -= 1
        }
        return result
    }

    /// Целочисленное деление с округлением вниз (для отрицательных слотов).
    private static func floorDivide(_ a: Int, _ b: Int) -> Int {
        let q = a / b
        let r = a % b
        return (r != 0 && ((r < 0) != (b < 0))) ? q - 1 : q
    }
}

/// Простой воспроизводимый генератор случайных чисел (SplitMix64).
struct SplitMix64 {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func nextInt(upperBound: Int) -> Int {
        guard upperBound > 0 else { return 0 }
        return Int(next() % UInt64(upperBound))
    }
}

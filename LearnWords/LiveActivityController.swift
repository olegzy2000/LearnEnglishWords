import ActivityKit
import AVFoundation
import Combine
import Foundation

/// Управление Live Activity «Карточка на экране блокировки» и фоновой сменой слов.
///
/// Live Activity не умеет обновляться по таймеру сама (у неё нет timeline, а push
/// на бесплатном Apple ID недоступен). Поэтому, пока карточка включена, приложение
/// остаётся работать в фоне (проигрывает тишину в режиме фонового аудио) и в момент
/// смены слота обновляет карточку. Слово идёт по кругу: после последнего — первое.
final class LiveActivityController: ObservableObject {
    /// Карточка сейчас показана.
    @Published private(set) var isRunning = false
    /// Live Activities разрешены в настройках iOS.
    @Published private(set) var isAvailable = ActivityAuthorizationInfo().areActivitiesEnabled

    /// Карточка пропала: пользователь смахнул (.dismissed) или система завершила (.ended).
    var onStopped: ((ActivityState) -> Void)?

    private var activityID: String?
    private var timer: Timer?
    private var stateTask: Task<Void, Never>?
    private var keepAlive: SilentAudioKeepAlive?

    /// Приводит карточку в соответствие с тумблером в настройках.
    func apply(enabled: Bool) {
        isAvailable = ActivityAuthorizationInfo().areActivitiesEnabled
        if enabled {
            startIfNeeded()
        } else {
            end()
        }
    }

    /// Смена слова/настроек/слов: пересобирает содержимое карточки и таймер.
    func refreshCard() {
        guard isRunning, let activity = currentActivity() else { return }
        guard let context = WordActivityStateBuilder.loadContext() else { return }
        let slot = WordRotator.slot(for: Date(), interval: context.interval)
        let state = WordActivityStateBuilder.state(slot: slot, context: context)
        let boundary = WordActivityStateBuilder.boundaryDate(forSlot: slot, interval: context.interval)
        let content = ActivityContent(state: state, staleDate: boundary)
        Task { await activity.update(content) }
        scheduleNextChange()
    }

    /// Останавливает карточку и фоновый режим.
    func end() {
        stopTimer()
        stopKeepAlive()
        stateTask?.cancel()
        stateTask = nil
        let activities = Activity<WordActivityAttributes>.activities
        if !activities.isEmpty {
            Task {
                for activity in activities {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
            }
        }
        activityID = nil
        isRunning = false
    }

    // MARK: - Запуск

    private func startIfNeeded() {
        guard isAvailable else { return }
        // Карточка уже есть (например, приложение перезапустили) — просто подхватываем её.
        if let existing = currentLiveActivity() {
            bind(to: existing)
            startKeepAlive()
            refreshCard()
            return
        }
        guard let context = WordActivityStateBuilder.loadContext() else { return }
        let slot = WordRotator.slot(for: Date(), interval: context.interval)
        let state = WordActivityStateBuilder.state(slot: slot, context: context)
        let boundary = WordActivityStateBuilder.boundaryDate(forSlot: slot, interval: context.interval)
        let content = ActivityContent(state: state, staleDate: boundary)
        guard let activity = try? Activity<WordActivityAttributes>.request(attributes: WordActivityAttributes(), content: content, pushType: nil) else {
            return
        }
        bind(to: activity)
        startKeepAlive()
        refreshCard()
    }

    private func bind(to activity: Activity<WordActivityAttributes>) {
        activityID = activity.id
        isRunning = true
        stateTask?.cancel()
        stateTask = Task { [weak self] in
            for await activityState in activity.activityStateUpdates {
                if activityState == .ended || activityState == .dismissed {
                    await MainActor.run {
                        self?.handleStopped(activityState)
                    }
                    return
                }
            }
        }
    }

    private func handleStopped(_ activityState: ActivityState) {
        guard isRunning else { return }
        stopTimer()
        stopKeepAlive()
        stateTask?.cancel()
        stateTask = nil
        activityID = nil
        isRunning = false
        onStopped?(activityState)
    }

    /// Активная (или устаревшая, но ещё показанная) карточка; завершённые не берём.
    private func currentLiveActivity() -> Activity<WordActivityAttributes>? {
        Activity<WordActivityAttributes>.activities.first { $0.activityState == .active || $0.activityState == .stale }
    }

    private func currentActivity() -> Activity<WordActivityAttributes>? {
        if let activityID, let match = Activity<WordActivityAttributes>.activities.first(where: { $0.id == activityID }) {
            return match
        }
        return currentLiveActivity()
    }

    // MARK: - Таймер смены слов

    private func scheduleNextChange() {
        stopTimer()
        guard isRunning, let context = WordActivityStateBuilder.loadContext() else { return }
        let slot = WordRotator.slot(for: Date(), interval: context.interval)
        let boundary = WordActivityStateBuilder.boundaryDate(forSlot: slot, interval: context.interval)
        let delay = max(0.5, boundary.timeIntervalSinceNow)
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.keepAlive?.ensureRunning()
                self?.refreshCard()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Фоновый режим

    private func startKeepAlive() {
        if keepAlive == nil { keepAlive = SilentAudioKeepAlive() }
        keepAlive?.ensureRunning()
    }

    private func stopKeepAlive() {
        keepAlive?.stop()
        keepAlive = nil
    }
}

/// Держит приложение работающим в фоне, пока включена карточка: зацикленно
/// проигрывает тишину в режиме фонового аудио (UIBackgroundModes: audio).
/// Это нужно только для автосмены слов в Live Activity — у неё нет своего
/// расписания обновлений, в отличие от WidgetKit-виджета.
final class SilentAudioKeepAlive {
    private var player: AVAudioPlayer?
    private let session = AVAudioSession.sharedInstance()

    /// Запускает (или возобновляет) тихое воспроизведение.
    func ensureRunning() {
        if player == nil {
            player = makeSilentPlayer()
        }
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Сессию не удалось активировать (например, идёт звонок) — попробуем в следующий тик.
        }
        if player?.isPlaying != true {
            player?.currentTime = 0
            player?.play()
        }
    }

    func stop() {
        player?.stop()
        player = nil
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Короткий WAV из тишины (PCM 16 бит, моно, 8 кГц, 0.5 с), зацикленный бесконечно.
    private func makeSilentPlayer() -> AVAudioPlayer? {
        let sampleRate = 8000
        let sampleCount = sampleRate / 2
        let dataSize = sampleCount * 2
        var data = Data()

        func append(_ string: String) {
            data.append(string.data(using: .ascii) ?? Data())
        }
        func append32(_ value: UInt32) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }
        func append16(_ value: UInt16) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }

        append("RIFF")
        append32(UInt32(36 + dataSize))
        append("WAVE")
        append("fmt ")
        append32(16)                      // размер fmt-блока
        append16(1)                       // PCM
        append16(1)                       // моно
        append32(UInt32(sampleRate))
        append32(UInt32(sampleRate * 2))  // байт в секунду
        append16(2)                       // выравнивание блока
        append16(16)                      // бит на сэмпл
        append("data")
        append32(UInt32(dataSize))
        data.append(Data(count: dataSize)) // нули = тишина

        guard let player = try? AVAudioPlayer(data: data) else { return nil }
        player.numberOfLoops = -1
        player.prepareToPlay()
        return player
    }
}

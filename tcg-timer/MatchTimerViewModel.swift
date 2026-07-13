//
//  MatchTimerViewModel.swift
//  tcg-timer
//
//  Created by hiroaki nishida on 2026/07/07.
//

import AVFoundation
import AudioToolbox
import Combine
import Foundation
import UIKit

final class MatchTimerViewModel: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let maximumDurationMinutes = 50
    static let maximumAlarmMinute = 30

    @Published var durationMinutes: Int = 30 {
        didSet {
            let boundedDuration = min(max(durationMinutes, 1), Self.maximumDurationMinutes)
            guard durationMinutes == boundedDuration else {
                durationMinutes = boundedDuration
                return
            }

            normalizeAlarmSelections()
            reset()
            saveSettings()
        }
    }

    @Published var alarm1Minute: Int? = 10 {
        didSet {
            normalizeAlarmSelections()
            saveSettings()
        }
    }

    @Published var alarm2Minute: Int? = 5 {
        didSet {
            normalizeAlarmSelections()
            saveSettings()
        }
    }

    @Published var alarm3Minute: Int? = 1 {
        didSet {
            normalizeAlarmSelections()
            saveSettings()
        }
    }

    @Published var alarm1VibrationEnabled = false {
        didSet {
            saveSettings()
        }
    }

    @Published var alarm2VibrationEnabled = false {
        didSet {
            saveSettings()
        }
    }

    @Published var alarm3VibrationEnabled = false {
        didSet {
            saveSettings()
        }
    }

    @Published var finalAlertVibrationEnabled = false {
        didSet {
            saveSettings()
        }
    }

    @Published private(set) var remainingSeconds: Int = 30 * 60
    @Published private(set) var isRunning = false
    @Published private(set) var isFinalAlertPlaying = false
    @Published private(set) var isDeviceVolumeMuted = false
    @Published private(set) var deviceVolume: Float = 0

    private var timer: Timer?
    private var audioPlayer: AVAudioPlayer?
    private var vibrationTimer: Timer?
    private var volumeObservation: NSKeyValueObservation?
    private var appActivationCancellable: AnyCancellable?
    private var routeChangeCancellable: AnyCancellable?
    private var pendingVolumeRefreshWorkItems: [DispatchWorkItem] = []
    private var lastSystemVolume: Float?
    private var lastSystemVolumeUpdateDate: Date?
    private let settingsStore: UserDefaults
    private var isAudioSessionConfigured = false
    private var triggeredAlarmMinutes: Set<Int> = []
    private var isNormalizing = false
    private var isLoadingSettings = false

    var formattedRemainingTime: String {
        let minutes = remainingSeconds / 60
        let seconds = remainingSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var statusText: String {
        if remainingSeconds == 0 {
            return "試合終了"
        }

        return isRunning ? "計測中" : "待機中"
    }

    var primaryActionTitle: String {
        isRunning ? "一時停止" : "開始"
    }

    var shouldShowAlertStopButton: Bool {
        remainingSeconds == 0 && isFinalAlertPlaying
    }

    var canResetTimer: Bool {
        remainingSeconds != durationMinutes * 60
    }

    var progress: Double {
        let totalSeconds = max(durationMinutes * 60, 1)
        return Double(totalSeconds - remainingSeconds) / Double(totalSeconds)
    }

    var canUseAlarm1: Bool {
        !alarm1Options.isEmpty
    }

    var canUseAlarm2: Bool {
        alarm1Minute != nil && !alarm2Options.isEmpty
    }

    var canUseAlarm3: Bool {
        alarm2Minute != nil && !alarm3Options.isEmpty
    }

    var alarm1Options: [Int] {
        guard durationMinutes >= 2 else {
            return []
        }

        let maximumAlarmMinute = min(durationMinutes - 1, Self.maximumAlarmMinute)
        return Array((1...maximumAlarmMinute).reversed())
    }

    var alarm2Options: [Int] {
        guard let alarm1Minute, alarm1Minute >= 2 else {
            return []
        }

        return Array((1...(alarm1Minute - 1)).reversed())
    }

    var alarm3Options: [Int] {
        guard let alarm2Minute, alarm2Minute >= 2 else {
            return []
        }

        return Array((1...(alarm2Minute - 1)).reversed())
    }

    init(settingsStore: UserDefaults = .standard) {
        self.settingsStore = settingsStore
        super.init()
        loadSettings()
        clampLoadedSettings()
        normalizeAlarmSelections()
        remainingSeconds = durationMinutes * 60
        configureAudioSession()
        startVolumeMonitoring()
    }

    func toggleRunning() {
        isRunning ? pause() : start()
    }

    func start() {
        stopFinalAlert()

        guard remainingSeconds > 0 else {
            reset()
            return start()
        }

        isRunning = true
        scheduleTimer()
    }

    func pause() {
        timer?.invalidate()
        timer = nil
        isRunning = false
    }

    func reset() {
        pause()
        stopFinalAlert()
        remainingSeconds = durationMinutes * 60
        triggeredAlarmMinutes.removeAll()
    }

    func stopFinalAlert() {
        stopCurrentAudioPlayback()
        isFinalAlertPlaying = false
    }

    func refreshDeviceVolumeState() {
        configureAudioSession(forceActivate: true)
        updateDeviceVolumeStateFromAudioSession(AVAudioSession.sharedInstance().outputVolume)
    }

    func updateDeviceVolumeStateFromSystem(_ outputVolume: Float) {
        lastSystemVolume = outputVolume
        lastSystemVolumeUpdateDate = Date()
        updateDeviceVolumeState(outputVolume)
    }

    func refreshDeviceVolumeStateAfterAppActivation() {
        cancelPendingVolumeRefreshes()
        refreshDeviceVolumeState()
        [0.1, 0.3, 0.7, 1.2, 2.0, 3.0].forEach { delay in
            scheduleDelayedVolumeRefresh(after: delay)
        }
    }

    #if DEBUG
    func finishMatchForTesting() {
        remainingSeconds = 1
        tick()
    }
    #endif

    private func scheduleTimer() {
        timer?.invalidate()
        let scheduledTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
        scheduledTimer.tolerance = 0.2
        timer = scheduledTimer
    }

    private func tick() {
        guard remainingSeconds > 0 else {
            pause()
            return
        }

        let previousRemainingSeconds = remainingSeconds
        remainingSeconds -= 1
        triggerAlarmsIfNeeded(from: previousRemainingSeconds, to: remainingSeconds)

        if remainingSeconds == 0 {
            pause()
            playFinalAlertLoop()
        }
    }

    private func triggerAlarmsIfNeeded(from previousSeconds: Int, to currentSeconds: Int) {
        for minute in enabledAlarmMinutes {
            let alarmSecond = minute * 60
            guard previousSeconds > alarmSecond, currentSeconds <= alarmSecond else {
                continue
            }

            guard !triggeredAlarmMinutes.contains(minute) else {
                continue
            }

            triggeredAlarmMinutes.insert(minute)
            playLimitSound(for: minute)
        }
    }

    private var enabledAlarmMinutes: [Int] {
        var minutes: [Int] = []

        if let alarm1Minute, canUseAlarm1 {
            minutes.append(alarm1Minute)
        }

        if let alarm2Minute, canUseAlarm2 {
            minutes.append(alarm2Minute)
        }

        if let alarm3Minute, canUseAlarm3 {
            minutes.append(alarm3Minute)
        }

        return minutes
    }

    private func vibrationEnabled(forAlarmMinute minute: Int) -> Bool {
        if minute == alarm1Minute, canUseAlarm1 {
            return alarm1VibrationEnabled
        }

        if minute == alarm2Minute, canUseAlarm2 {
            return alarm2VibrationEnabled
        }

        if minute == alarm3Minute, canUseAlarm3 {
            return alarm3VibrationEnabled
        }

        return false
    }

    private func normalizeAlarmSelections() {
        guard !isNormalizing else {
            return
        }

        isNormalizing = true

        if !canUseAlarm1 {
            alarm1Minute = nil
        } else if let alarm1Minute, !alarm1Options.contains(alarm1Minute) {
            self.alarm1Minute = alarm1Options.first
        }

        if !canUseAlarm2 {
            alarm2Minute = nil
        } else if let alarm2Minute, !alarm2Options.contains(alarm2Minute) {
            self.alarm2Minute = alarm2Options.first
        }

        if !canUseAlarm3 {
            alarm3Minute = nil
        } else if let alarm3Minute, !alarm3Options.contains(alarm3Minute) {
            self.alarm3Minute = alarm3Options.first
        }

        isNormalizing = false
    }

    private func loadSettings() {
        isLoadingSettings = true

        if settingsStore.object(forKey: SettingsKey.durationMinutes) != nil {
            durationMinutes = settingsStore.integer(forKey: SettingsKey.durationMinutes)
        }

        if settingsStore.object(forKey: SettingsKey.alarm1Minute) != nil {
            alarm1Minute = loadOptionalAlarmMinute(forKey: SettingsKey.alarm1Minute)
        }

        if settingsStore.object(forKey: SettingsKey.alarm2Minute) != nil {
            alarm2Minute = loadOptionalAlarmMinute(forKey: SettingsKey.alarm2Minute)
        }

        if settingsStore.object(forKey: SettingsKey.alarm3Minute) != nil {
            alarm3Minute = loadOptionalAlarmMinute(forKey: SettingsKey.alarm3Minute)
        }

        if settingsStore.object(forKey: SettingsKey.alarm1VibrationEnabled) != nil {
            alarm1VibrationEnabled = settingsStore.bool(forKey: SettingsKey.alarm1VibrationEnabled)
        }

        if settingsStore.object(forKey: SettingsKey.alarm2VibrationEnabled) != nil {
            alarm2VibrationEnabled = settingsStore.bool(forKey: SettingsKey.alarm2VibrationEnabled)
        }

        if settingsStore.object(forKey: SettingsKey.alarm3VibrationEnabled) != nil {
            alarm3VibrationEnabled = settingsStore.bool(forKey: SettingsKey.alarm3VibrationEnabled)
        }

        if settingsStore.object(forKey: SettingsKey.finalAlertVibrationEnabled) != nil {
            finalAlertVibrationEnabled = settingsStore.bool(forKey: SettingsKey.finalAlertVibrationEnabled)
        }

        isLoadingSettings = false
    }

    private func clampLoadedSettings() {
        durationMinutes = min(max(durationMinutes, 1), Self.maximumDurationMinutes)
    }

    private func loadOptionalAlarmMinute(forKey key: String) -> Int? {
        let minute = settingsStore.integer(forKey: key)
        return minute > 0 ? minute : nil
    }

    private func saveSettings() {
        guard !isLoadingSettings else {
            return
        }

        settingsStore.set(durationMinutes, forKey: SettingsKey.durationMinutes)
        settingsStore.set(alarm1Minute ?? 0, forKey: SettingsKey.alarm1Minute)
        settingsStore.set(alarm2Minute ?? 0, forKey: SettingsKey.alarm2Minute)
        settingsStore.set(alarm3Minute ?? 0, forKey: SettingsKey.alarm3Minute)
        settingsStore.set(alarm1VibrationEnabled, forKey: SettingsKey.alarm1VibrationEnabled)
        settingsStore.set(alarm2VibrationEnabled, forKey: SettingsKey.alarm2VibrationEnabled)
        settingsStore.set(alarm3VibrationEnabled, forKey: SettingsKey.alarm3VibrationEnabled)
        settingsStore.set(finalAlertVibrationEnabled, forKey: SettingsKey.finalAlertVibrationEnabled)
    }

    private enum SettingsKey {
        static let durationMinutes = "matchTimer.durationMinutes"
        static let alarm1Minute = "matchTimer.alarm1Minute"
        static let alarm2Minute = "matchTimer.alarm2Minute"
        static let alarm3Minute = "matchTimer.alarm3Minute"
        static let alarm1VibrationEnabled = "matchTimer.alarm1VibrationEnabled"
        static let alarm2VibrationEnabled = "matchTimer.alarm2VibrationEnabled"
        static let alarm3VibrationEnabled = "matchTimer.alarm3VibrationEnabled"
        static let finalAlertVibrationEnabled = "matchTimer.finalAlertVibrationEnabled"
    }

    private func configureAudioSession(forceActivate: Bool = false) {
        guard forceActivate || !isAudioSessionConfigured else {
            return
        }

        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
            try AVAudioSession.sharedInstance().setActive(true)
            isAudioSessionConfigured = true
        } catch {
            print("Failed to configure audio session: \(error.localizedDescription)")
        }
    }

    private func startVolumeMonitoring() {
        let audioSession = AVAudioSession.sharedInstance()
        updateDeviceVolumeState(audioSession.outputVolume)
        volumeObservation = audioSession.observe(\.outputVolume, options: [.new]) { [weak self] session, _ in
            DispatchQueue.main.async {
                self?.updateDeviceVolumeStateFromAudioSession(session.outputVolume)
            }
        }
        appActivationCancellable = NotificationCenter.default
            .publisher(for: UIApplication.didBecomeActiveNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshDeviceVolumeStateAfterAppActivation()
            }
        routeChangeCancellable = NotificationCenter.default
            .publisher(for: AVAudioSession.routeChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshDeviceVolumeStateAfterAppActivation()
            }
    }

    private func scheduleDelayedVolumeRefresh(after delay: TimeInterval) {
        let workItem = DispatchWorkItem { [weak self] in
            self?.refreshDeviceVolumeState()
        }

        pendingVolumeRefreshWorkItems.append(workItem)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    private func cancelPendingVolumeRefreshes() {
        pendingVolumeRefreshWorkItems.forEach { $0.cancel() }
        pendingVolumeRefreshWorkItems.removeAll()
    }

    deinit {
        cancelPendingVolumeRefreshes()
        stopVibration()
    }

    private func updateDeviceVolumeState(_ outputVolume: Float) {
        let normalizedVolume = min(max(outputVolume, 0), 1)
        let isMuted = normalizedVolume <= 0.001

        guard abs(deviceVolume - normalizedVolume) > 0.001 || isDeviceVolumeMuted != isMuted else {
            return
        }

        deviceVolume = normalizedVolume
        isDeviceVolumeMuted = isMuted
    }

    private func updateDeviceVolumeStateFromAudioSession(_ outputVolume: Float) {
        if outputVolume <= 0.001,
           let lastSystemVolume,
           lastSystemVolume > 0.001,
           let lastSystemVolumeUpdateDate,
            Date().timeIntervalSince(lastSystemVolumeUpdateDate) < 4 {
            updateDeviceVolumeState(lastSystemVolume)
            return
        }

        updateDeviceVolumeState(outputVolume)
    }

    private func playLimitSound(for minute: Int) {
        configureAudioSession()
        stopCurrentAudioPlayback()
        isFinalAlertPlaying = false

        let fileName = "limit-\(minute)-min"
        let soundURL = Bundle.main.url(forResource: fileName, withExtension: "mp3")
            ?? Bundle.main.url(forResource: "alert-not-found", withExtension: "mp3")

        guard let soundURL else {
            return
        }

        do {
            audioPlayer = try AVAudioPlayer(contentsOf: soundURL)
            audioPlayer?.delegate = self
            audioPlayer?.prepareToPlay()
            playCurrentAudioWithVibration(enabled: vibrationEnabled(forAlarmMinute: minute))
        } catch {
            print("Failed to play sound: \(error.localizedDescription)")
        }
    }

    private func playFinalAlertLoop() {
        configureAudioSession()
        stopCurrentAudioPlayback()
        isFinalAlertPlaying = true

        guard let soundURL = Bundle.main.url(forResource: "alert", withExtension: "mp3") else {
            return
        }

        do {
            audioPlayer = try AVAudioPlayer(contentsOf: soundURL)
            audioPlayer?.delegate = self
            audioPlayer?.numberOfLoops = -1
            audioPlayer?.prepareToPlay()
            playCurrentAudioWithVibration(enabled: finalAlertVibrationEnabled)
        } catch {
            print("Failed to play final alert: \(error.localizedDescription)")
        }
    }

    private func playCurrentAudioWithVibration(enabled isVibrationEnabled: Bool) {
        guard audioPlayer?.play() == true else {
            stopVibration()
            return
        }

        if isVibrationEnabled {
            startVibration()
        } else {
            stopVibration()
        }
    }

    private func stopCurrentAudioPlayback() {
        audioPlayer?.stop()
        audioPlayer?.delegate = nil
        audioPlayer = nil
        stopVibration()
    }

    private func startVibration() {
        stopVibration()
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)

        let scheduledTimer = Timer.scheduledTimer(withTimeInterval: 0.85, repeats: true) { _ in
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
        scheduledTimer.tolerance = 0.1
        vibrationTimer = scheduledTimer
    }

    private func stopVibration() {
        vibrationTimer?.invalidate()
        vibrationTimer = nil
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player === audioPlayer else {
            return
        }

        audioPlayer = nil
        stopVibration()
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        guard player === audioPlayer else {
            return
        }

        audioPlayer = nil
        stopVibration()
    }
}

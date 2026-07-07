//
//  ContentView.swift
//  tcg-timer
//
//  Created by hiroaki nishida on 2026/07/06.
//

import AVFoundation
import Combine
import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var timer = MatchTimerViewModel()

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    volumeWarning
                    timerDisplay
                    controls
                    settings
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("TCG Timer")
        }
        .navigationViewStyle(.stack)
        .onAppear {
            timer.refreshDeviceVolumeState()
        }
        .onChange(of: scenePhase) { newScenePhase in
            if newScenePhase == .active {
                timer.refreshDeviceVolumeState()
            }
        }
    }

    @ViewBuilder
    private var volumeWarning: some View {
        if timer.isDeviceVolumeMuted {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "speaker.slash.fill")
                    .font(.title3)
                    .foregroundStyle(.red)

                Text("端末の音量が0です。音声通知のため音量を上げてください。")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background(Color.red.opacity(0.12))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.red.opacity(0.35), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private var timerDisplay: some View {
        VStack(spacing: 12) {
            Text(timer.statusText)
                .font(.headline)
                .foregroundStyle(.secondary)

            Text(timer.formattedRemainingTime)
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)

            ProgressView(value: timer.progress)
                .tint(.green)
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var controls: some View {
        VStack(spacing: 12) {
            if timer.shouldShowAlertStopButton {
                Button {
                    timer.stopFinalAlert()
                } label: {
                    Label("ストップ", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(.red)
            }

            HStack(spacing: 12) {
                Button {
                    timer.toggleRunning()
                } label: {
                    Label(timer.primaryActionTitle, systemImage: timer.isRunning ? "pause.fill" : "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button {
                    timer.reset()
                } label: {
                    Label("リセット", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
    }

    private var settings: some View {
        VStack(spacing: 16) {
            durationPicker

            Divider()

            alarmPicker(
                title: "アラーム1",
                selection: $timer.alarm1Minute,
                isEnabled: timer.canUseAlarm1,
                options: timer.alarm1Options,
                description: "残り時間から1分以上前まで設定できます"
            )

            alarmPicker(
                title: "アラーム2",
                selection: $timer.alarm2Minute,
                isEnabled: timer.canUseAlarm2,
                options: timer.alarm2Options,
                description: "アラーム1より1分以上前に設定できます"
            )

            alarmPicker(
                title: "アラーム3",
                selection: $timer.alarm3Minute,
                isEnabled: timer.canUseAlarm3,
                options: timer.alarm3Options,
                description: "アラーム2より1分以上前に設定できます"
            )
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .disabled(timer.isRunning)
    }

    private var durationPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("試合時間", systemImage: "timer")
                    .font(.headline)

                Spacer()

                Text("\(timer.durationMinutes)分")
                    .font(.headline.monospacedDigit())
            }

            Stepper(value: $timer.durationMinutes, in: 1...30) {
                Text("最大30分まで")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func alarmPicker(
        title: String,
        selection: Binding<Int>,
        isEnabled: Bool,
        options: [Int],
        description: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(title, systemImage: isEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.headline)

                Spacer()

                Text(isEnabled ? "残り\(selection.wrappedValue)分" : "設定不可")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(isEnabled ? .primary : .secondary)
            }

            Picker(title, selection: selection) {
                ForEach(options, id: \.self) { minute in
                    Text("残り\(minute)分").tag(minute)
                }
            }
            .pickerStyle(.menu)
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.45)

            Text(description)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

final class MatchTimerViewModel: ObservableObject {
    @Published var durationMinutes: Int = 30 {
        didSet {
            let boundedDuration = min(max(durationMinutes, 1), 30)
            guard durationMinutes == boundedDuration else {
                durationMinutes = boundedDuration
                return
            }

            normalizeAlarmSelections()
            reset()
        }
    }

    @Published var alarm1Minute: Int = 10 {
        didSet {
            normalizeAlarmSelections()
        }
    }

    @Published var alarm2Minute: Int = 5 {
        didSet {
            normalizeAlarmSelections()
        }
    }

    @Published var alarm3Minute: Int = 1 {
        didSet {
            normalizeAlarmSelections()
        }
    }

    @Published private(set) var remainingSeconds: Int = 30 * 60
    @Published private(set) var isRunning = false
    @Published private(set) var isFinalAlertPlaying = false
    @Published private(set) var isDeviceVolumeMuted = false

    private var timer: Timer?
    private var audioPlayer: AVAudioPlayer?
    private var volumeObservation: NSKeyValueObservation?
    private var routeChangeCancellable: AnyCancellable?
    private var isAudioSessionConfigured = false
    private var triggeredAlarmMinutes: Set<Int> = []
    private var isNormalizing = false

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

    var progress: Double {
        let totalSeconds = max(durationMinutes * 60, 1)
        return Double(totalSeconds - remainingSeconds) / Double(totalSeconds)
    }

    var canUseAlarm1: Bool {
        !alarm1Options.isEmpty
    }

    var canUseAlarm2: Bool {
        !alarm2Options.isEmpty
    }

    var canUseAlarm3: Bool {
        !alarm3Options.isEmpty
    }

    var alarm1Options: [Int] {
        guard durationMinutes >= 2 else {
            return []
        }

        return Array((1...(durationMinutes - 1)).reversed())
    }

    var alarm2Options: [Int] {
        guard canUseAlarm1, alarm1Minute >= 2 else {
            return []
        }

        return Array((1...(alarm1Minute - 1)).reversed())
    }

    var alarm3Options: [Int] {
        guard canUseAlarm2, alarm2Minute >= 2 else {
            return []
        }

        return Array((1...(alarm2Minute - 1)).reversed())
    }

    init() {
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
        audioPlayer?.stop()
        audioPlayer = nil
        isFinalAlertPlaying = false
    }

    func refreshDeviceVolumeState() {
        configureAudioSession()
        updateDeviceVolumeState(AVAudioSession.sharedInstance().outputVolume)
    }

    #if DEBUG
    func finishMatchForTesting() {
        remainingSeconds = 1
        tick()
    }
    #endif

    private func scheduleTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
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

        if canUseAlarm1 {
            minutes.append(alarm1Minute)
        }

        if canUseAlarm2 {
            minutes.append(alarm2Minute)
        }

        if canUseAlarm3 {
            minutes.append(alarm3Minute)
        }

        return minutes
    }

    private func normalizeAlarmSelections() {
        guard !isNormalizing else {
            return
        }

        isNormalizing = true

        if let firstAlarm = alarm1Options.first, !alarm1Options.contains(alarm1Minute) {
            alarm1Minute = firstAlarm
        }

        if let secondAlarm = alarm2Options.first, !alarm2Options.contains(alarm2Minute) {
            alarm2Minute = secondAlarm
        }

        if let thirdAlarm = alarm3Options.first, !alarm3Options.contains(alarm3Minute) {
            alarm3Minute = thirdAlarm
        }

        isNormalizing = false
    }

    private func configureAudioSession() {
        guard !isAudioSessionConfigured else {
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
                self?.updateDeviceVolumeState(session.outputVolume)
            }
        }
        routeChangeCancellable = NotificationCenter.default
            .publisher(for: AVAudioSession.routeChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshDeviceVolumeState()
            }
    }

    private func updateDeviceVolumeState(_ outputVolume: Float) {
        isDeviceVolumeMuted = outputVolume <= 0.001
    }

    private func playLimitSound(for minute: Int) {
        configureAudioSession()
        isFinalAlertPlaying = false

        let fileName = "limit-\(minute)-min"
        let soundURL = Bundle.main.url(forResource: fileName, withExtension: "mp3")
            ?? Bundle.main.url(forResource: "alert-not-found", withExtension: "mp3")

        guard let soundURL else {
            return
        }

        do {
            audioPlayer = try AVAudioPlayer(contentsOf: soundURL)
            audioPlayer?.prepareToPlay()
            audioPlayer?.play()
        } catch {
            print("Failed to play sound: \(error.localizedDescription)")
        }
    }

    private func playFinalAlertLoop() {
        configureAudioSession()
        isFinalAlertPlaying = true

        guard let soundURL = Bundle.main.url(forResource: "alert", withExtension: "mp3") else {
            return
        }

        do {
            audioPlayer = try AVAudioPlayer(contentsOf: soundURL)
            audioPlayer?.numberOfLoops = -1
            audioPlayer?.prepareToPlay()
            audioPlayer?.play()
        } catch {
            print("Failed to play final alert: \(error.localizedDescription)")
        }
    }
}

#Preview {
    ContentView()
}

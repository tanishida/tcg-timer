//
//  ContentView.swift
//  tcg-timer
//
//  Created by hiroaki nishida on 2026/07/06.
//

import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var timer = MatchTimerViewModel()

    var body: some View {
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
        .background(
            HiddenSystemVolumeView { volume in
                timer.updateDeviceVolumeStateFromSystem(volume)
            }
                .frame(width: 1, height: 1)
                .opacity(0.01)
                .accessibilityHidden(true)
        )
        .onAppear {
            timer.refreshDeviceVolumeStateAfterAppActivation()
        }
        .onChange(of: scenePhase) { newScenePhase in
            if newScenePhase == .active {
                timer.refreshDeviceVolumeStateAfterAppActivation()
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

            Slider(
                value: integerSliderBinding($timer.durationMinutes),
                in: 1...30,
                step: 1
            )
            .accessibilityValue("\(timer.durationMinutes)分")
        }
    }

    private func alarmPicker(
        title: String,
        selection: Binding<Int?>,
        isEnabled: Bool,
        options: [Int],
        description: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(title, systemImage: isEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.headline)

                Spacer()

                Text(alarmSelectionText(selection.wrappedValue, isEnabled: isEnabled))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(isEnabled ? .primary : .secondary)
            }

            Toggle("通知する", isOn: optionalAlarmEnabledBinding(selection, options: options))
                .disabled(!isEnabled)

            if let minute = selection.wrappedValue {
                if let range = sliderRange(for: options) {
                    Slider(
                        value: optionalIntegerSliderBinding(selection, fallback: minute),
                        in: range,
                        step: 1
                    )
                    .disabled(!isEnabled)
                    .accessibilityValue("残り\(minute)分")
                } else {
                    Text("残り\(minute)分のみ設定できます")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Text(description)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func alarmSelectionText(_ minute: Int?, isEnabled: Bool) -> String {
        guard isEnabled else {
            return "設定不可"
        }

        guard let minute else {
            return "未設定"
        }

        return "残り\(minute)分"
    }

    private func integerSliderBinding(_ value: Binding<Int>) -> Binding<Double> {
        Binding(
            get: {
                Double(value.wrappedValue)
            },
            set: { newValue in
                value.wrappedValue = Int(newValue.rounded())
            }
        )
    }

    private func optionalIntegerSliderBinding(_ value: Binding<Int?>, fallback: Int) -> Binding<Double> {
        Binding(
            get: {
                Double(value.wrappedValue ?? fallback)
            },
            set: { newValue in
                value.wrappedValue = Int(newValue.rounded())
            }
        )
    }

    private func optionalAlarmEnabledBinding(_ value: Binding<Int?>, options: [Int]) -> Binding<Bool> {
        Binding(
            get: {
                value.wrappedValue != nil
            },
            set: { isEnabled in
                value.wrappedValue = isEnabled ? options.first : nil
            }
        )
    }

    private func sliderRange(for options: [Int]) -> ClosedRange<Double>? {
        guard let minimum = options.min(), let maximum = options.max(), minimum < maximum else {
            return nil
        }

        return Double(minimum)...Double(maximum)
    }
}

#Preview {
    ContentView()
}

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
    @State private var isResetConfirmationPresented = false

    var body: some View {
        ZStack {
            PlaymatBackground()
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    timerDisplay
                    controls
                    settings
                }
                .padding(20)
            }
        }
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
        .confirmationDialog(
            "リセットしますか？",
            isPresented: $isResetConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button("リセット", role: .destructive) {
                timer.reset()
            }

            Button("キャンセル", role: .cancel) {}
        }
    }

    private var alertAccentColor: Color {
        timer.isDeviceVolumeMuted ? TCGTheme.warning : TCGTheme.gold
    }

    private var sliderAccentColor: Color {
        timer.isDeviceVolumeMuted ? TCGTheme.warning : TCGTheme.goldDeep
    }

    private var volumeMeter: some View {
        HStack(spacing: 10) {
            Image(systemName: timer.isDeviceVolumeMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(alertAccentColor)
                .frame(width: 20)

            VolumeMeter(level: Double(timer.deviceVolume), accentColor: alertAccentColor)

            Text("\(Int((timer.deviceVolume * 100).rounded()))%")
                .font(.caption.monospacedDigit().weight(.bold))
                .foregroundStyle(alertAccentColor)
                .frame(width: 38, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 28)
        .background(alertAccentColor.opacity(timer.isDeviceVolumeMuted ? 0.18 : 0.12))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityLabel("端末の音量")
        .accessibilityValue("\(Int((timer.deviceVolume * 100).rounded()))パーセント")
    }

    private var timerDisplay: some View {
        VStack(spacing: 10) {
            Text(timer.formattedRemainingTime)
                .font(.system(size: 86, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, alertAccentColor.opacity(0.92)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: TCGTheme.ink.opacity(0.75), radius: 8, y: 4)

            volumeMeter
        }
        .frame(maxWidth: .infinity, minHeight: 142, maxHeight: 142, alignment: .center)
        .padding(20)
        .background(
            LinearGradient(
                colors: [
                    TCGTheme.panelTop.opacity(0.96),
                    TCGTheme.panelBottom.opacity(0.96)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(alertAccentColor.opacity(0.9), lineWidth: 3)
        )
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var controls: some View {
        VStack(spacing: 12) {
            if timer.shouldShowAlertStopButton {
                Button {
                    timer.stopFinalAlert()
                } label: {
                    Image(systemName: "stop.fill")
                        .frame(maxWidth: .infinity, minHeight: 28)
                }
                .accessibilityLabel("ストップ")
                .buttonStyle(TCGButtonStyle(kind: .destructive, isWarning: timer.isDeviceVolumeMuted))
                .controlSize(.large)
            } else {
                HStack(spacing: 12) {
                    Button {
                        timer.toggleRunning()
                    } label: {
                        Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                            .frame(maxWidth: .infinity, minHeight: 28)
                    }
                    .accessibilityLabel(timer.primaryActionTitle)
                    .buttonStyle(TCGButtonStyle(kind: .primary, isWarning: timer.isDeviceVolumeMuted))
                    .controlSize(.large)

                    Button {
                        isResetConfirmationPresented = true
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .frame(maxWidth: .infinity, minHeight: 28)
                    }
                    .accessibilityLabel("リセット")
                    .buttonStyle(TCGButtonStyle(kind: .secondary, isWarning: timer.isDeviceVolumeMuted))
                    .controlSize(.large)
                    .disabled(!timer.canResetTimer)
                }
            }
        }
    }

    private var settings: some View {
        VStack(spacing: 16) {
            durationPicker
            vibrationToggle(
                title: "試合終了バイブ",
                isOn: $timer.finalAlertVibrationEnabled,
                isEnabled: true
            )

            Divider()
                .overlay(Color.white.opacity(0.18))

            alarmPicker(
                title: "アラーム1",
                selection: $timer.alarm1Minute,
                vibrationEnabled: $timer.alarm1VibrationEnabled,
                isEnabled: timer.canUseAlarm1,
                options: timer.alarm1Options
            )

            alarmPicker(
                title: "アラーム2",
                selection: $timer.alarm2Minute,
                vibrationEnabled: $timer.alarm2VibrationEnabled,
                isEnabled: timer.canUseAlarm2,
                options: timer.alarm2Options,
                displayOptions: timer.alarm2Options.isEmpty ? timer.alarm1Options : timer.alarm2Options
            )

            alarmPicker(
                title: "アラーム3",
                selection: $timer.alarm3Minute,
                vibrationEnabled: $timer.alarm3VibrationEnabled,
                isEnabled: timer.canUseAlarm3,
                options: timer.alarm3Options,
                displayOptions: fallbackAlarm3DisplayOptions
            )
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [
                    TCGTheme.panelTop.opacity(0.98),
                    TCGTheme.panelBottom.opacity(0.98)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(alertAccentColor.opacity(timer.isDeviceVolumeMuted ? 0.72 : 0.38), lineWidth: 1)
        )
        .shadow(color: TCGTheme.ink.opacity(0.18), radius: 14, y: 8)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .disabled(timer.isRunning)
    }

    private var durationPicker: some View {
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("試合時間", systemImage: "timer")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.9))

                Spacer()

                Text("\(timer.durationMinutes)分")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(timer.isDeviceVolumeMuted ? TCGTheme.warning : TCGTheme.gold)
            }

            Slider(
                value: integerSliderBinding($timer.durationMinutes),
                in: 1...Double(MatchTimerViewModel.maximumDurationMinutes),
                step: 1
            )
            .tint(sliderAccentColor)
            .accessibilityValue("\(timer.durationMinutes)分")
        }
    }

    private var fallbackAlarm3DisplayOptions: [Int] {
        if !timer.alarm3Options.isEmpty {
            return timer.alarm3Options
        }

        if !timer.alarm2Options.isEmpty {
            return timer.alarm2Options
        }

        return timer.alarm1Options
    }

    private func alarmPicker(
        title: String,
        selection: Binding<Int?>,
        vibrationEnabled: Binding<Bool>,
        isEnabled: Bool,
        options: [Int],
        displayOptions: [Int]? = nil
    ) -> some View {
        let sliderOptions = displayOptions ?? options

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(title, systemImage: isEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.headline)
                    .foregroundStyle(isEnabled ? .white.opacity(0.92) : .white.opacity(0.42))

                Spacer()

                Text(alarmSelectionText(selection.wrappedValue, isEnabled: isEnabled))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(alarmTimeTextColor(isEnabled: isEnabled))
            }

            Toggle("", isOn: optionalAlarmEnabledBinding(selection, options: options))
                .labelsHidden()
                .disabled(!isEnabled)
                .tint(timer.isDeviceVolumeMuted ? TCGTheme.warning : TCGTheme.teal)

            vibrationToggle(
                title: "バイブ",
                isOn: vibrationEnabled,
                isEnabled: isEnabled && selection.wrappedValue != nil
            )

            if let range = sliderRange(for: sliderOptions), let fallback = sliderOptions.first {
                Slider(
                    value: optionalIntegerSliderBinding(selection, fallback: fallback),
                    in: range,
                    step: 1
                )
                .allowsHitTesting(isEnabled && selection.wrappedValue != nil)
                .opacity(selection.wrappedValue == nil ? 0.45 : 1)
                .tint(sliderAccentColor)
                .accessibilityValue(alarmSelectionText(selection.wrappedValue, isEnabled: isEnabled))
            } else if selection.wrappedValue != nil {
                Text("")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.58))
                    .frame(maxWidth: .infinity, minHeight: 31, alignment: .leading)
            } else {
                DisabledSliderPlaceholder(accentColor: sliderAccentColor)
                    .frame(maxWidth: .infinity, minHeight: 31)
            }

        }
    }

    private func vibrationToggle(
        title: String,
        isOn: Binding<Bool>,
        isEnabled: Bool
    ) -> some View {
        Toggle(isOn: isOn) {
            Label(title, systemImage: isOn.wrappedValue ? "waveform" : "iphone")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isEnabled ? .white.opacity(0.82) : .white.opacity(0.42))
        }
        .disabled(!isEnabled)
        .tint(timer.isDeviceVolumeMuted ? TCGTheme.warning : TCGTheme.teal)
        .accessibilityLabel(title)
    }

    private func alarmSelectionText(_ minute: Int?, isEnabled: Bool) -> String {
        guard isEnabled else {
            return ""
        }

        guard let minute else {
            return ""
        }

        return "\(minute)分"
    }

    private func alarmTimeTextColor(isEnabled: Bool) -> Color {
        guard isEnabled else {
            return .white.opacity(0.42)
        }

        return timer.isDeviceVolumeMuted ? TCGTheme.warning : TCGTheme.gold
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

private enum TCGTheme {
    static let ink = Color(red: 0.09, green: 0.11, blue: 0.14)
    static let felt = Color(red: 0.08, green: 0.27, blue: 0.22)
    static let feltDark = Color(red: 0.05, green: 0.12, blue: 0.16)
    static let panelTop = Color(red: 0.18, green: 0.20, blue: 0.25)
    static let panelBottom = Color(red: 0.08, green: 0.10, blue: 0.14)
    static let paper = Color(red: 0.95, green: 0.94, blue: 0.89)
    static let gold = Color(red: 0.95, green: 0.73, blue: 0.35)
    static let goldDeep = Color(red: 0.68, green: 0.43, blue: 0.12)
    static let teal = Color(red: 0.00, green: 0.48, blue: 0.52)
    static let warning = Color(red: 0.78, green: 0.13, blue: 0.16)
}

private struct PlaymatBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [TCGTheme.feltDark, TCGTheme.felt, Color(red: 0.18, green: 0.16, blue: 0.20)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Canvas { context, size in
                var grid = Path()
                for x in stride(from: -size.height, through: size.width, by: 30) {
                    grid.move(to: CGPoint(x: x, y: 0))
                    grid.addLine(to: CGPoint(x: x + size.height, y: size.height))
                }

                for x in stride(from: 0, through: size.width + size.height, by: 30) {
                    grid.move(to: CGPoint(x: x, y: 0))
                    grid.addLine(to: CGPoint(x: x - size.height, y: size.height))
                }

                context.stroke(grid, with: .color(.white.opacity(0.045)), lineWidth: 0.8)

                let cardSize = CGSize(width: 96, height: 134)
                let positions = [
                    CGPoint(x: size.width * 0.08, y: size.height * 0.18),
                    CGPoint(x: size.width * 0.72, y: size.height * 0.12),
                    CGPoint(x: size.width * 0.18, y: size.height * 0.72),
                    CGPoint(x: size.width * 0.70, y: size.height * 0.66)
                ]

                for point in positions {
                    let rect = CGRect(origin: point, size: cardSize)
                    let path = Path(roundedRect: rect, cornerRadius: 8)
                    context.stroke(path, with: .color(TCGTheme.gold.opacity(0.12)), lineWidth: 1.2)
                }
            }
        }
    }
}

private struct DisabledSliderPlaceholder: View {
    let accentColor: Color

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(accentColor.opacity(0.22))
                    .frame(height: 4)

                Circle()
                    .fill(accentColor.opacity(0.34))
                    .frame(width: 22, height: 22)
                    .offset(x: max((geometry.size.width - 22) * 0.5, 0))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(height: 31)
        .accessibilityHidden(true)
    }
}

private struct VolumeMeter: View {
    let level: Double
    let accentColor: Color

    private let segmentCount = 12

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<segmentCount, id: \.self) { index in
                Capsule()
                    .fill(segmentColor(for: index))
                    .frame(maxWidth: .infinity)
                    .frame(height: segmentHeight(for: index))
            }
        }
        .frame(maxWidth: .infinity, minHeight: 18, maxHeight: 18)
    }

    private func segmentColor(for index: Int) -> Color {
        let activeSegments = Int((min(max(level, 0), 1) * Double(segmentCount)).rounded(.up))
        return index < activeSegments ? accentColor : Color.white.opacity(0.18)
    }

    private func segmentHeight(for index: Int) -> CGFloat {
        CGFloat(8 + (index % 4) * 3)
    }
}

private struct TCGButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case secondary
        case destructive
    }

    let kind: Kind
    var isWarning = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(foregroundColor)
            .padding(.vertical, 3)
            .background(
                LinearGradient(
                    colors: gradientColors(isPressed: configuration.isPressed),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(borderColor.opacity(configuration.isPressed ? 0.35 : 0.7), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(
                color: TCGTheme.ink.opacity(configuration.isPressed ? 0.12 : 0.24),
                radius: configuration.isPressed ? 3 : 8,
                y: configuration.isPressed ? 2 : 5
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
    }

    private var foregroundColor: Color {
        if isWarning {
            return .white
        }

        switch kind {
        case .primary, .destructive:
            return .white
        case .secondary:
            return TCGTheme.ink
        }
    }

    private var borderColor: Color {
        if isWarning {
            return Color.white
        }

        switch kind {
        case .primary:
            return TCGTheme.gold
        case .secondary:
            return TCGTheme.goldDeep
        case .destructive:
            return Color.white
        }
    }

    private func gradientColors(isPressed: Bool) -> [Color] {
        let opacity = isPressed ? 0.88 : 1

        if isWarning {
            return [
                Color(red: 0.92, green: 0.20, blue: 0.18).opacity(opacity),
                Color(red: 0.50, green: 0.04, blue: 0.08).opacity(opacity)
            ]
        }

        switch kind {
        case .primary:
            return [
                Color(red: 0.08, green: 0.52, blue: 0.55).opacity(opacity),
                Color(red: 0.04, green: 0.32, blue: 0.40).opacity(opacity)
            ]
        case .secondary:
            return [
                Color.white.opacity(0.94 * opacity),
                TCGTheme.paper.opacity(opacity)
            ]
        case .destructive:
            return [
                Color(red: 0.90, green: 0.22, blue: 0.19).opacity(opacity),
                Color(red: 0.56, green: 0.06, blue: 0.10).opacity(opacity)
            ]
        }
    }
}

//
//  tcg_timerTests.swift
//  tcg-timerTests
//
//  Created by hiroaki nishida on 2026/07/06.
//

import Foundation
import Testing
@testable import tcg_timer

struct tcg_timerTests {

    @MainActor
    @Test func alarmOptionsFollowMatchDuration() throws {
        let timer = try makeTimer()

        timer.durationMinutes = 1

        #expect(timer.canUseAlarm1 == false)
        #expect(timer.canUseAlarm2 == false)
        #expect(timer.canUseAlarm3 == false)
        #expect(timer.alarm1Options.isEmpty)
        #expect(timer.alarm2Options.isEmpty)
        #expect(timer.alarm3Options.isEmpty)
        #expect(timer.alarm1Minute == nil)
        #expect(timer.alarm2Minute == nil)
        #expect(timer.alarm3Minute == nil)
    }

    @MainActor
    @Test func alarmOptionsStayOneMinuteApart() throws {
        let timer = try makeTimer()

        timer.durationMinutes = 5

        #expect(timer.alarm1Options == [4, 3, 2, 1])
        #expect(timer.alarm1Minute == Optional(4))
        #expect(timer.alarm2Minute == Optional(3))
        #expect(timer.alarm3Minute == Optional(1))
    }

    @MainActor
    @Test func alarmsCanBeUnset() throws {
        let timer = try makeTimer()

        timer.alarm1Minute = nil

        #expect(timer.alarm1Minute == nil)
        #expect(timer.alarm2Minute == nil)
        #expect(timer.alarm3Minute == nil)
        #expect(timer.canUseAlarm1)
        #expect(timer.canUseAlarm2 == false)
        #expect(timer.canUseAlarm3 == false)
    }

    @MainActor
    @Test func timerResetsWhenDurationChanges() throws {
        let timer = try makeTimer()

        timer.durationMinutes = 12

        #expect(timer.remainingSeconds == 12 * 60)
        #expect(timer.formattedRemainingTime == "12:00")
    }

    @MainActor
    @Test func durationIsClampedToFiftyMinutes() throws {
        let timer = try makeTimer()

        timer.durationMinutes = 60

        #expect(timer.durationMinutes == 50)
        #expect(timer.remainingSeconds == 50 * 60)
        #expect(timer.alarm1Options.first == 30)
    }

    @MainActor
    @Test func alarmOptionsAreCappedAtThirtyMinutes() throws {
        let timer = try makeTimer()

        timer.durationMinutes = 50

        #expect(timer.alarm1Options.first == 30)
        #expect(timer.alarm1Options.last == 1)
        #expect(timer.alarm1Options.count == 30)
    }

    @MainActor
    @Test func resetIsUnavailableWhenRemainingTimeMatchesDuration() throws {
        let timer = try makeTimer()

        #expect(timer.canResetTimer == false)

        timer.finishMatchForTesting()

        #expect(timer.canResetTimer)

        timer.reset()

        #expect(timer.canResetTimer == false)
    }

    @MainActor
    @Test func finalAlertLoopsUntilStopped() throws {
        let timer = try makeTimer()

        timer.finishMatchForTesting()

        #expect(timer.remainingSeconds == 0)
        #expect(timer.isFinalAlertPlaying)
        #expect(timer.shouldShowAlertStopButton)

        timer.stopFinalAlert()

        #expect(timer.isFinalAlertPlaying == false)
        #expect(timer.shouldShowAlertStopButton == false)
    }

    @MainActor
    @Test func timerSettingsPersistAcrossLaunches() throws {
        let suiteName = "tcg-timer-tests-\(UUID().uuidString)"
        let settingsStore = try #require(UserDefaults(suiteName: suiteName))
        settingsStore.removePersistentDomain(forName: suiteName)

        let timer = MatchTimerViewModel(settingsStore: settingsStore)
        timer.durationMinutes = 12
        timer.alarm1Minute = 8
        timer.alarm2Minute = 4
        timer.alarm3Minute = nil
        timer.alarm1VibrationEnabled = true
        timer.alarm2VibrationEnabled = false
        timer.alarm3VibrationEnabled = true
        timer.finalAlertVibrationEnabled = true

        let restoredTimer = MatchTimerViewModel(settingsStore: settingsStore)

        #expect(restoredTimer.durationMinutes == 12)
        #expect(restoredTimer.alarm1Minute == Optional(8))
        #expect(restoredTimer.alarm2Minute == Optional(4))
        #expect(restoredTimer.alarm3Minute == nil)
        #expect(restoredTimer.alarm1VibrationEnabled)
        #expect(restoredTimer.alarm2VibrationEnabled == false)
        #expect(restoredTimer.alarm3VibrationEnabled)
        #expect(restoredTimer.finalAlertVibrationEnabled)
        #expect(restoredTimer.remainingSeconds == 12 * 60)

        settingsStore.removePersistentDomain(forName: suiteName)
    }

    private func makeTimer() throws -> MatchTimerViewModel {
        let suiteName = "tcg-timer-tests-\(UUID().uuidString)"
        let settingsStore = try #require(UserDefaults(suiteName: suiteName))
        settingsStore.removePersistentDomain(forName: suiteName)
        return MatchTimerViewModel(settingsStore: settingsStore)
    }

}

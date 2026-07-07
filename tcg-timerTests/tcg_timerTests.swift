//
//  tcg_timerTests.swift
//  tcg-timerTests
//
//  Created by hiroaki nishida on 2026/07/06.
//

import Testing
@testable import tcg_timer

struct tcg_timerTests {

    @MainActor
    @Test func alarmOptionsFollowMatchDuration() {
        let timer = MatchTimerViewModel()

        timer.durationMinutes = 1

        #expect(timer.canUseAlarm1 == false)
        #expect(timer.canUseAlarm2 == false)
        #expect(timer.canUseAlarm3 == false)
        #expect(timer.alarm1Options.isEmpty)
        #expect(timer.alarm2Options.isEmpty)
        #expect(timer.alarm3Options.isEmpty)
    }

    @MainActor
    @Test func alarmOptionsStayOneMinuteApart() {
        let timer = MatchTimerViewModel()

        timer.durationMinutes = 5

        #expect(timer.alarm1Options == [4, 3, 2, 1])
        #expect(timer.alarm1Minute == 4)
        #expect(timer.alarm2Minute == 3)
        #expect(timer.alarm3Minute == 1)
    }

    @MainActor
    @Test func timerResetsWhenDurationChanges() {
        let timer = MatchTimerViewModel()

        timer.durationMinutes = 12

        #expect(timer.remainingSeconds == 12 * 60)
        #expect(timer.formattedRemainingTime == "12:00")
    }

    @MainActor
    @Test func finalAlertLoopsUntilStopped() {
        let timer = MatchTimerViewModel()

        timer.finishMatchForTesting()

        #expect(timer.remainingSeconds == 0)
        #expect(timer.isFinalAlertPlaying)
        #expect(timer.shouldShowAlertStopButton)

        timer.stopFinalAlert()

        #expect(timer.isFinalAlertPlaying == false)
        #expect(timer.shouldShowAlertStopButton == false)
    }

}

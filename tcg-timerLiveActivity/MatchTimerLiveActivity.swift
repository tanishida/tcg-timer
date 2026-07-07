//
//  MatchTimerLiveActivity.swift
//  tcg-timerLiveActivity
//
//  Created by Codex on 2026/07/07.
//

import ActivityKit
import SwiftUI
import WidgetKit

struct MatchTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MatchTimerActivityAttributes.self) { context in
            HStack(spacing: 12) {
                Image(systemName: context.state.isMuted ? "speaker.slash.fill" : "timer")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(context.state.isMuted ? Color.red : Color.yellow)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text("TCG TIMER")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)

                    countdownText(for: context)
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                }

                Spacer()
            }
            .padding(.vertical, 6)
            .activityBackgroundTint(Color(red: 0.08, green: 0.10, blue: 0.14))
            .activitySystemActionForegroundColor(context.state.isMuted ? .red : .yellow)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.state.isMuted ? "speaker.slash.fill" : "timer")
                        .foregroundStyle(context.state.isMuted ? .red : .yellow)
                }

                DynamicIslandExpandedRegion(.center) {
                    countdownText(for: context)
                        .font(.title2.bold())
                        .monospacedDigit()
                }
            } compactLeading: {
                Image(systemName: context.state.isMuted ? "speaker.slash.fill" : "timer")
                    .foregroundStyle(context.state.isMuted ? .red : .yellow)
            } compactTrailing: {
                compactCountdownText(for: context)
                    .monospacedDigit()
            } minimal: {
                Image(systemName: "timer")
            }
        }
    }

    @ViewBuilder
    private func countdownText(for context: ActivityViewContext<MatchTimerActivityAttributes>) -> some View {
        if context.state.remainingSeconds <= 0 {
            Text("00:00")
        } else {
            Text(timerInterval: Date()...context.state.endsAt, countsDown: true)
        }
    }

    @ViewBuilder
    private func compactCountdownText(for context: ActivityViewContext<MatchTimerActivityAttributes>) -> some View {
        if context.state.remainingSeconds <= 0 {
            Text("0:00")
        } else {
            Text(timerInterval: Date()...context.state.endsAt, countsDown: true)
        }
    }
}

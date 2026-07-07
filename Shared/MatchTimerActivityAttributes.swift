//
//  MatchTimerActivityAttributes.swift
//  tcg-timer
//
//  Created by Codex on 2026/07/07.
//

import ActivityKit
import Foundation

struct MatchTimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endsAt: Date
        var remainingSeconds: Int
        var isMuted: Bool
    }

    var durationMinutes: Int
}

//
//  tcg_timerApp.swift
//  tcg-timer
//
//  Created by hiroaki nishida on 2026/07/06.
//

import SwiftUI
import UIKit

@main
struct tcg_timerApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { newScenePhase in
            UIApplication.shared.isIdleTimerDisabled = newScenePhase == .active
        }
    }
}

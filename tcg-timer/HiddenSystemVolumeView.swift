//
//  HiddenSystemVolumeView.swift
//  tcg-timer
//
//  Created by hiroaki nishida on 2026/07/07.
//

import MediaPlayer
import SwiftUI

struct HiddenSystemVolumeView: UIViewRepresentable {
    let onVolumeChanged: (Float) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onVolumeChanged: onVolumeChanged)
    }

    func makeUIView(context: Context) -> MPVolumeView {
        let volumeView = MPVolumeView(frame: .zero)
        volumeView.showsVolumeSlider = true
        volumeView.isUserInteractionEnabled = false
        context.coordinator.attach(volumeView)
        return volumeView
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {
        context.coordinator.refreshSliderIfNeeded()
    }

    final class Coordinator: NSObject {
        private let onVolumeChanged: (Float) -> Void
        private weak var volumeView: MPVolumeView?
        private weak var volumeSlider: UISlider?
        private var appActivationObserver: NSObjectProtocol?
        private var pendingWorkItems: [DispatchWorkItem] = []

        init(onVolumeChanged: @escaping (Float) -> Void) {
            self.onVolumeChanged = onVolumeChanged
            super.init()
            appActivationObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.reportVolumeRepeatedly()
            }
        }

        func attach(_ volumeView: MPVolumeView) {
            guard self.volumeView !== volumeView else {
                refreshSliderIfNeeded()
                return
            }

            self.volumeView = volumeView
            resolveSlider()
            reportVolumeRepeatedly()
        }

        func refreshSliderIfNeeded() {
            resolveSlider()
        }

        @discardableResult
        private func resolveSlider() -> Bool {
            guard let volumeView else {
                return false
            }

            let slider = volumeView.subviews.compactMap { $0 as? UISlider }.first
            guard volumeSlider !== slider else {
                return false
            }

            volumeSlider?.removeTarget(self, action: nil, for: .valueChanged)
            volumeSlider = slider
            volumeSlider?.addTarget(self, action: #selector(volumeSliderValueChanged), for: .valueChanged)
            return true
        }

        @objc private func volumeSliderValueChanged(_ slider: UISlider) {
            onVolumeChanged(slider.value)
        }

        private func reportVolumeRepeatedly() {
            cancelPendingReports()
            [0.0, 0.1, 0.3, 0.7, 1.2, 2.0, 3.0].forEach { delay in
                scheduleVolumeReport(after: delay)
            }
        }

        private func scheduleVolumeReport(after delay: TimeInterval) {
            let workItem = DispatchWorkItem { [weak self] in
                self?.resolveSlider()
                guard let slider = self?.volumeSlider else {
                    return
                }

                self?.onVolumeChanged(slider.value)
            }

            pendingWorkItems.append(workItem)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
        }

        private func cancelPendingReports() {
            pendingWorkItems.forEach { $0.cancel() }
            pendingWorkItems.removeAll()
        }

        deinit {
            cancelPendingReports()
            if let appActivationObserver {
                NotificationCenter.default.removeObserver(appActivationObserver)
            }
        }
    }
}

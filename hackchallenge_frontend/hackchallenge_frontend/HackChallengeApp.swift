//
//  HackChallengeApp.swift
//  hackchallenge_frontend
//
//  Created by Cory Fan on 11/22/26.
//

import SwiftUI

enum AppAppearance: String, CaseIterable {
    case dark = "Dark"
    case light = "Light"

    static let storageKey = "appAppearance"

    var colorScheme: ColorScheme {
        self == .dark ? .dark : .light
    }
}

@main
struct HackChallengeApp: App {
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .dark

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(appearance.colorScheme)
        }
    }
}

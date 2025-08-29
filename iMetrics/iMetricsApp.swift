//
//  iMetricsApp.swift
//  iMetrics
//
//  Created by Dhruv Gohil on 29/08/25.
//

import SwiftUI

@main
struct iMetricsApp: App {
    @AppStorage("isDarkMode") private var isDarkMode: Bool = false

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(isDarkMode ? .dark : .light)
        }
    }
}

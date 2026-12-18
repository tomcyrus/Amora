import SwiftUI

@main
struct ATMORAApp: App {
    var body: some Scene {
        WindowGroup("ATMORA") {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--run-checks") { AppDebugChecksView() }
            else { AtmoraAppRoot() }
            #else
            AtmoraAppRoot()
            #endif
        }
    }
}

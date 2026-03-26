// ============================================================================
// App.swift (MetalEngine.swift)
// MetalEngine
//
// The application entry point. Uses SwiftUI's App protocol to define
// the window and scene structure.
//
// NOTE ON SPM EXECUTABLES:
// When running a SwiftUI app from a Swift Package Manager executable
// (as opposed to an Xcode project), the app doesn't automatically get
// proper macOS app behavior (menu bar, dock icon, focus). We fix this
// with `NSApplication.shared.setActivationPolicy(.regular)`.
// ============================================================================

import SwiftUI

// MARK: - MetalEngineApp

/// The main entry point for the Metal Engine application.
///
/// `@main` tells Swift this is where execution begins. The `App` protocol
/// defines the structure of our application — what windows it has and
/// what views they contain.
@main
struct MetalEngineApp: App {

    /// Defines the app's window structure.
    ///
    /// `WindowGroup` creates a standard macOS window that the user can
    /// resize, minimize, and close. It also supports multiple windows
    /// (Cmd+N creates a new one) — each gets its own independent MetalView
    /// and Renderer.
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear {
                    // Without this, an SPM executable that uses SwiftUI won't appear
                    // in the Dock or show a menu bar. `.regular` means "this is a
                    // normal GUI application" (as opposed to a background process).
                    //
                    // We call this in onAppear (not App.init) because NSApplication
                    // isn't fully initialized during the App struct's init phase.
                    NSApplication.shared.setActivationPolicy(.regular)

                    // Bring the window to the foreground. Without this, the window
                    // might open behind other windows on first launch.
                    NSApplication.shared.activate(ignoringOtherApps: true)
                }
        }
        .defaultSize(width: 800, height: 600)
    }
}

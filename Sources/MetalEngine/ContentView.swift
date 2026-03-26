// ============================================================================
// ContentView.swift
// MetalEngine
//
// The main SwiftUI view that hosts our Metal rendering surface.
// Currently simple — just displays the MetalView. As the engine grows,
// this is where we'd add UI overlays (debug info, controls, etc.).
// ============================================================================

import SwiftUI

// MARK: - ContentView

/// The root view of our application.
///
/// This view hosts the `MetalView` and sets minimum window dimensions.
/// SwiftUI manages the window lifecycle, and the MetalView handles all
/// GPU rendering internally.
struct ContentView: View {
    var body: some View {
        // The MetalView fills the entire window.
        // As the window resizes, the MTKView resizes with it, and
        // Renderer.mtkView(_:drawableSizeWillChange:) is called.
        MetalView()
            .frame(minWidth: 800, minHeight: 600)
    }
}

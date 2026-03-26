// ============================================================================
// MetalView.swift
// MetalEngine
//
// Bridges SwiftUI and MetalKit by wrapping MTKView in an NSViewRepresentable.
//
// WHY IS THIS NEEDED?
// SwiftUI is a declarative UI framework — you describe what you want, and
// SwiftUI figures out the details. But MTKView is an imperative AppKit view
// that needs direct setup (assigning delegates, configuring properties).
//
// NSViewRepresentable is the bridge pattern Apple provides: it lets you embed
// any AppKit (NSView) component inside a SwiftUI view hierarchy. We use it
// to put our Metal rendering surface into the SwiftUI window.
// ============================================================================

import SwiftUI
import MetalKit

// MARK: - MetalView

/// A SwiftUI view that displays Metal-rendered content.
///
/// This struct wraps an `MTKView` (MetalKit's rendering view) so it can be
/// used in SwiftUI. The actual rendering is handled by the `Renderer` class,
/// which is created and held by the `Coordinator`.
///
/// **SwiftUI lifecycle:**
/// 1. `makeCoordinator()` — called first, creates our Coordinator
/// 2. `makeNSView()` — called once, creates and configures the MTKView
/// 3. `updateNSView()` — called when SwiftUI state changes (unused for now)
/// 4. The MTKView's display link then calls `Renderer.draw(in:)` each frame
struct MetalView: NSViewRepresentable {

    // -----------------------------------------------------------------------
    // Coordinator
    //
    // The Coordinator is a long-lived object that SwiftUI creates to hold
    // references that need to outlive individual view updates. We use it
    // to keep our Renderer alive — without this, the Renderer would be
    // deallocated after makeNSView() returns, and draw callbacks would stop.
    // -----------------------------------------------------------------------

    /// Holds the Renderer reference across SwiftUI view updates.
    class Coordinator {
        /// Our Metal renderer. Optional because initialization can fail
        /// (e.g., no Metal-capable GPU).
        var renderer: Renderer?
    }

    /// Creates the Coordinator that will hold our Renderer.
    ///
    /// SwiftUI calls this BEFORE `makeNSView()`, so the coordinator is
    /// ready when we need to assign the renderer.
    func makeCoordinator() -> Coordinator {
        return Coordinator()
    }

    /// Creates and configures the MTKView for Metal rendering.
    ///
    /// This method is called ONCE when SwiftUI first needs to display this
    /// view. Here we:
    ///   1. Create an MTKView
    ///   2. Assign a Metal device (GPU)
    ///   3. Configure display properties
    ///   4. Create our Renderer and set it as the view's delegate
    ///
    /// After this, MetalKit's internal display link takes over and calls
    /// `Renderer.draw(in:)` at the screen's refresh rate.
    ///
    /// - Parameter context: Provides access to the Coordinator and SwiftUI environment.
    /// - Returns: A configured MTKView ready for rendering.
    func makeNSView(context: Context) -> MTKView {
        let mtkView = MTKView()

        // ------------------------------------------------------------------
        // Assign the Metal device (GPU)
        //
        // The MTKView needs a device to create drawables (textures it renders
        // into). We get the system default device — this returns the best
        // available GPU on the system.
        // ------------------------------------------------------------------
        guard let device = MTLCreateSystemDefaultDevice() else {
            fatalError("Metal is not supported on this system. Metal requires a Mac with Apple Silicon or a supported discrete/integrated GPU.")
        }
        mtkView.device = device

        // ------------------------------------------------------------------
        // Configure the view's appearance
        // ------------------------------------------------------------------

        // The background color shown before/behind our rendered content.
        // Dark gray gives good contrast with our colorful triangle.
        // clearColor is in RGBA format, range 0.0 to 1.0.
        mtkView.clearColor = MTLClearColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1.0)

        // Pixel format for the color output. bgra8Unorm is the standard format:
        // Blue-Green-Red-Alpha, 8 bits per channel, unsigned normalized.
        // This must match what we set in the render pipeline descriptor.
        mtkView.colorPixelFormat = .bgra8Unorm

        // ------------------------------------------------------------------
        // Create the Renderer and set it as the view's delegate
        //
        // The delegate pattern: MTKView calls our Renderer's draw(in:) method
        // each frame. The Renderer is held by the Coordinator so it stays
        // alive as long as the view exists.
        // ------------------------------------------------------------------
        if let renderer = Renderer(mtkView: mtkView) {
            context.coordinator.renderer = renderer
            mtkView.delegate = renderer
        } else {
            print("Warning: Failed to create Renderer. The view will show the clear color only.")
        }

        return mtkView
    }

    /// Called when SwiftUI state changes and the view might need updating.
    ///
    /// For our simple app, there's no SwiftUI state driving the Metal view,
    /// so this is empty. In a more complex app, you might update uniforms,
    /// camera position, or other parameters here based on SwiftUI state.
    ///
    /// - Parameters:
    ///   - nsView: The existing MTKView to update.
    ///   - context: The SwiftUI context with access to the Coordinator.
    func updateNSView(_ nsView: MTKView, context: Context) {
        // No dynamic state to update yet.
        // Future: pass camera transforms, time, or other parameters to the renderer.
    }
}

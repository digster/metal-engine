// ============================================================================
// Renderer.swift
// MetalEngine
//
// The core of our Metal rendering setup. This class:
//   1. Initializes all Metal objects (device, queue, pipeline, buffers)
//   2. Implements MTKViewDelegate to receive draw callbacks each frame
//   3. Encodes and submits GPU commands to render our triangle
//
// This is the most important file in the project — it's where the CPU talks
// to the GPU.
// ============================================================================

import MetalKit

// MARK: - Renderer

/// Manages the Metal rendering pipeline and draws frames.
///
/// `Renderer` is the bridge between our application and the GPU. It sets up
/// the rendering pipeline once at initialization, then draws a frame every
/// time the display refreshes (~60 or 120 times per second).
///
/// **Inheritance chain:**
/// - `NSObject`: Required for Objective-C interop (MTKViewDelegate is an ObjC protocol)
/// - `MTKViewDelegate`: Provides the `draw(in:)` callback that MetalKit calls each frame
///
/// **Threading note**: MTKView's delegate methods (draw, drawableSizeWillChange)
/// are always called on the main thread by MetalKit's display link. We keep this
/// class simple by not adding explicit concurrency annotations — in Swift 5
/// language mode, this works naturally without isolation concerns.
class Renderer: NSObject, MTKViewDelegate {

    // =======================================================================
    // MARK: - Metal Objects
    //
    // These are the core Metal objects, created once and reused every frame.
    // Creating them is expensive (especially pipelineState), so we do it once
    // in init() and hold references for the lifetime of the app.
    // =======================================================================

    /// The GPU device — our handle to the graphics hardware.
    ///
    /// `MTLDevice` represents one GPU. Most Macs have one GPU, but some have
    /// multiple (e.g., MacBook Pro with integrated + discrete). We use the
    /// system default, which picks the best available GPU.
    ///
    /// Everything in Metal starts from the device — you need it to create
    /// command queues, buffers, textures, pipeline states, and more.
    let device: MTLDevice

    /// The command queue — schedules work for the GPU.
    ///
    /// Think of it as a mailbox: we put command buffers (letters with GPU
    /// instructions) into the queue, and the GPU processes them in order.
    ///
    /// You typically create ONE command queue per GPU and reuse it for the
    /// entire lifetime of your application.
    let commandQueue: MTLCommandQueue

    /// The render pipeline state — compiled GPU instructions for rendering.
    ///
    /// This is the most expensive object to create. It takes our vertex shader,
    /// fragment shader, and rendering configuration, and compiles everything
    /// into optimized GPU machine code.
    ///
    /// A pipeline state is immutable once created — to change shaders or
    /// configuration, you create a new one. For our simple app, we only need
    /// one pipeline state.
    let pipelineState: MTLRenderPipelineState

    /// The vertex buffer — triangle vertex data stored in GPU-accessible memory.
    ///
    /// `MTLBuffer` is a block of memory that both the CPU and GPU can access.
    /// We upload our triangle's vertex data (positions and colors) into this
    /// buffer once, and the GPU reads from it every frame.
    ///
    /// For our static triangle, the data never changes, so we upload once and
    /// render many times. For animated geometry, you'd update the buffer or
    /// use multiple buffers (called "triple buffering").
    let vertexBuffer: MTLBuffer

    /// The number of vertices to draw.
    ///
    /// We store this separately so the draw call knows how many vertices to
    /// process. For our triangle, this is always 3.
    let vertexCount: Int

    // =======================================================================
    // MARK: - Initialization
    // =======================================================================

    /// Creates a new Renderer and sets up the entire Metal pipeline.
    ///
    /// This is where ALL the one-time setup happens:
    ///   1. Get the GPU device
    ///   2. Create a command queue
    ///   3. Compile the shaders
    ///   4. Build the render pipeline state
    ///   5. Upload vertex data to the GPU
    ///
    /// If any step fails, the initializer returns `nil` (it's failable).
    ///
    /// - Parameter mtkView: The MetalKit view we'll render into. We need this
    ///   to match our pipeline's pixel format to the view's format.
    init?(mtkView: MTKView) {
        // ------------------------------------------------------------------
        // Step 1: Get the GPU device
        //
        // MTLCreateSystemDefaultDevice() returns the best available GPU.
        // This can return nil on systems without Metal support (e.g., very
        // old Macs or headless Linux), so we guard against that.
        // ------------------------------------------------------------------
        guard let device = mtkView.device else {
            print("Error: MTKView has no Metal device assigned")
            return nil
        }
        self.device = device

        // ------------------------------------------------------------------
        // Step 2: Create the command queue
        //
        // The command queue is how we send work to the GPU. We create one
        // and reuse it for every frame. The queue internally manages a pool
        // of command buffers.
        // ------------------------------------------------------------------
        guard let commandQueue = device.makeCommandQueue() else {
            print("Error: Failed to create Metal command queue")
            return nil
        }
        self.commandQueue = commandQueue

        // ------------------------------------------------------------------
        // Step 3: Compile shaders from source string
        //
        // `makeLibrary(source:options:)` compiles MSL source code into GPU
        // machine code at runtime. This returns an MTLLibrary, which is a
        // collection of compiled shader functions.
        //
        // In a production app, you'd typically pre-compile shaders at build
        // time for faster startup. For our learning project, runtime
        // compilation is simpler and lets us keep everything in Swift files.
        // ------------------------------------------------------------------
        let library: MTLLibrary
        do {
            library = try device.makeLibrary(source: ShaderDefinitions.source, options: nil)
        } catch {
            print("Error: Failed to compile Metal shaders:\n\(error.localizedDescription)")
            return nil
        }

        // Retrieve individual shader functions from the compiled library.
        // These names must exactly match the function names in our MSL code.
        guard let vertexFunction = library.makeFunction(name: "vertex_main") else {
            print("Error: Could not find 'vertex_main' shader function")
            return nil
        }
        guard let fragmentFunction = library.makeFunction(name: "fragment_main") else {
            print("Error: Could not find 'fragment_main' shader function")
            return nil
        }

        // ------------------------------------------------------------------
        // Step 4: Build the render pipeline state
        //
        // The pipeline descriptor is like a recipe — it specifies:
        //   - Which vertex shader to use
        //   - Which fragment shader to use
        //   - The pixel format of the output (must match the view)
        //
        // We then "bake" this recipe into a pipeline state, which the GPU
        // can execute efficiently. This baking step is expensive (it compiles
        // and optimizes GPU code), which is why we do it once and reuse.
        // ------------------------------------------------------------------
        let pipelineDescriptor = MTLRenderPipelineDescriptor()
        pipelineDescriptor.vertexFunction = vertexFunction
        pipelineDescriptor.fragmentFunction = fragmentFunction

        // The color attachment is where our rendered pixels go. We need to
        // match the pixel format of the MTKView so the GPU writes in the
        // correct format. `.bgra8Unorm` = Blue-Green-Red-Alpha, 8 bits each,
        // unsigned normalized (0.0 to 1.0 maps to 0 to 255).
        pipelineDescriptor.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
        } catch {
            print("Error: Failed to create render pipeline state:\n\(error.localizedDescription)")
            return nil
        }

        // ------------------------------------------------------------------
        // Step 5: Upload vertex data to GPU memory
        //
        // `makeBuffer(bytes:length:options:)` copies our vertex array from
        // CPU memory into a buffer accessible by the GPU.
        //
        // - `bytes`: Pointer to our vertex data
        // - `length`: Total size in bytes (number of vertices × stride per vertex)
        // - `options`: Memory mode. `.storageModeShared` means both CPU and
        //   GPU can access this memory. For static data, `.storageModePrivate`
        //   would be faster (GPU-only), but shared is simpler to start with.
        // ------------------------------------------------------------------
        let vertices = TriangleData.vertices
        let bufferSize = vertices.count * MemoryLayout<Vertex>.stride

        guard let vertexBuffer = device.makeBuffer(
            bytes: vertices,
            length: bufferSize,
            options: .storageModeShared
        ) else {
            print("Error: Failed to create vertex buffer")
            return nil
        }
        vertexBuffer.label = "Triangle Vertex Buffer"
        self.vertexBuffer = vertexBuffer
        self.vertexCount = vertices.count

        // NSObject init must be called after all stored properties are set
        super.init()
    }

    // =======================================================================
    // MARK: - MTKViewDelegate — Frame Rendering
    // =======================================================================

    /// Called every frame by MetalKit when the display refreshes.
    ///
    /// This is the render loop — the heart of real-time graphics. At 60 FPS,
    /// this method runs 60 times per second. Everything here should be fast.
    ///
    /// **The rendering sequence (every frame):**
    /// ```
    /// Command Buffer  →  Render Encoder  →  Draw Call  →  Present  →  Commit
    ///   (new letter)    (write commands)   (add triangle)  (show it)  (send to GPU)
    /// ```
    ///
    /// - Parameter view: The MTKView requesting a frame to be drawn.
    func draw(in view: MTKView) {
        // ------------------------------------------------------------------
        // Guard 1: Get the render pass descriptor
        //
        // The render pass descriptor tells Metal:
        //   - What to render into (the view's current drawable texture)
        //   - What to do at the start of the pass (clear to a background color)
        //   - What to do at the end (store the result so it appears on screen)
        //
        // This can be nil if the view isn't ready (e.g., during window resize).
        // ------------------------------------------------------------------
        guard let renderPassDescriptor = view.currentRenderPassDescriptor else {
            return
        }

        // ------------------------------------------------------------------
        // Guard 2: Create a command buffer
        //
        // A command buffer is like a letter to the GPU — we'll write rendering
        // instructions into it, then "mail" it (commit) to the GPU for execution.
        //
        // Command buffers are lightweight and created fresh each frame.
        // ------------------------------------------------------------------
        guard let commandBuffer = commandQueue.makeCommandBuffer() else {
            return
        }
        commandBuffer.label = "Frame Command Buffer"

        // ------------------------------------------------------------------
        // Guard 3: Create a render command encoder
        //
        // The encoder is like a pen — we use it to write rendering commands
        // into the command buffer. It encodes commands specific to a render
        // pass (setting pipeline state, binding buffers, issuing draw calls).
        //
        // We pass the render pass descriptor so the encoder knows what
        // textures to render into and how to clear them.
        // ------------------------------------------------------------------
        guard let renderEncoder = commandBuffer.makeRenderCommandEncoder(
            descriptor: renderPassDescriptor
        ) else {
            return
        }
        renderEncoder.label = "Triangle Render Encoder"

        // ------------------------------------------------------------------
        // Encode rendering commands
        //
        // These calls don't execute immediately — they record instructions
        // that the GPU will execute later when we commit the command buffer.
        // ------------------------------------------------------------------

        // Tell the GPU which pipeline to use (our vertex + fragment shaders
        // and their configuration).
        renderEncoder.setRenderPipelineState(pipelineState)

        // Bind our vertex buffer at index 0. This makes the data available
        // to our vertex shader as `[[buffer(0)]]`.
        // - offset: 0 means start reading from the beginning of the buffer
        // - index: 0 matches the [[buffer(0)]] attribute in our shader
        renderEncoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)

        // Issue the draw call — this tells the GPU to process our vertices
        // through the pipeline.
        // - type: .triangle means every 3 vertices form one triangle
        // - vertexStart: begin at vertex index 0
        // - vertexCount: process 3 vertices (one triangle)
        renderEncoder.drawPrimitives(
            type: .triangle,
            vertexStart: 0,
            vertexCount: vertexCount
        )

        // ------------------------------------------------------------------
        // Finalize and submit
        // ------------------------------------------------------------------

        // Signal that we're done encoding commands for this render pass.
        // After this, no more commands can be added to this encoder.
        renderEncoder.endEncoding()

        // Tell Metal to display the rendered image once the GPU finishes.
        // `currentDrawable` is the texture that will appear on screen.
        if let drawable = view.currentDrawable {
            commandBuffer.present(drawable)
        }

        // Submit the command buffer to the GPU for execution.
        // The GPU will process our commands asynchronously — this call
        // returns immediately and the GPU works in the background.
        commandBuffer.commit()
    }

    /// Called when the view's drawable size changes (e.g., window resize).
    ///
    /// This is where you'd update projection matrices, resize render targets,
    /// or recalculate aspect ratios. For our simple triangle in NDC, we don't
    /// need to do anything yet — the triangle will stretch/squish with the
    /// window. We'll fix this in a future lesson when we add projection matrices.
    ///
    /// - Parameters:
    ///   - view: The MTKView that changed size.
    ///   - size: The new drawable size in pixels.
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        // TODO: Update projection matrix when we add 3D transforms
    }
}

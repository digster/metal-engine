# Metal Engine — Learning Companion Guide

This document is a comprehensive guide to understanding everything in this codebase. It explains Metal concepts from scratch, walks through the code, and connects theory to implementation. Use it alongside the source files for reference.

---

## Table of Contents

1. [What is Metal?](#1-what-is-metal)
2. [The GPU vs The CPU](#2-the-gpu-vs-the-cpu)
3. [The Rendering Pipeline](#3-the-rendering-pipeline)
4. [Our Project Structure](#4-our-project-structure)
5. [Key Concepts Deep Dive](#5-key-concepts-deep-dive)
6. [Code Walkthrough: From App Launch to Pixels](#6-code-walkthrough-from-app-launch-to-pixels)
7. [The Shaders Explained](#7-the-shaders-explained)
8. [What Happens Each Frame](#8-what-happens-each-frame)
9. [Memory Layout: Why Bytes Matter](#9-memory-layout-why-bytes-matter)
10. [The SwiftUI-Metal Bridge](#10-the-swiftui-metal-bridge)
11. [Experiments to Try](#11-experiments-to-try)
12. [Glossary](#12-glossary)
13. [Next Steps](#13-next-steps)

---

## 1. What is Metal?

Metal is Apple's low-level API for programming the GPU (Graphics Processing Unit). Think of it as a way to talk directly to the graphics chip in your Mac, iPhone, or iPad.

**Why "low-level"?** Unlike higher-level frameworks (SceneKit, RealityKit) that handle rendering details for you, Metal gives you explicit control over:
- What data gets sent to the GPU
- How that data is processed (via shaders)
- When and how rendering commands are submitted

**Why use Metal?** Metal is the foundation for all graphics on Apple platforms. SceneKit, SpriteKit, Core Image, and even SwiftUI's rendering all use Metal under the hood. Learning Metal means understanding what's really happening when pixels appear on your screen.

**Metal vs. Other APIs:**
| API | Platform | Level |
|-----|----------|-------|
| Metal | Apple only | Low-level |
| Vulkan | Cross-platform | Low-level |
| OpenGL | Cross-platform (deprecated on Apple) | Medium-level |
| DirectX 12 | Windows only | Low-level |

---

## 2. The GPU vs The CPU

Understanding why GPUs exist is key to understanding Metal.

**CPU (Central Processing Unit):**
- Few powerful cores (8-24 on modern Macs)
- Optimized for sequential, complex tasks
- Great at: running your app, handling UI, making decisions

**GPU (Graphics Processing Unit):**
- Thousands of small cores (Apple M4 Pro has ~16 GPU cores, each with many execution units)
- Optimized for doing the same operation on many pieces of data simultaneously
- Great at: processing millions of pixels/vertices in parallel

**The Key Insight:** Rendering a frame means doing the same calculation (vertex transformation, color computation) for millions of data points. The GPU's massively parallel architecture makes this fast.

```
CPU approach (sequential):          GPU approach (parallel):
Process vertex 1 ──→ done          Process vertex 1 ──→ done
Process vertex 2 ──→ done          Process vertex 2 ──→ done    ← all at the
Process vertex 3 ──→ done          Process vertex 3 ──→ done       same time!
...                                ...
Process vertex 1M ──→ done         Process vertex 1M ──→ done
Total: 1M × time_per_vertex        Total: ~1 × time_per_vertex
```

---

## 3. The Rendering Pipeline

The rendering pipeline is the sequence of steps that transforms 3D geometry data into 2D pixels on your screen. Here's the complete pipeline:

```
┌──────────────┐     ┌──────────────┐     ┌──────────────┐     ┌──────────────┐
│  Vertex Data │────→│Vertex Shader │────→│  Rasterizer  │────→│Fragment Shader│
│  (our input) │     │(programmable)│     │  (hardware)  │     │(programmable) │
└──────────────┘     └──────────────┘     └──────────────┘     └──────────────┘
                                                                       │
                                                                       ▼
                                                               ┌──────────────┐
                                                               │ Framebuffer  │
                                                               │  (screen!)   │
                                                               └──────────────┘
```

### Stage 1: Vertex Data (CPU → GPU)

This is the input — the raw geometry data we create on the CPU and upload to the GPU. Each vertex has attributes like position and color.

**In our code:** `Types.swift` defines the `Vertex` struct. `TriangleData.vertices` provides the 3 vertices. The `Renderer` uploads them to a `MTLBuffer`.

### Stage 2: Vertex Shader (Programmable — runs on GPU)

A small program that runs **once per vertex**. It reads vertex attributes and outputs a transformed position. For our triangle (3 vertices), this runs 3 times.

**What it does in our project:** Reads position and color from the buffer, converts the 3D position to a 4D clip-space coordinate, passes the color through unchanged.

**In our code:** The `vertex_main` function in `ShaderDefinitions.swift`.

### Stage 3: Rasterizer (Fixed hardware — not programmable)

The rasterizer takes the triangle (defined by 3 vertex positions) and figures out which pixels on screen it covers. For each covered pixel, it generates a **fragment** — a potential pixel with interpolated attributes.

**The magic of interpolation:** If vertex A is red and vertex B is green, a pixel halfway between them gets a color that's 50% red + 50% green. This happens automatically for ALL vertex attributes (position, color, texture coordinates, etc.).

```
       Red (vertex 0)
        /\
       /  \           Pixel at center: ~33% red + 33% green + 33% blue
      /    \          Pixel near top:  ~90% red + 5% green + 5% blue
     /  ◦   \         Pixel at bottom-left: ~5% red + 90% green + 5% blue
    /        \
   /──────────\
Green          Blue
(vertex 1)    (vertex 2)
```

### Stage 4: Fragment Shader (Programmable — runs on GPU)

A small program that runs **once per fragment** (pixel). It receives the interpolated attributes from the rasterizer and outputs a final color for that pixel.

**What it does in our project:** Simply returns the interpolated color. In more complex renderers, this is where lighting calculations, texture sampling, and visual effects happen.

**In our code:** The `fragment_main` function in `ShaderDefinitions.swift`.

### Stage 5: Framebuffer (Output)

The final pixel colors are written to the framebuffer — a texture that represents the screen contents. The display hardware reads this texture and shows it on your monitor.

---

## 4. Our Project Structure

```
Sources/MetalEngine/
│
├── MetalEngine.swift          ← Entry point: creates the window
│   └── @main struct MetalEngineApp
│
├── ContentView.swift          ← SwiftUI view: hosts the Metal surface
│   └── struct ContentView: View
│
├── MetalView.swift            ← Bridge: connects SwiftUI to MTKView
│   └── struct MetalView: NSViewRepresentable
│       └── class Coordinator (holds Renderer reference)
│
├── Renderer.swift             ← Heart: all Metal setup + per-frame drawing
│   └── class Renderer: NSObject, MTKViewDelegate
│       ├── init?(mtkView:)     → one-time Metal setup
│       └── draw(in:)           → called every frame
│
├── ShaderDefinitions.swift    ← GPU programs (MSL source as string)
│   └── enum ShaderDefinitions
│       └── static let source   → vertex + fragment shader code
│
└── Types.swift                ← Shared data structures
    ├── struct Vertex           → position + color per vertex
    └── enum TriangleData       → the 3 vertices of our triangle
```

**Data flow:** App → ContentView → MetalView → creates Renderer → Renderer draws each frame

---

## 5. Key Concepts Deep Dive

### 5.1 MTLDevice — The GPU Handle

```swift
// Renderer.swift — init
guard let device = mtkView.device else { ... }
```

`MTLDevice` is your gateway to the GPU. Every Metal object is created through the device. Think of it as a factory that produces GPU resources.

**Key rule:** Create ONE device and share it everywhere. Creating a device is cheap, but it's the anchor for all other objects.

### 5.2 MTLCommandQueue — The Work Scheduler

```swift
// Renderer.swift — init
guard let commandQueue = device.makeCommandQueue() else { ... }
```

The command queue is a FIFO (first-in, first-out) queue of work for the GPU. You put command buffers into it, and the GPU processes them in order.

**Analogy:** The command queue is a **mailbox**. You drop off letters (command buffers) and the mail carrier (GPU) picks them up and processes them.

**Key rule:** Create ONE command queue per GPU and reuse it for the lifetime of your app.

### 5.3 MTLRenderPipelineState — The Compiled Pipeline

```swift
// Renderer.swift — init
let pipelineDescriptor = MTLRenderPipelineDescriptor()
pipelineDescriptor.vertexFunction = vertexFunction
pipelineDescriptor.fragmentFunction = fragmentFunction
pipelineDescriptor.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat
pipelineState = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
```

The pipeline state combines your shaders + configuration into optimized GPU machine code. It tells the GPU: "Here's exactly how to process vertices and produce pixels."

**Why a descriptor then a state?** The descriptor is a mutable recipe. The state is the frozen, compiled result. Separating them means you can create multiple states from tweaked descriptors without rewriting the configuration from scratch.

**Key rule:** Pipeline states are **expensive to create** (they compile GPU code). Create them once during initialization and reuse.

### 5.4 MTLBuffer — GPU Memory

```swift
// Renderer.swift — init
guard let vertexBuffer = device.makeBuffer(
    bytes: vertices,
    length: bufferSize,
    options: .storageModeShared
) else { ... }
```

A buffer is a block of memory accessible by the GPU (and optionally the CPU). We use it to store vertex data.

**Storage modes:**
| Mode | CPU Access | GPU Access | Best For |
|------|-----------|-----------|----------|
| `.storageModeShared` | Read/Write | Read/Write | Data that changes frequently |
| `.storageModePrivate` | None | Read/Write | Static data (GPU-only, fastest) |
| `.storageModeManaged` | Read/Write (explicit sync) | Read/Write | Large data with infrequent CPU updates |

We use `.storageModeShared` for simplicity. For static triangle data, `.storageModePrivate` would be slightly faster, but the difference is negligible for our case.

### 5.5 Normalized Device Coordinates (NDC)

NDC is the coordinate system Metal uses for final screen output:

```
        +1.0 (top)
          │
          │
-1.0 ─────┼───── +1.0
(left)    │      (right)
          │
        -1.0 (bottom)

Z: 0.0 (near) to 1.0 (far)
```

The center of the screen is `(0, 0)`. Anything outside the -1 to +1 range in x/y is off-screen and gets clipped (discarded).

Our triangle vertices in NDC:
- Top: `(0.0, 0.5, 0.0)` — centered horizontally, upper half
- Bottom-left: `(-0.5, -0.5, 0.0)` — left side, lower half
- Bottom-right: `(0.5, -0.5, 0.0)` — right side, lower half

In a real 3D engine, you'd use transformation matrices to convert 3D world positions into NDC. We skip that for now by placing vertices directly in NDC.

### 5.6 The Command Encoding Pattern

Metal uses a **record-then-execute** pattern:

```
1. Create command buffer     → blank letter
2. Create render encoder     → start writing
3. Set pipeline state        → "use these shaders"
4. Set vertex buffer         → "here's the data"
5. Draw primitives           → "draw a triangle"
6. End encoding              → seal the letter
7. Present drawable          → "show result on screen"
8. Commit                    → drop in the mailbox → GPU picks it up
```

This pattern exists because the GPU runs asynchronously. By recording all commands first and submitting them as a batch, the GPU can optimize execution and run without waiting for the CPU.

---

## 6. Code Walkthrough: From App Launch to Pixels

Here's exactly what happens when you run `swift run MetalEngine`:

### Step 1: App Creates a Window

```
MetalEngine.swift → MetalEngineApp → WindowGroup → ContentView
```

SwiftUI creates a macOS window and places our `ContentView` inside it. The `onAppear` modifier activates the app in the Dock.

### Step 2: MetalView Creates the Rendering Surface

```
ContentView.body → MetalView → makeNSView(context:)
```

`MetalView` (an `NSViewRepresentable`) creates an `MTKView` — this is the actual rendering surface backed by Metal. It:
1. Gets the default Metal device (`MTLCreateSystemDefaultDevice()`)
2. Assigns it to the view
3. Sets the pixel format and clear color
4. Creates a `Renderer` and makes it the view's delegate

### Step 3: Renderer Initializes the Metal Pipeline

```
Renderer.init?(mtkView:)
```

This is the big one. The Renderer:

1. **Grabs the device** from the view — `mtkView.device`
2. **Creates a command queue** — `device.makeCommandQueue()`
3. **Compiles shaders** — `device.makeLibrary(source: ShaderDefinitions.source, options: nil)`
4. **Gets shader function references** — `library.makeFunction(name: "vertex_main")`
5. **Creates the pipeline state** — configures a descriptor with shaders + pixel format, then compiles it
6. **Uploads vertex data** — copies `TriangleData.vertices` into a GPU buffer

After this, everything the GPU needs is ready.

### Step 4: Display Link Starts Calling draw(in:)

MetalKit's internal display link (a timer synchronized to the screen refresh rate) starts calling `Renderer.draw(in:)` every frame. See the next section for the per-frame breakdown.

---

## 7. The Shaders Explained

Our shaders live in `ShaderDefinitions.swift` as a string constant. Here's what each part does:

### Metal Shading Language (MSL) Basics

MSL is based on C++14 with GPU-specific extensions. Key differences from Swift:
- Types: `float`, `float2`, `float3`, `float4` (not `Float`, `SIMD3<Float>`, etc.)
- Attributes: `[[position]]`, `[[vertex_id]]`, `[[buffer(0)]]` — metadata for the GPU
- Functions marked `vertex` or `fragment` are entry points the pipeline can call

### The Vertex Shader

```metal
vertex VertexOut vertex_main(
    uint vertexID [[vertex_id]],               // Which vertex am I? (0, 1, or 2)
    constant VertexIn *vertices [[buffer(0)]]  // Pointer to all vertex data
) {
    VertexOut out;
    out.position = float4(vertices[vertexID].position, 1.0);  // 3D → 4D
    out.color = vertices[vertexID].color;                       // Pass through
    return out;
}
```

**What `[[vertex_id]]` means:** Metal automatically provides the index of the current vertex being processed. When we call `drawPrimitives(vertexCount: 3)`, this function runs 3 times with vertexID = 0, 1, 2.

**What `[[buffer(0)]]` means:** This tells Metal "get this data from the buffer bound at index 0." In our Renderer, we bind it with `encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)`.

**Why `float4` for position?** The rasterizer expects positions in 4D **clip space** (`x, y, z, w`). The `w` component controls perspective division. For 2D rendering in NDC, we set `w = 1.0` (no perspective effect).

### The Fragment Shader

```metal
fragment float4 fragment_main(VertexOut in [[stage_in]]) {
    return in.color;
}
```

**What `[[stage_in]]` means:** "Give me the interpolated data from the previous pipeline stage (the rasterizer)." The position and color values have been smoothly blended between the three vertices.

**Why is it so simple?** For our colored triangle, the rasterizer does all the interesting work (interpolation). The fragment shader just passes the interpolated color through. In a real renderer, this is where you'd add:
- Lighting calculations
- Texture sampling
- Shadow mapping
- Post-processing effects

---

## 8. What Happens Each Frame

Every 1/60th of a second (at 60 FPS), `Renderer.draw(in:)` executes this sequence:

```
Frame Start
    │
    ▼
┌─────────────────────────────────────────┐
│ 1. Get render pass descriptor from view  │  ← What to render into, clear color
│    guard let rpd = view.currentRPD       │
└────────────────┬────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────┐
│ 2. Create command buffer                 │  ← Blank "letter" for GPU instructions
│    let cb = commandQueue.makeCommandBuf  │
└────────────────┬────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────┐
│ 3. Create render command encoder         │  ← "Pen" to write commands
│    let enc = cb.makeRenderCommandEnc     │
└────────────────┬────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────┐
│ 4. Encode rendering commands             │
│    enc.setRenderPipelineState(...)       │  ← "Use these shaders"
│    enc.setVertexBuffer(...)              │  ← "Here's the geometry"
│    enc.drawPrimitives(.triangle, 3)     │  ← "Draw it!"
│    enc.endEncoding()                     │  ← "Done writing"
└────────────────┬────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────┐
│ 5. Present and commit                    │
│    cb.present(drawable)                  │  ← "Show result on screen"
│    cb.commit()                           │  ← "Send to GPU now"
└────────────────┬────────────────────────┘
                 │
                 ▼
          GPU processes
          asynchronously
                 │
                 ▼
         Pixels on screen!
```

**Important:** Steps 1-5 run on the **CPU**. They just record instructions. The actual GPU work happens asynchronously after `commit()`. The CPU is free to do other things while the GPU renders.

---

## 9. Memory Layout: Why Bytes Matter

When you send data from Swift (CPU) to Metal (GPU), the GPU reads raw bytes. There's no type system, no struct definition — just bytes at memory addresses. The Swift struct and the Metal struct must have **identical byte layouts**.

### Our Vertex Struct

**Swift side** (`Types.swift`):
```swift
struct Vertex {
    var position: SIMD3<Float>   // 3 floats = 12 bytes, padded to 16 bytes
    var color: SIMD4<Float>      // 4 floats = 16 bytes
}
// Total stride: 32 bytes
```

**Metal side** (`ShaderDefinitions.swift`):
```metal
struct VertexIn {
    float3 position;   // 3 floats = 12 bytes, padded to 16 bytes
    float4 color;      // 4 floats = 16 bytes
};
// Total: 32 bytes
```

### The SIMD3 Padding Gotcha

`SIMD3<Float>` contains 3 floats (12 bytes), but it's **padded to 16 bytes** for alignment. Metal's `float3` has the same behavior. This is crucial — if you used a plain `(Float, Float, Float)` tuple (12 bytes, no padding), the layouts would mismatch and the color data would be read from the wrong position.

```
Byte offset:  0    4    8    12   16   20   24   28   32
             ┌────┬────┬────┬────┬────┬────┬────┬────┐
             │ x  │ y  │ z  │pad │ r  │ g  │ b  │ a  │
             └────┴────┴────┴────┴────┴────┴────┴────┘
             ├── SIMD3<Float> ──┤├── SIMD4<Float> ────┤
             ├──────────── Vertex (32 bytes) ─────────┤
```

### Verifying Layout

Our tests validate this:

```swift
// MetalEngineTests.swift
func testVertexStride() {
    XCTAssertEqual(MemoryLayout<Vertex>.stride, 32)
}
```

If you ever change the Vertex struct, run the tests to make sure the layout still matches the shader.

---

## 10. The SwiftUI-Metal Bridge

SwiftUI doesn't natively support Metal rendering. We bridge the gap using `NSViewRepresentable`, which lets us embed any AppKit view (like `MTKView`) inside a SwiftUI view hierarchy.

### The Pattern

```
SwiftUI World                    AppKit World
─────────────                    ────────────
MetalView                        MTKView
(struct, value type)     ←→      (class, reference type)
                                      │
Coordinator              ←→      Renderer
(class, holds references)        (MTKViewDelegate)
```

### Why a Coordinator?

SwiftUI views are structs — they get recreated frequently. But our Renderer needs to live as long as the window exists. The Coordinator is a class that SwiftUI manages, providing a stable place to hold the Renderer reference.

```swift
// MetalView.swift
class Coordinator {
    var renderer: Renderer?  // Keeps Renderer alive across SwiftUI updates
}
```

### Lifecycle

1. SwiftUI calls `makeCoordinator()` → creates empty Coordinator
2. SwiftUI calls `makeNSView(context:)` → creates MTKView + Renderer, stores in Coordinator
3. MTKView's display link calls `Renderer.draw(in:)` 60+ times/second
4. If SwiftUI state changes, `updateNSView(_:context:)` is called (empty for now)
5. When the window closes, Coordinator and Renderer are deallocated

---

## 11. Experiments to Try

Now that you understand the code, try these modifications to build intuition:

### Experiment 1: Change the Background Color

In `MetalView.swift`, change the `clearColor`:
```swift
mtkView.clearColor = MTLClearColor(red: 0.0, green: 0.0, blue: 0.3, alpha: 1.0)  // Dark blue
```

### Experiment 2: Change Vertex Colors

In `Types.swift`, modify `TriangleData.vertices` colors:
```swift
// Make all vertices white → solid white triangle
color: SIMD4<Float>(1.0, 1.0, 1.0, 1.0)
```

### Experiment 3: Move the Triangle

Change vertex positions in `Types.swift`:
```swift
// Move the entire triangle up
Vertex(position: SIMD3<Float>(0.0, 0.9, 0.0), ...)   // top vertex higher
Vertex(position: SIMD3<Float>(-0.5, 0.0, 0.0), ...)   // bottom vertices higher
Vertex(position: SIMD3<Float>(0.5, 0.0, 0.0), ...)
```

### Experiment 4: Draw a Square (Two Triangles)

A square is two triangles. Add 3 more vertices to `TriangleData.vertices`:
```swift
static let vertices: [Vertex] = [
    // Triangle 1 (top-left half of square)
    Vertex(position: SIMD3<Float>(-0.5,  0.5, 0.0), color: SIMD4<Float>(1, 0, 0, 1)),
    Vertex(position: SIMD3<Float>(-0.5, -0.5, 0.0), color: SIMD4<Float>(0, 1, 0, 1)),
    Vertex(position: SIMD3<Float>( 0.5,  0.5, 0.0), color: SIMD4<Float>(0, 0, 1, 1)),
    // Triangle 2 (bottom-right half of square)
    Vertex(position: SIMD3<Float>( 0.5,  0.5, 0.0), color: SIMD4<Float>(0, 0, 1, 1)),
    Vertex(position: SIMD3<Float>(-0.5, -0.5, 0.0), color: SIMD4<Float>(0, 1, 0, 1)),
    Vertex(position: SIMD3<Float>( 0.5, -0.5, 0.0), color: SIMD4<Float>(1, 1, 0, 1)),
]
```

### Experiment 5: Modify the Fragment Shader

In `ShaderDefinitions.swift`, change the fragment shader to do something interesting:
```metal
fragment float4 fragment_main(VertexOut in [[stage_in]]) {
    // Invert colors
    return float4(1.0 - in.color.r, 1.0 - in.color.g, 1.0 - in.color.b, 1.0);
}
```

---

## 12. Glossary

| Term | Definition |
|------|-----------|
| **Buffer** | A block of GPU-accessible memory for storing data (vertices, uniforms, etc.) |
| **Clear Color** | The background color used to "erase" the screen before drawing each frame |
| **Clip Space** | The 4D coordinate space (`x, y, z, w`) output by the vertex shader |
| **Command Buffer** | A container for GPU commands, created each frame and submitted for execution |
| **Command Queue** | A FIFO queue that schedules command buffers for GPU execution |
| **Drawable** | A texture managed by MetalKit that will be presented to the screen |
| **Fragment** | A potential pixel generated by the rasterizer, with interpolated attributes |
| **Fragment Shader** | GPU program that runs per-fragment to determine final pixel color |
| **Framebuffer** | The texture holding the final rendered image that appears on screen |
| **Metal Shading Language (MSL)** | C++14-based language for writing GPU programs (shaders) |
| **MTKView** | A MetalKit view that manages drawables and provides a display-linked render loop |
| **MTLDevice** | Object representing a GPU; the starting point for creating all Metal objects |
| **NDC** | Normalized Device Coordinates — the -1 to +1 coordinate space for screen output |
| **Pipeline State** | A compiled, immutable object containing shaders and rendering configuration |
| **Rasterizer** | Hardware stage that converts triangles into fragments (pixels) |
| **Render Pass** | One complete rendering operation: clear → draw → store |
| **Vertex** | A point in space with associated attributes (position, color, normal, etc.) |
| **Vertex Shader** | GPU program that runs per-vertex to transform positions and pass data through |
| **Winding Order** | The direction vertices are listed (clockwise vs counter-clockwise), used to determine front/back faces |

---

## 13. Next Steps

This triangle is the foundation. Here's where the engine goes from here, roughly in order:

1. **3D Transforms (Model/View/Projection matrices)** — Move objects in 3D space, add a camera, and handle perspective
2. **Uniform Buffers** — Pass per-frame data (time, camera position) to shaders
3. **Index Buffers** — Efficiently share vertices between triangles
4. **Depth Buffer** — Correctly handle which objects are in front of others
5. **3D Meshes** — Load and render actual 3D models
6. **Textures** — Map images onto geometry
7. **Lighting** — Phong/Blinn-Phong lighting models
8. **Camera Controls** — Mouse/keyboard interaction
9. **Multiple Objects** — Scene graph, render multiple meshes
10. **Advanced Topics** — Shadows, normal mapping, deferred rendering, compute shaders

Each step builds directly on what we've established here. The vertex buffer, pipeline state, and command encoding patterns remain the same — we just add more data and more complex shaders.

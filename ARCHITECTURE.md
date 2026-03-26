# Architecture

## Overview

Metal Engine is a macOS application that renders GPU-accelerated graphics using Apple's Metal API. It uses Swift Package Manager as the build system with SwiftUI for windowing and MetalKit for the rendering surface.

## System Architecture

```
┌─────────────────────────────────────────────────────┐
│                    macOS Window                      │
│  ┌───────────────────────────────────────────────┐  │
│  │              SwiftUI (WindowGroup)             │  │
│  │  ┌─────────────────────────────────────────┐  │  │
│  │  │     ContentView → MetalView             │  │  │
│  │  │  ┌───────────────────────────────────┐  │  │  │
│  │  │  │         MTKView (AppKit)          │  │  │  │
│  │  │  │                                   │  │  │  │
│  │  │  │    Display Link (60/120 Hz)       │  │  │  │
│  │  │  │         calls ↓                   │  │  │  │
│  │  │  │    Renderer.draw(in:)             │  │  │  │
│  │  │  └───────────────────────────────────┘  │  │  │
│  │  └─────────────────────────────────────────┘  │  │
│  └───────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────┘
```

## Data Flow: CPU → GPU → Screen

```
1. App Launch
   MetalEngineApp (@main) → WindowGroup → ContentView → MetalView

2. Initialization (once)
   MetalView.makeNSView() → creates MTKView
                           → creates Renderer(mtkView:)
                              → gets MTLDevice (GPU handle)
                              → creates MTLCommandQueue
                              → compiles shaders from string → MTLLibrary
                              → builds MTLRenderPipelineState
                              → uploads vertices → MTLBuffer

3. Per Frame (60/120 times per second)
   MTKView display link → Renderer.draw(in:)
      → commandQueue.makeCommandBuffer()
      → commandBuffer.makeRenderCommandEncoder(descriptor:)
      → encoder.setRenderPipelineState(pipelineState)
      → encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
      → encoder.drawPrimitives(type: .triangle, ...)
      → encoder.endEncoding()
      → commandBuffer.present(drawable)
      → commandBuffer.commit()
         → GPU executes vertex shader → rasterizer → fragment shader
         → Result appears on screen
```

## File Responsibilities

| File | Role |
|------|------|
| `MetalEngine.swift` | SwiftUI app entry point, window configuration |
| `ContentView.swift` | Root view, hosts MetalView |
| `MetalView.swift` | Bridges SwiftUI ↔ AppKit MTKView via NSViewRepresentable |
| `Renderer.swift` | All Metal setup and per-frame rendering (MTKViewDelegate) |
| `ShaderDefinitions.swift` | MSL shader source as Swift string constant |
| `Types.swift` | Vertex struct (shared CPU/GPU layout), triangle vertex data |

## Key Design Decisions

### Runtime Shader Compilation

SPM executable targets cannot bundle `.metal` resource files (no `Bundle.module`). We store shader source as a Swift string in `ShaderDefinitions.swift` and compile it at runtime via `device.makeLibrary(source:options:)`. This trades build-time error checking for simplicity and zero build system complexity.

### SwiftUI + NSViewRepresentable

We use SwiftUI for window management and wrap MetalKit's `MTKView` using `NSViewRepresentable`. This gives us modern app lifecycle management while keeping full control of the GPU rendering surface. The `Coordinator` pattern holds the `Renderer` reference to prevent deallocation.

### Swift 5 Language Mode

The package uses Swift 5 language mode (`.swiftLanguageMode(.v5)`) despite Swift 6 tools. This avoids strict concurrency complications with the Objective-C `MTKViewDelegate` protocol while keeping the code focused on Metal concepts rather than Swift concurrency.

## Metal Object Lifecycle

```
Created Once (init):          Created Per Frame (draw):
─────────────────────         ────────────────────────
MTLDevice                     MTLCommandBuffer
MTLCommandQueue               MTLRenderCommandEncoder
MTLRenderPipelineState
MTLBuffer (vertex data)
MTLLibrary (compiled shaders)
```

Expensive objects are created once and reused. Lightweight objects (command buffers, encoders) are created fresh each frame.

## GPU Rendering Pipeline

```
Vertex Buffer ──→ Vertex Shader ──→ Rasterizer ──→ Fragment Shader ──→ Framebuffer
  (our data)     (per vertex)     (triangle →     (per pixel)        (screen)
                                   pixels)
```

1. **Vertex Shader** (`vertex_main`): Transforms vertex positions, passes colors through
2. **Rasterizer** (hardware): Converts triangles to pixel fragments, interpolates vertex attributes
3. **Fragment Shader** (`fragment_main`): Determines final pixel color

# Metal Engine

A hands-on learning project for Apple Metal GPU programming, built incrementally from first principles.

## What It Does

Currently renders a colored triangle using the Metal graphics API — the foundational "Hello World" of GPU programming. Each vertex has a different color (red, green, blue), and the GPU automatically blends them across the triangle's surface.

## Prerequisites

- macOS 14 (Sonoma) or later
- Swift 6.0+ (comes with Xcode 16+)
- A Mac with a Metal-capable GPU (all Macs since 2012)

## Build & Run

```bash
# Build
swift build --disable-sandbox

# Run (opens a window with the rendered triangle)
swift run --disable-sandbox MetalEngine

# Run tests
swift test --disable-sandbox
```

> **Note:** The `--disable-sandbox` flag is needed because SPM's sandbox restricts some Metal/AppKit operations.

## Project Structure

```
Sources/MetalEngine/
├── MetalEngine.swift         # App entry point (SwiftUI @main)
├── ContentView.swift         # Main SwiftUI view
├── MetalView.swift           # NSViewRepresentable wrapping MTKView
├── Renderer.swift            # Core Metal rendering logic
├── ShaderDefinitions.swift   # Metal shader source (compiled at runtime)
└── Types.swift               # Vertex struct and triangle data
```

## Learning Resources

- **[DOCS.md](DOCS.md)** — Companion learning guide explaining every concept in the codebase
- **[ARCHITECTURE.md](ARCHITECTURE.md)** — System architecture and data flow
- Every source file is heavily commented for learning purposes

## Tech Stack

- **Swift** — Application language
- **Metal** — Apple's low-level GPU programming API
- **MetalKit** — Helper framework for Metal (MTKView, display link)
- **SwiftUI** — Window management and UI framework
- **Swift Package Manager** — Build system (no Xcode project needed)

## License

MIT License — see [LICENSE](LICENSE)

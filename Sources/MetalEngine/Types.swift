// ============================================================================
// Types.swift
// MetalEngine
//
// Shared data types used by both Swift (CPU side) and Metal shaders (GPU side).
// These types define the structure of vertex data that flows through the
// rendering pipeline.
// ============================================================================

import simd

// MARK: - Vertex

/// Represents a single vertex in our geometry.
///
/// A vertex is a point in space with associated attributes. In our case, each
/// vertex has a position (where it is) and a color (what color it is).
///
/// **IMPORTANT — Memory Layout:**
/// This struct's memory layout MUST match the `VertexIn` struct in our Metal
/// shader code exactly. The GPU reads raw bytes from a buffer, so if the layouts
/// don't match, you'll get garbled rendering or crashes.
///
/// Layout breakdown:
/// - `position`: SIMD3<Float> = 3 floats = 12 bytes, but padded to 16 bytes
///   (SIMD types are aligned to their vector width for GPU performance)
/// - `color`: SIMD4<Float> = 4 floats = 16 bytes
/// - Total stride: 32 bytes per vertex
///
/// You can verify this with: `MemoryLayout<Vertex>.stride` → 32
struct Vertex {

    // -----------------------------------------------------------------------
    // Position in Normalized Device Coordinates (NDC)
    //
    // NDC is the coordinate system that Metal uses for final screen output:
    //   x: -1.0 (left edge) to +1.0 (right edge)
    //   y: -1.0 (bottom edge) to +1.0 (top edge)
    //   z: 0.0 (near plane) to 1.0 (far plane)
    //
    // The center of the screen is (0, 0, 0).
    //
    // For our first triangle, we place vertices directly in NDC so we don't
    // need any transformation matrices yet. In later lessons, we'll use
    // model/view/projection matrices to convert 3D world positions into NDC.
    //
    // We use SIMD3<Float> because it maps directly to Metal's `float3` type
    // and is optimized for GPU operations.
    // -----------------------------------------------------------------------
    var position: SIMD3<Float>

    // -----------------------------------------------------------------------
    // Vertex color in RGBA format
    //
    // Each component ranges from 0.0 to 1.0:
    //   r: red intensity
    //   g: green intensity
    //   b: blue intensity
    //   a: alpha (opacity) — 1.0 = fully opaque, 0.0 = fully transparent
    //
    // When the GPU rasterizes a triangle, it automatically interpolates
    // (blends) the vertex colors across the surface. So if one corner is red
    // and another is blue, the pixels between them will smoothly transition
    // through shades of purple. This is called "barycentric interpolation".
    //
    // SIMD4<Float> maps directly to Metal's `float4` type.
    // -----------------------------------------------------------------------
    var color: SIMD4<Float>
}

// MARK: - Triangle Data

/// Provides the vertex data for our colored triangle.
///
/// The three vertices form a triangle centered roughly in the middle of the
/// screen. Each vertex has a different color (red, green, blue) so the GPU's
/// automatic color interpolation creates a beautiful rainbow gradient across
/// the triangle's surface.
///
///          Red (0, 0.5)
///            /\
///           /  \
///          /    \
///         /  ~~  \      ← Colors blend smoothly across the surface
///        /        \
///       /__________\
///  Green             Blue
/// (-0.5, -0.5)    (0.5, -0.5)
///
enum TriangleData {

    /// The three vertices of our triangle, in counter-clockwise winding order.
    ///
    /// **Winding order** matters in 3D graphics — it determines which side of
    /// a triangle is the "front" face. Metal uses counter-clockwise winding
    /// by default to identify front faces. Back faces can be culled (skipped)
    /// for performance, though we haven't enabled culling yet.
    static let vertices: [Vertex] = [
        // Top vertex — Red
        Vertex(
            position: SIMD3<Float>(0.0, 0.5, 0.0),
            color: SIMD4<Float>(1.0, 0.0, 0.0, 1.0)
        ),
        // Bottom-left vertex — Green
        Vertex(
            position: SIMD3<Float>(-0.5, -0.5, 0.0),
            color: SIMD4<Float>(0.0, 1.0, 0.0, 1.0)
        ),
        // Bottom-right vertex — Blue
        Vertex(
            position: SIMD3<Float>(0.5, -0.5, 0.0),
            color: SIMD4<Float>(0.0, 0.0, 1.0, 1.0)
        )
    ]
}

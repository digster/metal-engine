// ============================================================================
// ShaderDefinitions.swift
// MetalEngine
//
// Contains the Metal Shading Language (MSL) source code as a Swift string.
//
// WHY A STRING?
// Normally, Metal shaders live in `.metal` files that Xcode compiles at build
// time. However, Swift Package Manager (SPM) executable targets cannot bundle
// `.metal` files — there's no resource bundle for executables.
//
// The solution: we store the shader source as a Swift string constant and
// compile it at runtime using `device.makeLibrary(source:options:)`. This is
// an officially supported Metal API and works perfectly for learning/prototyping.
//
// The tradeoff is that shader syntax errors are caught at runtime (app launch)
// instead of at build time. We handle this by printing clear error messages.
// ============================================================================

/// Holds the Metal shader source code that runs on the GPU.
///
/// Metal Shading Language (MSL) is based on C++14 with GPU-specific extensions.
/// It defines two types of functions we use here:
/// - **Vertex functions**: Run once per vertex, transform positions
/// - **Fragment functions**: Run once per pixel fragment, determine colors
enum ShaderDefinitions {

    /// The complete MSL source code for our vertex and fragment shaders.
    ///
    /// This string is compiled at runtime into GPU machine code when the
    /// `Renderer` initializes. See `Renderer.buildRenderPipeline()` for
    /// how this compilation happens.
    static let source: String = """
    // =======================================================================
    // Metal Shading Language (MSL) Shaders
    //
    // These functions execute on the GPU, massively in parallel. The vertex
    // shader runs once for each vertex, and the fragment shader runs once
    // for each pixel (fragment) that the triangle covers on screen.
    // =======================================================================

    #include <metal_stdlib>
    using namespace metal;

    // -----------------------------------------------------------------------
    // VertexIn: Input data structure — matches Swift's `Vertex` struct
    //
    // This struct MUST have the exact same memory layout as the Swift `Vertex`
    // struct. The GPU reads raw bytes from the buffer, so the types and order
    // must match precisely:
    //   - float3 position (16 bytes with padding, matches SIMD3<Float>)
    //   - float4 color    (16 bytes, matches SIMD4<Float>)
    //   - Total: 32 bytes per vertex
    // -----------------------------------------------------------------------
    struct VertexIn {
        float3 position;  // Vertex position in NDC (x, y, z)
        float4 color;     // Vertex color in RGBA
    };

    // -----------------------------------------------------------------------
    // VertexOut: Output from vertex shader → input to fragment shader
    //
    // The vertex shader produces one of these for each vertex. The GPU's
    // rasterizer then interpolates these values across the triangle's surface
    // before passing them to the fragment shader.
    //
    // Special attributes:
    //   [[position]] — Tells the rasterizer "this is the clip-space position".
    //                  The rasterizer uses this to determine which pixels the
    //                  triangle covers. REQUIRED for vertex shader output.
    // -----------------------------------------------------------------------
    struct VertexOut {
        float4 position [[position]];  // Clip-space position (used by rasterizer)
        float4 color;                  // Color to interpolate across the surface
    };

    // -----------------------------------------------------------------------
    // Vertex Shader: vertex_main
    //
    // Called once for EACH vertex in our draw call. For our triangle, this
    // runs 3 times (once per vertex).
    //
    // Parameters (provided automatically by Metal):
    //   - vertexID [[vertex_id]]: The index of the current vertex (0, 1, or 2).
    //     Metal fills this in automatically based on our drawPrimitives() call.
    //   - vertices [[buffer(0)]]: Pointer to our vertex data buffer.
    //     The [[buffer(0)]] attribute means "use the buffer bound at index 0",
    //     which we set in Renderer with: encoder.setVertexBuffer(buffer, offset: 0, index: 0)
    //
    // What it does:
    //   1. Reads the vertex data for the current vertex from the buffer
    //   2. Converts the 3D position to a 4D clip-space position (float4)
    //      — The w component is set to 1.0 (no perspective division needed
    //        since we're already in NDC)
    //   3. Passes the color through unchanged for interpolation
    // -----------------------------------------------------------------------
    vertex VertexOut vertex_main(
        uint vertexID [[vertex_id]],
        constant VertexIn *vertices [[buffer(0)]]
    ) {
        VertexOut out;

        // Convert float3 position to float4 for the rasterizer.
        // The 4th component (w) is 1.0, meaning "this is a position, not a direction"
        // and "no perspective scaling needed" (since we're already in NDC).
        out.position = float4(vertices[vertexID].position, 1.0);

        // Pass the color through — the rasterizer will automatically interpolate
        // it across the triangle's surface using barycentric coordinates.
        out.color = vertices[vertexID].color;

        return out;
    }

    // -----------------------------------------------------------------------
    // Fragment Shader: fragment_main
    //
    // Called once for EACH pixel (fragment) that the triangle covers on screen.
    // For a triangle that fills half the window, this could run millions of times!
    //
    // Parameters:
    //   - in [[stage_in]]: The interpolated VertexOut data for this pixel.
    //     "stage_in" means "data coming from the previous pipeline stage"
    //     (the rasterizer). The position and color values have been smoothly
    //     interpolated between the three vertices based on where this pixel
    //     sits within the triangle.
    //
    // Returns:
    //   A float4 RGBA color value for this pixel. This gets written to the
    //   screen's framebuffer (the image that appears on your display).
    //
    // For now, we simply return the interpolated color. In future lessons,
    // this is where we'll add lighting, textures, shadows, and other effects.
    // -----------------------------------------------------------------------
    fragment float4 fragment_main(VertexOut in [[stage_in]]) {
        return in.color;
    }
    """
}

// ============================================================================
// MetalEngineTests.swift
// MetalEngineTests
//
// Unit tests for the Metal Engine project.
//
// NOTE: GPU rendering is inherently difficult to unit test — you can't easily
// assert "the triangle looks correct" without visual inspection or snapshot
// testing. Instead, we test what we CAN verify:
//   - Data types have the correct memory layout (critical for GPU compatibility)
//   - Vertex data is valid (within expected ranges)
//   - Shader source code is well-formed (contains expected symbols)
//   - Metal device is available on this machine
// ============================================================================

import XCTest
import simd
@testable import MetalEngine

final class MetalEngineTests: XCTestCase {

    // =======================================================================
    // MARK: - Memory Layout Tests
    //
    // These tests verify that our Vertex struct has the expected memory layout.
    // This is CRITICAL because the GPU reads raw bytes from the buffer — if
    // the layout doesn't match what the shader expects, rendering breaks.
    // =======================================================================

    /// Verify Vertex struct stride is 32 bytes.
    ///
    /// Layout:
    ///   - SIMD3<Float>: 12 bytes of data, padded to 16 bytes (SIMD alignment)
    ///   - SIMD4<Float>: 16 bytes
    ///   - Total stride: 32 bytes
    ///
    /// We check `stride` (not `size`) because stride includes padding between
    /// consecutive elements in an array, which is what the GPU uses.
    func testVertexStride() {
        XCTAssertEqual(
            MemoryLayout<Vertex>.stride, 32,
            "Vertex stride must be 32 bytes to match Metal shader's VertexIn struct"
        )
    }

    /// Verify SIMD3<Float> takes 16 bytes (not 12).
    ///
    /// This is a common gotcha: SIMD3 contains 3 floats (12 bytes) but is
    /// padded to 16 bytes for alignment. Metal's float3 has the same behavior.
    func testSIMD3Alignment() {
        XCTAssertEqual(
            MemoryLayout<SIMD3<Float>>.stride, 16,
            "SIMD3<Float> stride should be 16 bytes (12 bytes data + 4 bytes padding)"
        )
    }

    /// Verify SIMD4<Float> takes 16 bytes.
    func testSIMD4Size() {
        XCTAssertEqual(
            MemoryLayout<SIMD4<Float>>.stride, 16,
            "SIMD4<Float> stride should be 16 bytes"
        )
    }

    // =======================================================================
    // MARK: - Vertex Data Validation Tests
    //
    // Verify that our triangle vertex data is within valid ranges.
    // =======================================================================

    /// Verify we have exactly 3 vertices (one triangle).
    func testTriangleVertexCount() {
        XCTAssertEqual(
            TriangleData.vertices.count, 3,
            "A triangle must have exactly 3 vertices"
        )
    }

    /// Verify all vertex positions are within Normalized Device Coordinates.
    ///
    /// NDC range: x and y in [-1, 1], z in [0, 1] (Metal's default depth range).
    /// Vertices outside this range would be clipped (invisible).
    func testVertexPositionsInNDCRange() {
        for (index, vertex) in TriangleData.vertices.enumerated() {
            XCTAssertGreaterThanOrEqual(vertex.position.x, -1.0,
                "Vertex \(index) x position below NDC minimum")
            XCTAssertLessThanOrEqual(vertex.position.x, 1.0,
                "Vertex \(index) x position above NDC maximum")
            XCTAssertGreaterThanOrEqual(vertex.position.y, -1.0,
                "Vertex \(index) y position below NDC minimum")
            XCTAssertLessThanOrEqual(vertex.position.y, 1.0,
                "Vertex \(index) y position above NDC maximum")
            XCTAssertGreaterThanOrEqual(vertex.position.z, 0.0,
                "Vertex \(index) z position below NDC minimum")
            XCTAssertLessThanOrEqual(vertex.position.z, 1.0,
                "Vertex \(index) z position above NDC maximum")
        }
    }

    /// Verify all vertex colors are in valid range [0, 1].
    func testVertexColorsInValidRange() {
        for (index, vertex) in TriangleData.vertices.enumerated() {
            XCTAssertGreaterThanOrEqual(vertex.color.x, 0.0,
                "Vertex \(index) red component below minimum")
            XCTAssertLessThanOrEqual(vertex.color.x, 1.0,
                "Vertex \(index) red component above maximum")
            XCTAssertGreaterThanOrEqual(vertex.color.y, 0.0,
                "Vertex \(index) green component below minimum")
            XCTAssertLessThanOrEqual(vertex.color.y, 1.0,
                "Vertex \(index) green component above maximum")
            XCTAssertGreaterThanOrEqual(vertex.color.z, 0.0,
                "Vertex \(index) blue component below minimum")
            XCTAssertLessThanOrEqual(vertex.color.z, 1.0,
                "Vertex \(index) blue component above maximum")
            XCTAssertGreaterThanOrEqual(vertex.color.w, 0.0,
                "Vertex \(index) alpha component below minimum")
            XCTAssertLessThanOrEqual(vertex.color.w, 1.0,
                "Vertex \(index) alpha component above maximum")
        }
    }

    /// Verify each vertex has a distinct primary color (RGB at corners).
    func testVertexColorsAreDistinct() {
        let colors = TriangleData.vertices.map { $0.color }
        // Check that no two colors are identical
        XCTAssertNotEqual(colors[0], colors[1], "Vertices 0 and 1 should have different colors")
        XCTAssertNotEqual(colors[1], colors[2], "Vertices 1 and 2 should have different colors")
        XCTAssertNotEqual(colors[0], colors[2], "Vertices 0 and 2 should have different colors")
    }

    // =======================================================================
    // MARK: - Shader Source Tests
    //
    // Verify the shader source string contains expected function definitions.
    // This catches typos in function names before runtime.
    // =======================================================================

    /// Verify shader source contains the vertex function.
    func testShaderSourceContainsVertexFunction() {
        XCTAssertTrue(
            ShaderDefinitions.source.contains("vertex VertexOut vertex_main"),
            "Shader source must contain vertex_main function definition"
        )
    }

    /// Verify shader source contains the fragment function.
    func testShaderSourceContainsFragmentFunction() {
        XCTAssertTrue(
            ShaderDefinitions.source.contains("fragment float4 fragment_main"),
            "Shader source must contain fragment_main function definition"
        )
    }

    /// Verify shader source includes Metal standard library.
    func testShaderSourceIncludesMetalStdlib() {
        XCTAssertTrue(
            ShaderDefinitions.source.contains("#include <metal_stdlib>"),
            "Shader source must include metal_stdlib for standard Metal functions"
        )
    }

    /// Verify shader source defines the VertexIn and VertexOut structs.
    func testShaderSourceDefinesStructs() {
        XCTAssertTrue(
            ShaderDefinitions.source.contains("struct VertexIn"),
            "Shader source must define VertexIn struct"
        )
        XCTAssertTrue(
            ShaderDefinitions.source.contains("struct VertexOut"),
            "Shader source must define VertexOut struct"
        )
    }

    // =======================================================================
    // MARK: - Metal Device Availability
    //
    // Verify that Metal is available on this machine.
    // =======================================================================

    /// Verify a Metal device can be created.
    ///
    /// This test will be skipped on machines without Metal support
    /// (e.g., CI runners without a GPU).
    func testMetalDeviceAvailable() throws {
        try XCTSkipIf(
            MTLCreateSystemDefaultDevice() == nil,
            "Metal is not available on this machine (no GPU or running in headless mode)"
        )

        let device = MTLCreateSystemDefaultDevice()!
        // If we get here, Metal is available — log the GPU name for reference
        print("Metal device: \(device.name)")
        XCTAssertFalse(device.name.isEmpty, "Metal device should have a name")
    }

    /// Verify shader source compiles successfully on the Metal device.
    func testShaderCompilation() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw XCTSkip("Metal is not available on this machine")
        }

        // This should not throw — if it does, there's a syntax error in our shaders
        let library = try device.makeLibrary(source: ShaderDefinitions.source, options: nil)

        // Verify we can retrieve both shader functions
        XCTAssertNotNil(
            library.makeFunction(name: "vertex_main"),
            "Should be able to retrieve vertex_main from compiled library"
        )
        XCTAssertNotNil(
            library.makeFunction(name: "fragment_main"),
            "Should be able to retrieve fragment_main from compiled library"
        )
    }
}

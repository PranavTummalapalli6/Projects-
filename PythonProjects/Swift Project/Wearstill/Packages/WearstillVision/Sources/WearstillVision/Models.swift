import Accelerate
import CoreML
import Foundation

/// Loads the five Core ML networks. In the app they are compiled into the bundle; the Mac
/// benchmark compiles the .mlpackage files from the repository.
public final class VisionModels: @unchecked Sendable {
    public static let instanceVersion = "dinov2-small@ed25f3a31f/224"
    public static let semanticsVersion = "marqo-fashionSigLIP@c56244cc94/224/pal8"
    public static let segmenterVersion = "coreml-sam2.1-tiny@39ae0a8a83"

    let samEncoder, samPrompt, samDecoder, instance, semantics: MLModel
    let taxonomy: Taxonomy
    public let computeUnits: MLComputeUnits

    /// Core ML on Intel GPUs returns wrong numbers for these networks, so Macs and simulators use the CPU.
    public static var defaultUnits: MLComputeUnits {
        #if targetEnvironment(simulator) || os(macOS)
        .cpuOnly
        #else
        .all
        #endif
    }

    public init(directory: URL? = nil, computeUnits: MLComputeUnits = VisionModels.defaultUnits) throws {
        self.computeUnits = computeUnits
        func load(_ name: String) throws -> MLModel {
            let c = MLModelConfiguration(); c.computeUnits = computeUnits
            if let directory {
                let folder = directory.deletingLastPathComponent().appendingPathComponent(".model-cache/compiled")
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let cache = folder.appendingPathComponent("\(name).mlmodelc")
                if !FileManager.default.fileExists(atPath: cache.path) {
                    let built = try MLModel.compileModel(at: directory.appendingPathComponent("\(name).mlpackage"))
                    try FileManager.default.moveItem(at: built, to: cache)
                }
                return try MLModel(contentsOf: cache, configuration: c)
            }
            guard let url = Bundle.main.url(forResource: name, withExtension: "mlmodelc") else { throw VisionError.modelMissing(name) }
            return try MLModel(contentsOf: url, configuration: c)
        }
        samEncoder = try load("SAM2_1TinyImageEncoderFLOAT16")
        samPrompt = try load("SAM2_1TinyPromptEncoderFLOAT16")
        samDecoder = try load("SAM2_1TinyMaskDecoderFLOAT16")
        instance = try load("GarmentInstance")
        semantics = try load("GarmentSemantics")
        guard let t = directory?.appendingPathComponent("taxonomy.json") ?? Bundle.main.url(forResource: "taxonomy", withExtension: "json")
        else { throw VisionError.modelMissing("taxonomy") }
        taxonomy = try JSONDecoder().decode(Taxonomy.self, from: Data(contentsOf: t))
    }
}

struct Taxonomy: Codable {
    struct Category: Codable { let slot: String; let name: String; let vector: [Float] }
    let model: String; let logitScale: Float; let categories: [Category]
}

extension MLMultiArray {
    /// Contiguous floats, whatever the stored type or padding (Float16 does not exist in Swift on Intel).
    func floats() throws -> [Float] {
        let n = count, dims = shape.map(\.intValue), st = strides.map(\.intValue)
        guard let last = dims.last, last > 0, st.last == 1 else { return (0..<n).map { self[$0].floatValue } }
        var out = [Float](repeating: 0, count: n)
        let rows = n / last
        try withUnsafeBytes { raw in
            try out.withUnsafeMutableBufferPointer { o in
                for r in 0..<rows {
                    var rest = r, offset = 0
                    for d in stride(from: dims.count - 2, through: 0, by: -1) { offset += rest % dims[d] * st[d]; rest /= dims[d] }
                    switch dataType {
                    case .float32:
                        let s = raw.baseAddress!.assumingMemoryBound(to: Float.self) + offset
                        for i in 0..<last { o[r * last + i] = s[i] }
                    case .float16:
                        var a = vImage_Buffer(data: UnsafeMutableRawPointer(mutating: raw.baseAddress! + offset * 2), height: 1, width: vImagePixelCount(last), rowBytes: last * 2)
                        var b = vImage_Buffer(data: o.baseAddress! + r * last, height: 1, width: vImagePixelCount(last), rowBytes: last * 4)
                        vImageConvert_Planar16FtoPlanarF(&a, &b, 0)
                    default: throw VisionError.modelOutput("number type")
                    }
                }
            }
        }
        return out
    }
}

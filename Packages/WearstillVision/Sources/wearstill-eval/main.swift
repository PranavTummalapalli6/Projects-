import CoreGraphics
import Foundation
import WearstillVision

/// wearstill-eval MODELS OUT photos... — runs the app's own pipeline over photos on this Mac.
let args = CommandLine.arguments
if args.count == 4, args[2] == "--golden" {
    let g = try SelfCheck.measure(VisionModels(directory: URL(fileURLWithPath: args[1])))
    try JSONEncoder().encode(g).write(to: URL(fileURLWithPath: args[3])); print("golden written, mask area", g.maskArea); exit(0)
}
guard args.count > 3 else { print("usage: wearstill-eval MODELS_DIR OUT_DIR photo..."); exit(2) }
let out = URL(fileURLWithPath: args[2]); try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let analyzer = OutfitAnalyzer(models: try VisionModels(directory: URL(fileURLWithPath: args[1])))

struct Record: Codable { var photo: String; var slot: String; var score: Float; var partial: Bool; var descriptor: GarmentDescriptor }
/// Memory in use, the figure iOS judges an app by.
struct Report: Codable { var photo: String; var timings: [String: Double]; var advice: [String]; var error: String? }
var records: [Record] = [], reports: [Report] = []
for style in MannequinStyle.allCases { try ImageFile.encode(Mannequin.style(style).image.cgImage, png: true).write(to: out.appendingPathComponent("mannequin_\(style.rawValue).png")) }
for path in args[3...] {
    let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    do {
        let a = try await analyzer.analyze(ImageFile.load(Data(contentsOf: URL(fileURLWithPath: path))))
        for g in a.garments {
            let d = g.descriptor!
            records.append(Record(photo: name, slot: g.slot.rawValue, score: g.segmentationScore, partial: g.isPartial, descriptor: d))
            print(name, g.slot.rawValue, g.isPartial ? "(partial)" : "", d.color.name, d.categories.map { "\($0.name) \(Int($0.confidence * 100))%" }.joined(separator: ", "))
        }
        try ImageFile.encode(DebugOverlay.draw(a), png: false).write(to: out.appendingPathComponent("\(name)_overlay.jpg"))
        try JSONEncoder().encode(AnalysisArchive(a)).write(to: out.appendingPathComponent("\(name).analysis"))
        let t = Date(), form = FormRenderer.render(a, style: .neutral)
        print("   form", form.isFaithful ? "ok" : "FALLBACK", String(format: "%.2fs", -t.timeIntervalSinceNow), form.notes)
        try ImageFile.encode(form.composite, png: true).write(to: out.appendingPathComponent("\(name)_form.png"))
        reports.append(Report(photo: name, timings: a.timings, advice: a.advice.map(\.rawValue)))
    } catch {
        print(name, "FAILED", error.localizedDescription); reports.append(Report(photo: name, timings: [:], advice: [], error: error.localizedDescription))
    }
}
try JSONEncoder().encode(records).write(to: out.appendingPathComponent("records.json"))
try JSONEncoder().encode(reports).write(to: out.appendingPathComponent("reports.json"))

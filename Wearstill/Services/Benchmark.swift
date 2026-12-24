import CoreML
import Foundation
import WearstillVision

typealias MLUnits = MLComputeUnits

/// Launched with -WearstillBenchmark: runs every photo in Documents/Benchmark and writes
/// Documents/benchmark.json. Development only; used for real-device numbers.
enum Benchmark {
    struct Row: Codable { var photo: String; var timings: [String: Double]; var render: Double; var garments: [String]; var memoryMB: Double; var error: String? }
    struct Report: Codable { var device: String; var system: String; var units: String; var check: SelfCheck; var rows: [Row]; var peakMB: Double }

    static var memoryMB: Double {
        var info = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let ok = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return ok == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }
    static var peakMB: Double {
        var info = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        _ = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return Double(info.ledger_phys_footprint_peak) / 1_048_576
    }

    static func run(_ analyzer: OutfitAnalyzer, check: SelfCheck, units: String) async {
        let docs = URL.documentsDirectory, dir = docs.appending(path: "Benchmark")
        var rows: [Row] = []
        for f in ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []).sorted(by: { $0.path < $1.path }) where f.pathExtension == "jpg" {
            do {
                let a = try await analyzer.analyze(ImageFile.load(Data(contentsOf: f)))
                let t = Date(); _ = await Task.detached { FormRenderer.render(a, style: .neutral) }.value
                rows.append(Row(photo: f.lastPathComponent, timings: a.timings, render: -t.timeIntervalSinceNow, garments: a.garments.map { "\($0.slot.rawValue) \($0.descriptor?.categories.first?.name ?? "")" }, memoryMB: memoryMB))
            } catch { rows.append(Row(photo: f.lastPathComponent, timings: [:], render: 0, garments: [], memoryMB: memoryMB, error: error.localizedDescription)) }
        }
        var sys = utsname(); uname(&sys)
        let machine = withUnsafeBytes(of: &sys.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        let report = Report(device: machine, system: ProcessInfo.processInfo.operatingSystemVersionString, units: units, check: check, rows: rows, peakMB: peakMB)
        try? JSONEncoder().encode(report).write(to: docs.appending(path: "benchmark.json"))
        try? FileManager.default.removeItem(at: dir) // test photos do not stay on the phone
        print("BENCHMARK DONE", rows.count)
    }
}

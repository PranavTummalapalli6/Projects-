import SwiftUI
import WearstillVision

/// Phase 0 development screen: figure choice and engine facts.
struct LabView: View {
    @Environment(Studio.self) private var studio
    var body: some View {
        @Bindable var studio = studio
        Form {
            Section(BrandText.form) {
                Picker("Figure", selection: $studio.style) { ForEach(MannequinStyle.allCases, id: \.self) { Text($0.title) } }.pickerStyle(.segmented)
                Text("Used for new outfits. Saved ones stay as they were.").font(.footnote).foregroundStyle(Brand.secondaryText)
            }
            Section("Vision engine") {
                switch studio.engine {
                case .loading: LabeledContent("Status", value: "Loading")
                case .failed(let m): Text(m).foregroundStyle(Brand.warning)
                case .ready:
                    LabeledContent("Runs on", value: studio.units)
                    if let c = studio.check {
                        LabeledContent("Accuracy check", value: c.passed ? "Passed" : "Failed")
                        LabeledContent("Agreement", value: String(format: "%.4f / %.4f", c.instance, c.semantics))
                    }
                }
                LabeledContent("Memory", value: "\(Int(Benchmark.memoryMB)) MB")
            }
            if !studio.lastTimings.isEmpty {
                Section("Last photo") { ForEach(studio.lastTimings.sorted { $0.value > $1.value }, id: \.key) { LabeledContent($0.key.capitalized, value: String(format: "%.2f s", $0.value)) } }
            }
            Section("Recognition") { LabeledContent("Thresholds", value: "Provisional"); LabeledContent("Pieces", value: "\(studio.wardrobe.garments.count)"); LabeledContent("Outfits", value: "\(studio.wardrobe.outfits.count)") }
        }
        .scrollContentBackground(.hidden).background(Brand.background).navigationTitle("Test lab").navigationBarTitleDisplayMode(.inline)
    }
}

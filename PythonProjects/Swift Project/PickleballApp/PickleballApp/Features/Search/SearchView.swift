import MapKit
import Observation
import PickleCore
import SwiftUI

/// Search only ever lists courts. A place name ("Fairfax", "20171", "Reston") is turned into an area with Apple's
/// geocoder and the courts inside it are listed; the place itself, and other businesses, are never shown.
@Observable
@MainActor
final class SearchViewModel {
    struct Area {
        var title: String
        var region: MKCoordinateRegion
        var courts: [Facility]
    }

    var query = "" { didSet { queryChanged() } }
    /// Courts whose name, ZIP or city matches the text.
    private(set) var facilities: [Facility] = []
    /// Courts in and around the place the text names.
    private(set) var area: Area?
    private(set) var searching = false

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private let env: AppEnvironment

    init(env: AppEnvironment) { self.env = env }

    private func queryChanged() {
        let q = query.trimmingCharacters(in: .whitespaces)
        task?.cancel()
        guard q.count >= 2 else { facilities = []; area = nil; return }
        task = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            searching = true
            defer { searching = false }
            let near = env.location.isAuthorized ? env.location.lastFix?.point : nil
            async let named = (try? await env.facilityService.search(q, near: near)) ?? []
            async let place = env.config.isUITesting ? nil : areaCourts(for: q, near: near)
            let (n, a) = await (named, place)
            guard !Task.isCancelled else { return }
            facilities = n
            if var a {
                let shown = Set(n.map(\.id))
                a.courts.removeAll { shown.contains($0.id) }
                area = a.courts.isEmpty ? nil : a
            } else {
                area = nil
            }
            env.log("map_search", props: ["name_hits": .int(n.count), "area_hits": .int(area?.courts.count ?? 0)])
        }
    }

    private func areaCourts(for q: String, near: GeoPoint?) async -> Area? {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = q
        request.resultTypes = .address          // cities, counties, ZIPs, streets: never businesses
        let bias = near ?? GeoPoint(latitude: 38.95, longitude: -77.4)
        request.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: bias.latitude, longitude: bias.longitude),
                                            latitudinalMeters: 150_000, longitudinalMeters: 150_000)
        guard let response = try? await MKLocalSearch(request: request).start(), let first = response.mapItems.first else { return nil }
        var region = response.boundingRegion
        // A small town still gets a useful radius (~8 km); a whole state doesn't flood the list.
        region.span.latitudeDelta = min(max(region.span.latitudeDelta, 0.15), 0.6)
        region.span.longitudeDelta = min(max(region.span.longitudeDelta, 0.15), 0.6)
        let center = GeoPoint(latitude: region.center.latitude, longitude: region.center.longitude)
        let box = GeoBoundingBox(center: center, latitudeDelta: region.span.latitudeDelta, longitudeDelta: region.span.longitudeDelta)
        guard let courts = try? await env.facilityService.courts(inArea: box, center: center) else { return nil }
        return Area(title: first.name ?? q, region: region, courts: courts)
    }
}

/// Search by facility name, park, city or ZIP. Works without location permission.
struct SearchView: View {
    let onSelectFacility: (Facility) -> Void
    let onSelectRegion: (MKCoordinateRegion) -> Void

    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var vm: SearchViewModel?

    var body: some View {
        NavigationStack {
            List {
                if let vm {
                    if !vm.facilities.isEmpty {
                        Section("Courts matching \"\(vm.query)\"") {
                            ForEach(vm.facilities) { f in courtRow(f) }
                        }
                    }
                    if let area = vm.area {
                        Section {
                            ForEach(area.courts) { f in courtRow(f) }
                        } header: {
                            HStack {
                                Text("Courts in and around \(area.title)")
                                Spacer()
                                Button("Show on map") {
                                    onSelectRegion(area.region)
                                    dismiss()
                                }
                                .font(.footnote.weight(.semibold))
                                .textCase(nil)
                            }
                        }
                    }
                    if vm.query.count >= 2 && vm.facilities.isEmpty && vm.area == nil && !vm.searching {
                        ContentUnavailableView.search(text: vm.query)
                    }
                    if vm.query.isEmpty {
                        Text("Search a court, park, city or ZIP code.").foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: Binding(get: { vm?.query ?? "" }, set: { vm?.query = $0 }),
                        placement: .navigationBarDrawer(displayMode: .always), prompt: "Court, park, city or ZIP")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .onAppear { if vm == nil { vm = SearchViewModel(env: env) } }
    }

    private func courtRow(_ f: Facility) -> some View {
        Button {
            onSelectFacility(f)
            dismiss()
        } label: {
            Label {
                VStack(alignment: .leading) {
                    Text(f.name).foregroundStyle(.primary)
                    if let line = f.localityLine { Text(line).font(.footnote).foregroundStyle(.secondary) }
                }
            } icon: { Image(systemName: "figure.pickleball").foregroundStyle(Theme.accent) }
        }
    }
}

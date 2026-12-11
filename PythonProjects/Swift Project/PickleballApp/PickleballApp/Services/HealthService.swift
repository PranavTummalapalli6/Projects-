import Foundation
import HealthKit

struct GameHealthStats: Sendable {
    var activeCalories: Double?
    var averageHeartRate: Double?
    var source: String     // "Apple Watch workout" or "Apple Health"
}

/// Apple Health: reads pickleball workouts (typically recorded on Apple Watch) and heart rate / active energy
/// during a logged game, and can save the game as a Pickleball workout. Health data stays on the device.
@MainActor
final class HealthService {
    private let store = HKHealthStore()
    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestAccess() async -> Bool {
        guard isAvailable else { return false }
        let read: Set<HKObjectType> = [HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.heartRate)]
        let share: Set<HKSampleType> = [HKObjectType.workoutType()]
        do {
            try await store.requestAuthorization(toShare: share, read: read)
            return true
        } catch {
            return false
        }
    }

    func stats(start: Date, end: Date) async -> GameHealthStats? {
        guard isAvailable else { return nil }
        let window = HKQuery.predicateForSamples(withStart: start.addingTimeInterval(-600), end: end.addingTimeInterval(600))
        let workouts = await samples(type: HKObjectType.workoutType(), predicate: window) as? [HKWorkout] ?? []
        let workout = workouts.first { $0.workoutActivityType == .pickleball }
        let range = HKQuery.predicateForSamples(withStart: workout?.startDate ?? start, end: workout?.endDate ?? end)
        let energy = await statistic(.activeEnergyBurned, options: .cumulativeSum, predicate: range)?.sumQuantity()?.doubleValue(for: .kilocalorie())
        let hr = await statistic(.heartRate, options: .discreteAverage, predicate: range)?.averageQuantity()?
            .doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        if energy == nil && hr == nil { return nil }
        return GameHealthStats(activeCalories: energy, averageHeartRate: hr, source: workout != nil ? "Apple Watch workout" : "Apple Health")
    }

    func saveWorkout(start: Date, end: Date, outdoor: Bool) async {
        guard isAvailable, store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else { return }
        let config = HKWorkoutConfiguration()
        config.activityType = .pickleball
        config.locationType = outdoor ? .outdoor : .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: .local())
        do {
            try await builder.beginCollection(at: start)
            try await builder.endCollection(at: end)
            _ = try await builder.finishWorkout()
        } catch {
            // Saving is best-effort; the game is already logged in Dinksy.
        }
    }

    private func samples(type: HKSampleType, predicate: NSPredicate) async -> [HKSample] {
        await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: predicate, limit: 10,
                                  sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, s, _ in
                cont.resume(returning: s ?? [])
            }
            store.execute(q)
        }
    }

    private func statistic(_ id: HKQuantityTypeIdentifier, options: HKStatisticsOptions, predicate: NSPredicate) async -> HKStatistics? {
        await withCheckedContinuation { cont in
            let q = HKStatisticsQuery(quantityType: HKQuantityType(id), quantitySamplePredicate: predicate, options: options) { _, s, _ in
                cont.resume(returning: s)
            }
            store.execute(q)
        }
    }
}

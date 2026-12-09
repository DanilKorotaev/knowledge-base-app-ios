import Foundation
import HealthKit

protocol HealthKitBGObserverRegistering: AnyObject {
    func startObserving(
        sampleTypes: [HKSampleType],
        onUpdates: @escaping (@escaping () -> Void) -> Void
    ) async throws

    func stopObserving() async
}

/// Enables HealthKit background delivery and registers `HKObserverQuery` per type.
final class HealthKitBackgroundObserverRegistrar:
    HealthKitBGObserverRegistering {
    private let store: HKBackgroundCapableHealthStore
    private var observerQueries: [HKObserverQuery] = []
    private var registeredSampleTypes: [HKSampleType] = []

    init(store: HKBackgroundCapableHealthStore = HealthStoreAdapter.shared) {
        self.store = store
    }

    func startObserving(
        sampleTypes: [HKSampleType],
        onUpdates: @escaping (@escaping () -> Void) -> Void
    ) async throws {
        guard observerQueries.isEmpty else { return }

        for type in sampleTypes {
            try await store.enableBackgroundDelivery(
                for: type,
                frequency: .hourly
            )
        }
        for type in sampleTypes {
            let query = HKObserverQuery(
                sampleType: type,
                predicate: nil
            ) { _, completionHandler, error in
                if error != nil {
                    completionHandler()
                    return
                }
                onUpdates {
                    completionHandler()
                }
            }
            store.execute(query: query)
            observerQueries.append(query)
        }
        registeredSampleTypes = sampleTypes
    }

    func stopObserving() async {
        for query in observerQueries {
            store.stop(query: query)
        }
        observerQueries.removeAll()
        for type in registeredSampleTypes {
            try? await store.disableBackgroundDelivery(for: type)
        }
        registeredSampleTypes.removeAll()
    }
}

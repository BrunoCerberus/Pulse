import EntropyCore
import Foundation

extension ServiceLocator {
    /**
     * Retrieves a required service, trapping with a descriptive message when the
     * service is missing.
     *
     * Use for services every consumer depends on: a missing registration is a
     * composition bug that should fail fast at launch, not a runtime condition.
     * `try?`-style optionality remains correct for genuinely optional services
     * (analytics, etc.).
     */
    func require<T>(_ serviceType: T.Type) -> T {
        do {
            return try retrieve(serviceType)
        } catch {
            fatalError("Missing required service \(serviceType) in ServiceLocator: \(error)")
        }
    }
}

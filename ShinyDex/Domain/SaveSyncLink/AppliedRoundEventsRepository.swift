import Foundation

protocol AppliedRoundEventsRepository {
    func get() -> AppliedRoundEvents
    func save(_ events: AppliedRoundEvents)
}

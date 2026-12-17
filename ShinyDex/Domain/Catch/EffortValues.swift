import Foundation

struct EffortValues: Equatable {
	static let maximumPerStat = 255
	static let maximumUsefulPerStat = 252
	static let maximumTotal = 510
	static let perStatPoint = 4

	fileprivate(set) var values: [Int]

	init() {
		values = Array(repeating: 0, count: Stat.allCases.count)
	}

	init(values: [Int]) {
		self.init()
		guard values.count == self.values.count else { return }
		self.values = EffortValues.clamped(values)
	}

	init(encoded: String?) {
		self.init()
		guard let parts = encoded?.split(separator: ",").map({ Int($0) }), parts.count == values.count, !parts.contains(nil) else { return }
		for (index, value) in parts.enumerated() {
			values[index] = value!
		}
		values = EffortValues.clamped(values)
	}

	var encoded: String {
		return values.map(String.init).joined(separator: ",")
	}

	var total: Int {
		return values.reduce(0, +)
	}

	var remaining: Int {
		return EffortValues.maximumTotal - total
	}

	var isEmpty: Bool {
		return total == 0
	}

	subscript(stat: Stat) -> Int {
		return values[stat.rawValue]
	}

	var wasted: Int {
		let overCap = values.map(EffortValues.countOverCap).reduce(0, +)
		guard overCap > 0 else { return 0 }
		let earnedStatPoints = values.map { min($0, EffortValues.maximumUsefulPerStat) / EffortValues.perStatPoint }.reduce(0, +)
		let couldEarnMoreNow = earnedStatPoints < total / EffortValues.perStatPoint
		let blocksFullTraining = (EffortValues.maximumTotal - overCap) / EffortValues.perStatPoint < EffortValues.maximumTotal / EffortValues.perStatPoint
		return couldEarnMoreNow || blocksFullTraining ? overCap : 0
	}

	func countWasted(in stat: Stat) -> Int {
		return wasted > 0 ? EffortValues.countOverCap(of: self[stat]) : 0
	}

	fileprivate static func countOverCap(of value: Int) -> Int {
		return max(value - maximumUsefulPerStat, 0)
	}

	func adding(_ amount: Int, to stat: Stat) -> EffortValues {
		var copy = self
		let current = values[stat.rawValue]
		let ceiling = min(EffortValues.maximumPerStat, current + remaining)
		copy.values[stat.rawValue] = min(max(current + amount, 0), ceiling)
		return copy
	}

	func adding(_ gain: EffortValues) -> EffortValues {
		return Stat.allCases.reduce(self) { evs, stat in evs.adding(gain[stat], to: stat) }
	}

	func setting(_ value: Int, for stat: Stat) -> EffortValues {
		return adding(value - values[stat.rawValue], to: stat)
	}

	var summary: String {
		let trained = Stat.allCases.filter { values[$0.rawValue] > 0 }.sorted { values[$0.rawValue] > values[$1.rawValue] }
		return trained.isEmpty ? "Not trained" : trained.map { "\(values[$0.rawValue]) \($0.shortName)" }.joined(separator: " / ")
	}

	fileprivate static func clamped(_ values: [Int]) -> [Int] {
		var result = values.map { min(max($0, 0), maximumPerStat) }
		var excess = result.reduce(0, +) - maximumTotal
		for index in result.indices.reversed() where excess > 0 {
			let cut = min(result[index], excess)
			result[index] -= cut
			excess -= cut
		}
		return result
	}
}

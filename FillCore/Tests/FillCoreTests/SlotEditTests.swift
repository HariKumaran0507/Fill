import FillCore
import Foundation
import Testing

struct SlotEditTests {
    private func edits(_ slot: Int, _ logs: [LogEntry], _ target: Target = Fix.target()) -> [LogEdit] {
        HydrationEngine.edits(tappingSlot: slot, logs: logs, target: target)
    }

    private func log(_ hour: Int, _ bottles: Double = 1) -> LogEntry {
        Fix.log(Fix.june(15, hour), bottles)
    }

    private func near(_ lhs: Double, _ rhs: Double) -> Bool {
        abs(lhs - rhs) < 0.0001
    }

    private func same(_ edit: LogEdit, _ other: LogEdit) -> Bool {
        switch (edit, other) {
        case let (.add(bottles, ounces), .add(wantBottles, wantOunces)):
            return near(bottles, wantBottles) && near(ounces, wantOunces)
        case let (.resize(id, bottles, ounces), .resize(wantID, wantBottles, wantOunces)):
            return id == wantID && near(bottles, wantBottles) && near(ounces, wantOunces)
        case let (.delete(id), .delete(wantID)):
            return id == wantID
        default:
            return false
        }
    }

    private func check(_ result: [LogEdit], _ expected: [LogEdit]) {
        let matches = result.count == expected.count && zip(result, expected).allSatisfy { same($0, $1) }
        #expect(matches, "got \(result), expected \(expected)")
    }

    @Test func emptySlotFillsUpToIt() {
        check(edits(1, []), [.add(bottles: 1, ounces: 24)])
        check(edits(3, []), [.add(bottles: 3, ounces: 72)])
    }

    @Test func lastFilledSlotGoesDownOne() {
        let logs = [log(8), log(9)]
        check(edits(2, logs), logs.suffix(1).map { LogEdit.delete(id: $0.id) })
    }

    @Test func onlyBottleIsRemoved() {
        let only = log(8)
        check(edits(1, [only]), [.delete(id: only.id)])
    }

    @Test func doubleLogIsResizedNotDeleted() {
        let double = log(8, 2)
        check(edits(2, [double]), [.resize(id: double.id, bottles: 1, ounces: 24)])
    }

    @Test func lowerSlotTrimsNewestFirst() {
        let oldest = log(8)
        let middle = log(9)
        let newest = log(10)
        check(edits(1, [oldest, middle, newest]), [.delete(id: newest.id), .delete(id: middle.id)])
    }

    @Test func trimDeletesThenResizes() {
        let double = log(8, 2)
        let single = log(9)
        check(
            edits(1, [double, single]),
            [.delete(id: single.id), .resize(id: double.id, bottles: 1, ounces: 24)]
        )
    }

    @Test func orderComesFromTimestampsNotInput() {
        let oldest = log(8)
        let newest = log(12)
        check(edits(2, [newest, oldest]), [.delete(id: newest.id)])
    }

    @Test func oddAmountAddsOnlyTheDifference() {
        check(edits(3, [log(8, 2.4)]), [.add(bottles: 0.6, ounces: 14.4)])
    }

    @Test func toleranceTreatsNearValueAsEqual() {
        let almost = log(8, 1.995)
        check(edits(2, [almost]), [.resize(id: almost.id, bottles: 1, ounces: 24)])
    }

    @Test func resizeScalesBottlesWithOunces() {
        // 48 oz logged as 2 bottles, now 32 oz bottles: L = 1.5, reduce to 1 removes 16 oz.
        let double = log(8, 2)
        check(
            edits(1, [double], Fix.target(3.5, bottle: 32)),
            [.resize(id: double.id, bottles: 2.0 * 32.0 / 48.0, ounces: 32)]
        )
    }

    @Test func halfSlotFillsToTarget() {
        check(edits(5, []), [.add(bottles: 4.5, ounces: 108)])
    }

    @Test func filledHalfSlotGoesDownToFour() {
        let half = log(12, 0.5)
        let logs = [log(8), log(9), log(10), log(11), half]
        check(edits(5, logs), [.delete(id: half.id)])
    }

    @Test func overTargetLastSlotTrimsToTarget() {
        let logs = [log(8), log(9), log(10), log(11), log(12), log(13)]
        let expected: [LogEdit] = logs.suffix(1).map { LogEdit.delete(id: $0.id) }
            + logs.dropLast().suffix(1).map { LogEdit.resize(id: $0.id, bottles: 0.5, ounces: 12) }
        check(edits(5, logs), expected)
    }

    // These also pass against the stub.
    @Test func outOfRangeSlotDoesNothing() {
        let logs = [log(8)]
        #expect(edits(0, logs).isEmpty)
        #expect(edits(-1, logs).isEmpty)
        #expect(edits(6, logs).isEmpty)
    }
}

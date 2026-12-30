import Testing
@testable import Fill

@Test func storeErrorsAreDistinct() {
    #expect(StoreError.saveFailed != StoreError.unavailable)
}

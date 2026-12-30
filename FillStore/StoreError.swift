enum StoreError: Error, Equatable {
    case unavailable
    case saveFailed
    case invalid(field: String, reason: String)
}

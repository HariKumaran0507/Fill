enum StoreError: Error, Equatable {
    case unavailable
    /// The text is a short code for the error screen.
    case cannotOpen(String)
    case saveFailed
    case invalid(field: String, reason: String)
}

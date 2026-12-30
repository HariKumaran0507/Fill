import Foundation

public enum Units {
    private static let kilogramsPerPound = 0.45359237
    /// US fluid ounce.
    private static let millilitersPerOunce = 29.5735295625

    public static func kilograms(fromPounds pounds: Double) -> Double {
        pounds * kilogramsPerPound
    }

    public static func pounds(fromKilograms kilograms: Double) -> Double {
        kilograms / kilogramsPerPound
    }

    public static func milliliters(fromOunces ounces: Double) -> Double {
        ounces * millilitersPerOunce
    }

    public static func ounces(fromMilliliters milliliters: Double) -> Double {
        milliliters / millilitersPerOunce
    }
}

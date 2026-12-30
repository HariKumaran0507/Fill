import FillCore
import Testing

@Suite struct UnitsTests {
    @Test func knownValues() {
        #expect(abs(Units.kilograms(fromPounds: 180) - 81.6466266) < 1e-9)
        #expect(abs(Units.pounds(fromKilograms: 0.45359237) - 1) < 1e-9)
        #expect(abs(Units.milliliters(fromOunces: 24) - 709.7647095) < 1e-9)
        #expect(abs(Units.ounces(fromMilliliters: 29.5735295625) - 1) < 1e-9)
    }

    @Test(arguments: [0.0, 1, 24, 80, 180, 400])
    func roundTrips(value: Double) {
        #expect(abs(Units.pounds(fromKilograms: Units.kilograms(fromPounds: value)) - value) < 1e-9)
        #expect(abs(Units.ounces(fromMilliliters: Units.milliliters(fromOunces: value)) - value) < 1e-9)
    }
}

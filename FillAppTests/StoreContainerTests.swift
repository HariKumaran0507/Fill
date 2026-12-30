import Foundation
import SwiftData
import Testing
@testable import Fill

@MainActor
struct StoreContainerTests {
    private func profileData(_ entitlements: String) -> Data {
        var data = Data([0x30, 0x82, 0x00, 0xFF])
        data.append(Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict><key>Entitlements</key><dict>\(entitlements)</dict></dict></plist>
        """.utf8))
        data.append(Data([0x00, 0xFE, 0x31]))
        return data
    }

    @Test func readsAppGroupsFromProvisioningProfile() {
        let data = profileData("""
        <key>com.apple.security.application-groups</key>
        <array><string>group.one.TEAM</string><string>group.two</string></array>
        """)
        #expect(StoreContainer.applicationGroups(inProvisioningProfile: data) == ["group.one.TEAM", "group.two"])
    }

    @Test func returnsNoGroupsForUnusableData() {
        #expect(StoreContainer.applicationGroups(inProvisioningProfile: Data()).isEmpty)
        #expect(StoreContainer.applicationGroups(inProvisioningProfile: Data("<?xml broken".utf8)).isEmpty)
        #expect(StoreContainer.applicationGroups(inProvisioningProfile: Data("<?xml </plist>".utf8)).isEmpty)
        #expect(StoreContainer.applicationGroups(inProvisioningProfile: profileData("")).isEmpty)
    }

    @Test func opensAnEmptyInMemoryStore() throws {
        let container = try StoreContainer.make(inMemory: true)
        let reader = ModelContext(container)
        #expect(try reader.fetchCount(FetchDescriptor<DrinkLog>()) == 0)
    }
}

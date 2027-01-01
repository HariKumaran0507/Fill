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

    @Test func readsTheTeamFromProvisioningProfile() {
        let data = Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict><key>ApplicationIdentifierPrefix</key>
        <array><string>TEAM123</string></array></dict></plist>
        """.utf8)
        #expect(StoreContainer.teamPrefix(inProvisioningProfile: data) == "TEAM123")
        #expect(StoreContainer.teamPrefix(inProvisioningProfile: Data()) == nil)
    }

    @Test func returnsNoGroupsForUnusableData() {
        #expect(StoreContainer.applicationGroups(inProvisioningProfile: Data()).isEmpty)
        #expect(StoreContainer.applicationGroups(inProvisioningProfile: Data("<?xml broken".utf8)).isEmpty)
        #expect(StoreContainer.applicationGroups(inProvisioningProfile: Data("<?xml </plist>".utf8)).isEmpty)
        #expect(StoreContainer.applicationGroups(inProvisioningProfile: profileData("")).isEmpty)
    }

    private func temporaryFolder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func logOne(in folder: URL) throws {
        let store = HydrationStore(container: try StoreContainer.make(in: folder))
        try store.save(ProfileDraft())
        _ = try store.log(.full, source: .app)
    }

    private func drinkCount(in folder: URL) throws -> Int {
        try ModelContext(StoreContainer.make(in: folder)).fetchCount(FetchDescriptor<DrinkLog>())
    }

    @Test func withoutASharedFolderTheAppKeepsItsOwnData() throws {
        let own = try temporaryFolder().appending(path: "New/Folder")
        let folder = try StoreContainer.folder(shared: nil, own: own, isExtension: false)
        #expect(folder == own)
        try logOne(in: folder)
        #expect(try drinkCount(in: folder) == 1)
    }

    @Test func anExtensionNeverGetsItsOwnStore() throws {
        let own = try temporaryFolder()
        #expect(throws: StoreError.cannotOpen("no shared folder")) {
            try StoreContainer.folder(shared: nil, own: own, isExtension: true)
        }
    }

    @Test func historyMovesToANewSharedFolderOnce() throws {
        let own = try temporaryFolder()
        let shared = try temporaryFolder()
        try logOne(in: own)
        // Left by a copy that was cut short.
        try Data("partial".utf8).write(to: shared.appending(path: "Fill.store-wal"))
        #expect(try StoreContainer.folder(shared: shared, own: own, isExtension: false) == shared)
        #expect(try drinkCount(in: shared) == 1)
        #expect(try drinkCount(in: own) == 1)

        try logOne(in: own)
        _ = try StoreContainer.folder(shared: shared, own: own, isExtension: false)
        #expect(try drinkCount(in: shared) == 1)
    }

    @Test func opensAnEmptyInMemoryStore() throws {
        let container = try StoreContainer.make(inMemory: true)
        let reader = ModelContext(container)
        #expect(try reader.fetchCount(FetchDescriptor<DrinkLog>()) == 0)
    }
}

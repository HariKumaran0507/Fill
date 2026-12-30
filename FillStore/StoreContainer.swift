import Foundation
import SwiftData

enum StoreContainer {
    static func make(inMemory: Bool) throws -> ModelContainer {
        let schema = Schema(versionedSchema: FillSchemaV1.self)
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(
                schema: schema, isStoredInMemoryOnly: true, groupContainer: .none, cloudKitDatabase: .none
            )
        } else {
            guard let folder = groupDirectory() else { throw StoreError.unavailable }
            configuration = ModelConfiguration(
                schema: schema, url: folder.appending(path: "Fill.store"), cloudKitDatabase: .none
            )
        }
        do {
            return try ModelContainer(
                for: schema, migrationPlan: FillMigrationPlan.self, configurations: configuration
            )
        } catch {
            throw StoreError.unavailable
        }
    }

    /// The App Group entitlements listed in an `embedded.mobileprovision` file.
    static func applicationGroups(inProvisioningProfile data: Data) -> [String] {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex)
        else { return [] }
        let xml = data.subdata(in: start.lowerBound..<end.upperBound)
        let plist = (try? PropertyListSerialization.propertyList(from: xml, format: nil)) as? [String: Any]
        let entitlements = plist?["Entitlements"] as? [String: Any]
        return entitlements?["com.apple.security.application-groups"] as? [String] ?? []
    }

    private static func groupDirectory() -> URL? {
        let configured = Bundle.main.object(forInfoDictionaryKey: "FillAppGroupID") as? String
        if let configured, let folder = container(configured) { return folder }
        // Sideloading tools rename the group; the provisioning profile has the real name.
        var bundles = [Bundle.main.bundleURL]
        if Bundle.main.bundleURL.pathExtension == "appex" {
            // Fill.app/PlugIns/Widgets.appex
            bundles.append(Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent())
        }
        for bundle in bundles {
            guard let data = try? Data(contentsOf: bundle.appending(path: "embedded.mobileprovision")) else {
                continue
            }
            for group in applicationGroups(inProvisioningProfile: data) {
                if let folder = container(group) { return folder }
            }
        }
        return nil
    }

    private static func container(_ group: String) -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
    }
}

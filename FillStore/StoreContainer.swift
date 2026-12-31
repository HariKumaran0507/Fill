import Foundation
import SwiftData

enum StoreContainer {
    private static let fileName = "Fill.store"

    /// False when the install has no App Group, as with some sideloading tools. Widgets then cannot read the data.
    static let isShared = groupDirectory() != nil

    static func make(inMemory: Bool) throws -> ModelContainer {
        if inMemory {
            let schema = Schema(versionedSchema: FillSchemaV1.self)
            return try open(ModelConfiguration(
                schema: schema, isStoredInMemoryOnly: true, groupContainer: .none, cloudKitDatabase: .none
            ))
        }
        return try make(in: folder(
            shared: groupDirectory(),
            own: .applicationSupportDirectory,
            isExtension: Bundle.main.bundleURL.pathExtension == "appex"
        ))
    }

    static func make(in folder: URL) throws -> ModelContainer {
        let schema = Schema(versionedSchema: FillSchemaV1.self)
        return try open(ModelConfiguration(
            schema: schema, url: folder.appending(path: fileName), cloudKitDatabase: .none
        ))
    }

    /// The shared folder, or the app's own when there is none. An extension never gets its own: it would show
    /// an empty store as if it were the user's data.
    // shortcut: drinks logged in the own folder after the shared store exists are not merged. That needs an
    // install that loses the App Group and later regains it.
    static func folder(shared: URL?, own: URL, isExtension: Bool) throws -> URL {
        guard let shared else {
            if isExtension { throw StoreError.cannotOpen("no shared folder") }
            do {
                try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
            } catch {
                throw StoreError.cannotOpen(code(error))
            }
            return own
        }
        if !isExtension {
            do {
                try copyStore(from: own, to: shared)
            } catch {
                throw StoreError.cannotOpen(code(error))
            }
        }
        return shared
    }

    /// Brings history along when an install gains the App Group. The original stays where it was.
    private static func copyStore(from own: URL, to shared: URL) throws {
        let files = FileManager.default
        func exists(_ url: URL) -> Bool { files.fileExists(atPath: url.path(percentEncoded: false)) }
        guard exists(own.appending(path: fileName)), !exists(shared.appending(path: fileName)) else { return }
        // The main file goes last: until it exists, the copy counts as not done and starts again.
        for name in [fileName + "-wal", fileName + "-shm", fileName] {
            let target = shared.appending(path: name)
            if exists(target) { try files.removeItem(at: target) }
            let source = own.appending(path: name)
            if exists(source) { try files.copyItem(at: source, to: target) }
        }
    }

    private static func open(_ configuration: ModelConfiguration) throws -> ModelContainer {
        do {
            return try ModelContainer(
                for: Schema(versionedSchema: FillSchemaV1.self),
                migrationPlan: FillMigrationPlan.self,
                configurations: configuration
            )
        } catch {
            throw StoreError.cannotOpen(code(error))
        }
    }

    private static func code(_ error: any Error) -> String {
        let details = error as NSError
        return "\(details.domain) \(details.code)"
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

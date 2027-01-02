import Foundation
import Testing
@testable import CiRCLES

struct CircleToolsTests {
    @Test func waitsForProfileToDismissBeforeOpeningATool() {
        let tools = CircleTools()
        let unifier = Unifier()
        unifier.isMyComiketPresenting = true

        tools.open(.cuts, closing: unifier)

        #expect(!unifier.isMyComiketPresenting)
        #expect(tools.activeTool == nil)
        tools.handleMyComiketDismissed()
        #expect(tools.activeTool == .cuts)
        tools.activeTool = nil
        tools.handleMyComiketDismissed()
        #expect(tools.activeTool == nil)
    }

    @Test func opensMapShortcutImmediately() {
        let tools = CircleTools()
        tools.open(.register, closing: Unifier())
        #expect(tools.activeTool == .register)
    }

    @Test(arguments: [true, false])
    func migratesMapShortcutOnce(wasEnabled: Bool) throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let oldKey = "CircleTools.ShowMapShortcut"
        defaults.set(wasEnabled, forKey: oldKey)

        CircleTools.migrateMapShortcut(in: defaults)

        let saved = defaults.string(forKey: CircleTools.mapShortcutKey)
        #expect(saved == (wasEnabled ? CircleTool.register.rawValue : nil))
        #expect(defaults.object(forKey: oldKey) == nil)
        defaults.removeObject(forKey: CircleTools.mapShortcutKey)
        CircleTools.migrateMapShortcut(in: defaults)
        #expect(defaults.object(forKey: CircleTools.mapShortcutKey) == nil)
    }

    @Test func keepsAnExistingShortcutWhenMigrating() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: "CircleTools.ShowMapShortcut")
        defaults.set(CircleTool.location.rawValue, forKey: CircleTools.mapShortcutKey)

        CircleTools.migrateMapShortcut(in: defaults)

        #expect(defaults.string(forKey: CircleTools.mapShortcutKey) == CircleTool.location.rawValue)
    }
}

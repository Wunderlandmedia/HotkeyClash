import AppKit
import Testing
@testable import HotkeyClash

/// Karabiner rules that differ only by modifier side must not be reported as a
/// clash (issue #17), while everything that can actually collide still is.
@MainActor
@Suite("Modifier sides")
struct ModifierSidesTests {

    private static let hyper: NSEvent.ModifierFlags = [.command, .control, .shift, .option]

    private func karabiner(_ mandatory: [String], modifiers: NSEvent.ModifierFlags = hyper) -> HotkeyBinding {
        HotkeyBinding(
            keyCode: 0x2D,
            modifiers: modifiers,
            ownerName: "Karabiner-Elements",
            ownerBundleID: "org.pqrs.Karabiner-Elements",
            action: "Hyper Deletion",
            source: .configFile,
            sides: ModifierSides(karabinerMandatory: mandatory)
        )
    }

    @Test("Sided names parse to the side they name")
    func parsesSides() {
        let sides = ModifierSides(karabinerMandatory: ["left_command", "right_command", "right_shift", "control"])
        #expect(sides.command == .both)
        #expect(sides.shift == .right)
        #expect(sides.control == .either)
        #expect(sides.option == .either)
    }

    @Test("A generic name mixed with a sided one falls back to either")
    func genericWins() {
        #expect(ModifierSides(karabinerMandatory: ["command", "left_command"]).command == .either)
    }

    @Test("The two manipulators from the issue do not conflict")
    func issueSeventeenRepro() {
        let both = karabiner(["left_command", "right_command", "right_control", "right_shift", "right_option"])
        let rightOnly = karabiner(["right_command", "right_control", "right_shift", "right_option"])
        #expect(ConflictDetector.detect(bindings: [both, rightOnly]).isEmpty)
    }

    @Test("Same sides still conflict")
    func sameSidesConflict() {
        let a = karabiner(["right_command", "right_shift"], modifiers: [.command, .shift])
        let b = karabiner(["right_command", "right_shift"], modifiers: [.command, .shift])
        #expect(ConflictDetector.detect(bindings: [a, b]).count == 1)
    }

    @Test("A generic modifier overlaps either side")
    func genericOverlapsSided() {
        let generic = karabiner(["command"], modifiers: [.command])
        let left = karabiner(["left_command"], modifiers: [.command])
        #expect(ConflictDetector.detect(bindings: [generic, left]).count == 1)
    }

    @Test("A sided rule still clashes with a tool that has no side")
    func sidedVersusOtherTool() {
        let left = karabiner(["left_command"], modifiers: [.command])
        let skhd = HotkeyBinding(keyCode: 0x2D, modifiers: [.command], ownerName: "skhd", action: "focus", source: .configFile)
        #expect(ConflictDetector.detect(bindings: [left, skhd]).count == 1)
    }

    @Test("A binding that overlaps nobody is dropped from the conflict")
    func nonOverlappingBindingDropped() {
        let leftA = karabiner(["left_command"], modifiers: [.command])
        let leftB = karabiner(["left_command"], modifiers: [.command])
        let right = karabiner(["right_command"], modifiers: [.command])
        let conflicts = ConflictDetector.detect(bindings: [leftA, leftB, right])
        #expect(conflicts.count == 1)
        #expect(conflicts.first?.bindings.map(\.id) == [leftA.id, leftB.id])
    }
}

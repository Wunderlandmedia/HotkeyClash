import Foundation

/// Which physical side of each modifier a binding insists on.
///
/// Almost every tool treats left and right Command as the same key, so the rest
/// of the app groups on `NSEvent.ModifierFlags` alone and never sees a side.
/// Karabiner is the exception (issue #17). A manipulator that asks for
/// `right_command` with no optional modifiers matches only when right Command,
/// and nothing else, is down. Two manipulators that differ only by side can never
/// fire on the same press, and flagging them as a clash was pure noise: one
/// Hyper-key config produced 26 of them.
///
/// Only bindings that can carry side information get one of these. Everything
/// else leaves it nil and keeps clashing exactly as before.
nonisolated struct ModifierSides: Hashable {

    enum Side: Hashable {
        /// The generic modifier ("command"), or a class the combo does not use.
        /// Either way it rules nothing out.
        case either
        case left
        case right
        /// Both physical keys held at once ("left_command" plus "right_command").
        case both
    }

    var command: Side = .either
    var shift: Side = .either
    var option: Side = .either
    var control: Side = .either

    /// Reads the side out of a Karabiner `from.modifiers.mandatory` list.
    ///
    /// When a list names the generic modifier as well as a sided one, I give up
    /// and call it `.either`. I am not sure how Karabiner resolves that mix, and
    /// guessing wrong in the "can overlap" direction only costs a false positive,
    /// while guessing wrong the other way would hide a real clash.
    init(karabinerMandatory names: [String]) {
        command = Self.side(in: names, generic: "command")
        shift = Self.side(in: names, generic: "shift")
        option = Self.side(in: names, generic: "option")
        control = Self.side(in: names, generic: "control")
    }

    /// Whether some physical press could satisfy both. Assumes the two already
    /// share the same modifier classes, which is the case inside one combo group.
    func canOverlap(_ other: ModifierSides) -> Bool {
        Self.compatible(command, other.command)
            && Self.compatible(shift, other.shift)
            && Self.compatible(option, other.option)
            && Self.compatible(control, other.control)
    }

    private static func compatible(_ a: Side, _ b: Side) -> Bool {
        a == .either || b == .either || a == b
    }

    private static func side(in names: [String], generic: String) -> Side {
        if names.contains(generic) { return .either }
        switch (names.contains("left_\(generic)"), names.contains("right_\(generic)")) {
        case (true, true): return .both
        case (true, false): return .left
        case (false, true): return .right
        case (false, false): return .either
        }
    }
}

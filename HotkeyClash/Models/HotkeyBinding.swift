import AppKit

/// A single keyboard shortcut registration from any source (menu bar, config file, or system).
///
/// Marked `nonisolated` (rather than inheriting the module's default main-actor
/// isolation) so it can be built off the main actor during the Accessibility scan
/// and cross actor boundaries as an inferred-`Sendable` value type.
nonisolated struct HotkeyBinding: Identifiable, Hashable {
    let id: UUID
    let keyCode: UInt16
    let modifiers: NSEvent.ModifierFlags
    let ownerName: String
    let ownerBundleID: String?
    let action: String
    let source: BindingSource
    /// The physical side of each modifier this binding requires, for the one
    /// source that records it (Karabiner). Nil means "either side", which is how
    /// every other tool behaves. See `ModifierSides`.
    let sides: ModifierSides?

    enum BindingSource: String, CaseIterable {
        case menuBar
        case configFile
        case systemShortcut
        /// A Carbon global hotkey an app registered for itself. Right now that is
        /// only HotkeyClash's own panel shortcut, which used to be the one binding
        /// on the machine the app was blind to.
        case globalHotkey
        /// An app's own in-app shortcut, read from its settings file rather than
        /// its menu bar (Obsidian's command hotkeys). Not global: it only fires
        /// while that app is frontmost, so it sits on the menu item layer.
        case appConfig
        /// A shortcut on a macOS Service (Terminal's "Open man Page", Make New
        /// Sticky Note). It works in every Cocoa app, but only when the frontmost
        /// app's own menus did not take the key, so it sits with the menu items.
        case service
    }

    init(
        keyCode: UInt16,
        modifiers: NSEvent.ModifierFlags,
        ownerName: String,
        ownerBundleID: String? = nil,
        action: String,
        source: BindingSource,
        sides: ModifierSides? = nil
    ) {
        self.id = UUID()
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.ownerName = ownerName
        self.ownerBundleID = ownerBundleID
        self.action = action
        self.source = source
        self.sides = sides
    }

    /// Whether this binding and `other`, already known to share a combo, could
    /// both fire on the same press. Only side information can rule that out.
    func canOverlap(_ other: HotkeyBinding) -> Bool {
        guard let sides, let otherSides = other.sides else { return true }
        return sides.canOverlap(otherSides)
    }

    /// Strips device-specific flags, keeping the four standard modifiers plus Globe.
    /// Used for grouping bindings by key combo regardless of capsLock, numericPad, etc.
    ///
    /// Globe has to survive the strip or it is not a modifier at all: Globe+E would
    /// group with a plain E and report a clash that nobody can trigger.
    var normalizedModifiers: NSEvent.ModifierFlags {
        modifiers.intersection([.command, .option, .shift, .control, .function])
    }

    // MARK: - Hashable

    func hash(into hasher: inout Hasher) {
        hasher.combine(keyCode)
        hasher.combine(normalizedModifiers.rawValue)
        hasher.combine(ownerName)
        hasher.combine(action)
    }

    static func == (lhs: HotkeyBinding, rhs: HotkeyBinding) -> Bool {
        lhs.keyCode == rhs.keyCode &&
        lhs.normalizedModifiers == rhs.normalizedModifiers &&
        lhs.ownerName == rhs.ownerName &&
        lhs.action == rhs.action
    }
}

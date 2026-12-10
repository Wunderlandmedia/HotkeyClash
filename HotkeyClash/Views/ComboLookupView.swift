import SwiftUI

/// The failed-search state when the query spells out a key combo: rather than
/// "no conflicts match", it says what owns that combo, or that nothing does.
///
/// Lives in the narrow sidebar, so each owner gets a compact two-line entry
/// instead of the full `BindingRow` with its icon and badges.
///
/// Since issue #6 it also offers the live test. "Free" only means free as far as
/// the scan can see, and plenty of apps (Raycast, most menu bar utilities)
/// register shortcuts nowhere HotkeyClash can read. Pressing the key is the only
/// way to find those, so the button sits right under the answer it might overturn.
struct ComboLookupView: View {
    let keyCode: UInt16
    let modifiers: NSEvent.ModifierFlags
    let owners: [HotkeyBinding]
    var tester: ShortcutTester

    private var displayString: String {
        ShortcutFormatter.displayString(keyCode: UInt32(keyCode), modifiers: modifiers)
    }

    private var testCallout: some View {
        ShortcutTestCallout(
            combo: ShortcutTester.Combo(keyCode: keyCode, modifiers: modifiers),
            bindings: owners,
            likelyWinner: nil,
            tester: tester
        )
    }

    var body: some View {
        if owners.isEmpty {
            VStack(spacing: 0) {
                ContentUnavailableView {
                    Label("\(displayString) is free", systemImage: "checkmark.circle")
                } description: {
                    // Honest about the limit: menu shortcuts come from running apps,
                    // and some apps keep their hotkeys where nothing can read them.
                    Text("Nothing HotkeyClash scanned uses this shortcut. Apps that were not running during the scan are not covered, and some apps store their shortcuts where HotkeyClash cannot read them.")
                }
                testCallout
                    .padding(12)
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("\(displayString) is used by")
                        .scaledFont(.headline)

                    ForEach(owners) { binding in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(binding.ownerName)
                                .scaledFont(.body, weight: .semibold)
                            Text(binding.action)
                                .scaledFont(.callout)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }

                    Text(footnote)
                        .scaledFont(.callout)
                        .foregroundStyle(.secondary)

                    testCallout
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
        }
    }

    /// One owner is the usual case: taken, but not a clash. Two or more only
    /// reach this screen when the severity filter hid the conflict.
    private var footnote: String {
        owners.count == 1
            ? "Not a conflict: nothing else claims this shortcut."
            : "This is a conflict, hidden by the current filter."
    }
}

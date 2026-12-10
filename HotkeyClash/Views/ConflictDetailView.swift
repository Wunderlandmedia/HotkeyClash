import SwiftUI

/// The full picture for one conflict: the combo, our guess at who wins it, and
/// every binding that claims it, ordered by how early it hooks the event stack.
struct ConflictDetailView: View {
    let conflict: Conflict
    var tester: ShortcutTester
    @State private var icons: [String: NSImage] = [:]
    @Environment(\.panelTextScale) private var textScale

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Key combo header
            HStack(spacing: 12) {
                Text(conflict.displayString)
                    .scaledFont(.title2, weight: .semibold, design: .monospaced)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 2) {
                    // Count apps, not bindings. One app claiming a combo twice
                    // is one app, however many rows it puts in the list.
                    Text("\(conflict.appCount) \(conflict.appCount == 1 ? "app uses" : "apps use") this shortcut")
                        .scaledFont(.body, weight: .medium)

                    Text(severityLabel)
                        .scaledFont(.callout)
                        .foregroundStyle(conflict.severity.tint)
                }
            }

            if let verdict = conflict.likelyWinner {
                LikelyWinnerCallout(verdict: verdict)
            }

            ShortcutTestCallout(
                combo: testCombo,
                bindings: conflict.bindings,
                likelyWinner: conflict.likelyWinner,
                tester: tester
            )

            Divider()

            // Binding list
            VStack(alignment: .leading, spacing: 0) {
                ForEach(sortedBindings) { binding in
                    BindingRow(
                        binding: binding,
                        icon: binding.ownerBundleID.flatMap { icons[$0] },
                        isLikelyWinner: binding.id == winningBindingID,
                        isObservedWinner: binding.id == observedWinnerID
                    )

                    if binding.id != sortedBindings.last?.id {
                        Divider()
                            .padding(.leading, 42 * textScale)
                    }
                }
            }

            Divider()

            // Explanation
            Text("Ordered by where each shortcut hooks the keyboard: driver remaps first, then event taps, system shortcuts, global hotkeys, and finally app menus. Registration order breaks ties, and nothing on disk records it.")
                .scaledFont(.subheadline)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .task(id: conflict.id) { loadIcons() }
    }

    private var severityLabel: String {
        switch conflict.severity {
        case .definite:
            "Definite conflict: multiple global shortcuts on the same key"
        case .potential:
            "Potential conflict: overlapping menu shortcuts across apps"
        }
    }

    private var winningBindingID: UUID? {
        conflict.likelyWinner?.winningBindingID
    }

    /// Set only once a live test of this conflict has named a single binding.
    /// Every hedged verdict leaves it nil, so no row gets a seal it did not earn.
    private var observedWinnerID: UUID? {
        tester.verdict(for: testCombo, bindings: conflict.bindings)?.confirmedBindingID
    }

    private var testCombo: ShortcutTester.Combo {
        ShortcutTester.Combo(keyCode: conflict.keyCode, modifiers: conflict.modifiers)
    }

    /// Sorted by event-stack layer so the list reads top-down in the same order
    /// macOS resolves the keypress, with apps alphabetical inside a layer.
    private var sortedBindings: [HotkeyBinding] {
        conflict.bindings.sorted { lhs, rhs in
            let lhsLayer = HotkeyLayer.classify(lhs)
            let rhsLayer = HotkeyLayer.classify(rhs)
            if lhsLayer != rhsLayer { return lhsLayer < rhsLayer }
            return lhs.ownerName < rhs.ownerName
        }
    }

    // MARK: - App Icon

    /// Resolves app icons once per conflict (in a `.task`) rather than hitting
    /// NSWorkspace on every render of every row.
    private func loadIcons() {
        var resolved: [String: NSImage] = [:]
        for bundleID in Set(conflict.bindings.compactMap(\.ownerBundleID)) {
            if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                resolved[bundleID] = NSWorkspace.shared.icon(forFile: appURL.path(percentEncoded: false))
            }
        }
        icons = resolved
    }
}

import SwiftUI

/// The live test, sitting directly under the static guess it exists to check.
///
/// Placement is the argument: the guess says who it thinks wins, and immediately
/// below it is the button that finds out for real. When the two disagree, the
/// disagreement is said out loud rather than left for the user to spot.
///
/// It also sits under a combo lookup (issue #6), for a shortcut the scan cannot
/// see at all. There is no guess to check there, so `likelyWinner` is nil and the
/// test is the only answer on offer.
struct ShortcutTestCallout: View {
    let combo: ShortcutTester.Combo
    /// What the last scan knows about this combo: the conflict's bindings, or the
    /// lookup's owners, which may be none.
    let bindings: [HotkeyBinding]
    /// The static guess shown above this callout, if any.
    let likelyWinner: LikelyWinner?
    var tester: ShortcutTester

    /// The tester is shared across the whole panel, so anything it is holding
    /// belongs to whichever combo started it, not necessarily this one.
    private var state: ShortcutTester.State {
        tester.state(for: combo)
    }

    private var displayString: String {
        ShortcutFormatter.displayString(keyCode: UInt32(combo.keyCode), modifiers: combo.modifiers)
    }

    var body: some View {
        Group {
            switch state {
            case .idle:
                prompt
            case .unavailable(let reason):
                unavailable(reason)
            case .listening(let secondsRemaining):
                listening(secondsRemaining: secondsRemaining)
            case .finished:
                // Always present for a finished test of this combo; the tester
                // builds it so the binding list below can mark the same winner.
                if let verdict = tester.verdict(for: combo, bindings: bindings) {
                    finished(verdict: verdict)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - States

    private var prompt: some View {
        HStack(alignment: .center, spacing: 8) {
            Image(systemName: "wave.3.right")
                .scaledFont(.callout)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text("Not sure? Watch a real keypress")
                    .scaledFont(.callout, weight: .semibold)
                Text("HotkeyClash steps out of the way, you press \(displayString), and it reports what happened to the key.")
                    .scaledFont(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button("Test") { tester.start(combo) }
                .controlSize(.small)
        }
    }

    private func unavailable(_ reason: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .scaledFont(.callout)
                .foregroundStyle(.orange)
                .padding(.top, 1)

            Text(reason)
                .scaledFont(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            Button("Try Again") { tester.start(combo) }
                .controlSize(.small)
        }
    }

    private func listening(secondsRemaining: Int) -> some View {
        HStack(alignment: .center, spacing: 8) {
            ProgressView()
                .controlSize(.small)

            VStack(alignment: .leading, spacing: 2) {
                Text("Listening. Press \(displayString) now.")
                    .scaledFont(.callout, weight: .semibold)
                Text("Focus went back to the app you were in. Click into a different one first if you want to test it there. \(secondsRemaining)s left.")
                    .scaledFont(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button("Cancel") { tester.cancel() }
                .controlSize(.small)
        }
    }

    private func finished(verdict: ShortcutTestVerdict) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: verdict.iconName)
                .scaledFont(.callout)
                .foregroundStyle(tint(for: verdict.tone))
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text(verdict.headline)
                    .scaledFont(.callout, weight: .semibold)
                    .foregroundStyle(tint(for: verdict.tone))

                Text(verdict.summary)
                    .scaledFont(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let note = disagreementNote(for: verdict) {
                    Text(note)
                        .scaledFont(.callout)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            Button("Test Again") { tester.start(combo) }
                .controlSize(.small)
        }
    }

    // MARK: - Verdict

    /// Calls out the case worth knowing about: the live test found a different
    /// winner than the layer heuristic predicted. That is the heuristic being
    /// wrong, and burying it would defeat the point of testing at all.
    private func disagreementNote(for verdict: ShortcutTestVerdict) -> String? {
        guard case .likely(let predicted, _) = likelyWinner else { return nil }
        switch verdict {
        case .reachedApp(let binding, _) where binding.id != predicted.id:
            return "The guess above named \(predicted.ownerName). This is what actually happened."
        case .swallowedByTap(let candidates) where candidates.count == 1 && candidates[0] != predicted.ownerName:
            return "The guess above named \(predicted.ownerName). This is what actually happened."
        case .unregisteredApp:
            return "The guess above named \(predicted.ownerName), which the scan knows about. This one it does not."
        default:
            return nil
        }
    }

    private func tint(for tone: ShortcutTestVerdict.Tone) -> Color {
        switch tone {
        case .confirmed: .green
        case .informative: .blue
        case .inconclusive: .secondary
        }
    }
}

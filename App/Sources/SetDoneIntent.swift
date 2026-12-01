import AppIntents

/// 3.6 (his pick): "Hey Siri, set done in Workout Companion" — saves the set on the open machine page.
/// The machine page puts its Set done here while a set is waiting; it answers with what it did.
@MainActor
enum RemoteSetDone {
    static var handler: (() -> String)?
}

struct SetDoneIntent: AppIntent {
    static let title: LocalizedStringResource = "Set done"
    static let description = IntentDescription("Saves the set on the machine you have open, like tapping Set done.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let handler = RemoteSetDone.handler else {
            return .result(dialog: "Open a machine in Workout Companion first.")
        }
        return .result(dialog: IntentDialog(stringLiteral: handler()))
    }
}

struct WorkoutShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: SetDoneIntent(),
                    phrases: ["Set done in \(.applicationName)", "\(.applicationName) set done"],
                    shortTitle: "Set done", systemImageName: "checkmark.circle")
    }
}

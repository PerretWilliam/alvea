import SwiftUI

/// Tiny "type a name" sheet shared by tab and column renaming.
struct NameSheet: View {
    let title: String
    @State var text: String
    var allowEmpty = false   // empty = clear (the GitHub repo)
    let onSave: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    private var trimmed: String { text.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.inter(15, .semibold))
            TextField(allowEmpty ? "owner/nom ou URL GitHub" : "", text: $text).textFieldStyle(.roundedBorder).onSubmit(save)
            HStack {
                Spacer()
                Button("Annuler", role: .cancel) { dismiss() }.secondaryAction().keyboardShortcut(.cancelAction)
                Button("Enregistrer", action: save).primaryAction()
                    .keyboardShortcut(.defaultAction).disabled(trimmed.isEmpty && !allowEmpty)
            }
        }
        .padding(20).frame(width: 320).font(.inter(13))
    }

    private func save() { guard !trimmed.isEmpty || allowEmpty else { return }; onSave(trimmed); dismiss() }
}

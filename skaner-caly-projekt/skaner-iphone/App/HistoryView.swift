import SwiftUI

struct HistoryView: View {
    let history: [ScanItem]
    let status: String
    let busy: Bool
    let onSend: ([ScanItem]) -> Void
    let onClear: () -> Void
    @State private var confirmClear = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if history.isEmpty {
                    Text("Brak kodów. Zeskanuj pierwszy produkt.")
                        .foregroundStyle(.secondary)
                } else {
                    Section {
                        Button("Wyślij wszystkie niewysłane", systemImage: "paperplane.fill") {
                            onSend(history.filter { !$0.sent }.reversed())
                        }
                        .disabled(busy || !history.contains { !$0.sent })
                    } footer: {
                        Text(status)
                    }
                    Section("Dotknij kod, aby wysłać ponownie") {
                        ForEach(history) { item in
                            Button { onSend([item]) } label: { row(item) }
                                .disabled(busy)
                        }
                    }
                }
            }
            .navigationTitle("Historia")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Usuń wysłane", role: .destructive) { confirmClear = true }
                        .disabled(busy || !history.contains { $0.sent })
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gotowe") { dismiss() }
                }
            }
            .confirmationDialog("Usunąć wysłane kody?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Usuń", role: .destructive, action: onClear)
            }
        }
    }

    private func row(_ item: ScanItem) -> some View {
        HStack {
            Image(systemName: item.sent ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(item.sent ? .green : .red)
                .accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text(item.code).font(.body.monospaced()).foregroundStyle(.primary)
                Text(item.sent ? "Wysłano" : "Niewysłane").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(item.date, style: .time).foregroundStyle(.secondary)
        }
    }
}

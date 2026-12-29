import SwiftUI

struct QuantityView: View {
    let code: String
    @Binding var quantity: Int
    let onSend: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Kod") {
                    Text(code).font(.title3.monospaced())
                }
                Section("Ile sztuk?") {
                    Stepper("\(quantity) szt.", value: $quantity, in: 1...99)
                        .font(.title2.bold())
                    HStack {
                        ForEach([2, 3, 5, 6, 10], id: \.self) { number in
                            Button("\(number)") { quantity = number }
                                .buttonStyle(.bordered)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
                Button(action: onSend) {
                    Text("Wyślij").font(.headline).foregroundStyle(.black).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj", action: onCancel)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled()
    }
}

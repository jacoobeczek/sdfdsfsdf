import SwiftUI

struct SettingsView: View {
    @AppStorage("host") private var host = ""
    @AppStorage("pin") private var pin = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("np. 192.168.1.20 lub 100.x.x.x", text: $host)
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Adres IP komputera")
                } footer: {
                    Text("W domu adres z Wi-Fi, poza domem adres z Tailscale.")
                }
                Section("PIN z programu na komputerze") {
                    TextField("6 cyfr", text: $pin).keyboardType(.numberPad)
                }
            }
            .navigationTitle("Ustawienia")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gotowe") { dismiss() }
                }
            }
        }
    }
}

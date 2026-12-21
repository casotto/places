import SwiftUI

/// Where the lists come from, and the state of the last sync.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var serverText = ""
    @State private var isRejected = false

    var body: some View {
        Form {
            Section {
                TextField("https://tower…", text: $serverText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .accessibilityIdentifier(A11y.settingsServerField)
                if let note = serverNote {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(isRejected ? .red : .secondary)
                        .accessibilityIdentifier(A11y.settingsServerNote)
                }
                Button("Save and sync") {
                    isRejected = !model.setServerURL(serverText)
                    if !isRejected { serverText = model.serverURLText }
                }
                .disabled(serverText == model.serverURLText)
                .accessibilityIdentifier(A11y.settingsServerSave)
            } header: {
                Text("Tower")
            } footer: {
                Text("The lists are read from the tower. The phone needs the tailnet on to sync; saved lists work without it.")
            }

            Section("Sync") {
                LabeledContent("Status", value: model.syncStatusText)
                LabeledContent("Saved lists", value: "\(model.lists.count)")
                    .accessibilityIdentifier(A11y.settingsListCount)
                if let error = model.lastError {
                    LabeledContent("Last problem", value: error)
                        .accessibilityIdentifier(A11y.settingsLastError)
                }
                Button("Sync now", systemImage: "arrow.clockwise", action: model.sync)
                    .accessibilityIdentifier(A11y.settingsSyncNow)
            }

            Section("About") {
                LabeledContent("Version", value: version)
                Text("Map data © OpenStreetMap contributors. Tiles by OpenFreeMap. Drawn with MapLibre.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { serverText = model.serverURLText }
    }

    private var serverNote: String? {
        if isRejected {
            return "Use an https address. Plain http works only for an IP address on your network."
        }
        if let parsed = ServerURL.parse(serverText), !parsed.isEncrypted {
            return "Not encrypted: fine on your home network, not elsewhere."
        }
        return nil
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}

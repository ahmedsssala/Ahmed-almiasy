import SwiftUI
import MawjCore

/// Chooses how downloads keep running after you leave Mawj.
struct BackgroundSettingsView: View {
    @AppStorage(PreferenceKey.backgroundMode) private var mode = BackgroundMode.initial

    var body: some View {
        Form {
            Section {
                Picker(L10n.t("When you leave Mawj"), selection: $mode) {
                    ForEach(BackgroundMode.available) { mode in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(mode.title)
                            Text(mode.summary).font(.footnote).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                        .tag(mode)
                    }
                }
                .pickerStyle(.inline).labelsHidden()
            } header: {
                Text(L10n.t("When you leave Mawj"))
            } footer: {
                Text(
                    L10n.t("Silent audio and Picture in Picture use more battery, only while something downloads. A change applies to the next download. Force-closing Mawj always stops downloads.")
                )
            }
            if mode == .standard && BackgroundTaskSetup.needsFix {
                if BackgroundMode.isInLiveContainer {
                    Section {
                        Text(L10n.t("Standard doesn’t work in LiveContainer. Choose Silent audio instead."))
                    }
                } else {
                    BackgroundTaskFixSections()
                }
            }
        }
        .navigationTitle(L10n.t("Background Downloads")).navigationBarTitleDisplayMode(.inline)
    }
}

private struct BackgroundTaskFixSections: View {
    @State private var exporting = false
    @State private var exported: URL?
    @State private var failure: String?
    @ViewBuilder var body: some View {
        Section {
            Text(
                L10n.format("Your sideloading tool changed Mawj's bundle ID to %@, so iOS won't let downloads continue in the background.", Bundle.main.bundleIdentifier ?? "an unknown ID")
            )
        } footer: {
            Text(
                L10n.t("Export a fixed copy of this version, then install it with the same sideloading tool, replacing the current app. Your Library and settings are kept.")
            )
        }
        Section {
            if let exported {
                ShareLink(item: exported) { Label(L10n.t("Share Mawj.ipa"), systemImage: "square.and.arrow.up") }
            } else {
                Button {
                    export()
                } label: {
                    HStack {
                        Text(exporting ? L10n.t("Exporting…") : L10n.t("Export Fixed Copy"))
                        if exporting {
                            Spacer()
                            ProgressView().controlSize(.small)
                        }
                    }
                }.disabled(exporting)
            }
        } footer: {
            if let failure { Text(failure).foregroundStyle(.red) }
        }
    }

    private func export() {
        exporting = true
        failure = nil
        let running = Bundle.main.bundleIdentifier ?? BackgroundTaskIdentity.originalBundleIdentifier
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("Fixed App", isDirectory: true)
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                Result { try BackgroundTaskSetup.exportFixedApp(running: running, to: directory) }
            }.value
            exporting = false
            switch result {
            case .success(let url): exported = url
            case .failure(let error): failure = L10n.format("Could not export the app: %@", error.localizedDescription)
            }
        }
    }
}

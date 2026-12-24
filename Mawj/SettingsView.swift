import SwiftUI
import MawjBridge
import MawjCore

struct SettingsView: View {
    @Bindable var store: DownloadStore
    @AppStorage(PreferenceKey.notifyWhenFinished) private var notifyWhenFinished = true
    @AppStorage(PreferenceKey.backgroundMode) private var backgroundMode = BackgroundMode.initial
    @AppStorage(PreferenceKey.parallelPieces) private var parallelPieces = 1
    @AppStorage(PreferenceKey.appLanguage) private var appLanguage = AppLanguage.system.rawValue
    @State private var notificationsDenied = false
    @Environment(\.scenePhase) private var scenePhase
    private var backgroundNeedsFix: Bool { backgroundMode == .standard && BackgroundTaskSetup.needsFix }
    private var usage: String? {
        store.storage.map { MediaLabels.bytes($0.savedBytes + $0.temporaryBytes + $0.cacheBytes) }
    }
    /// Common heights, plus the current choice if a link set another one.
    private var qualities: [Quality] {
        let heights = Set([2160, 1440, 1080, 720, 480, 360, store.quality.rawValue]).subtracting([0])
        return [Quality.best] + heights.sorted(by: >).compactMap(Quality.init(rawValue:))
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(L10n.t("Default format"), selection: $store.kind) {
                        ForEach([MediaKind.video, .audio], id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                    }
                    Picker(L10n.t("Video quality"), selection: $store.quality) {
                        ForEach(qualities, id: \.self) { Text($0.label).tag($0) }
                    }
                    Toggle(L10n.t("Notify when finished"), isOn: $notifyWhenFinished)
                        .onChange(of: notifyWhenFinished) { _, enabled in
                            guard enabled else { return }
                            Task {
                                await DownloadNotifier.requestPermission()
                                await refreshNotificationStatus()
                            }
                        }
                    if notifyWhenFinished && notificationsDenied {
                        Button(L10n.t("Allow Notifications in Settings"), systemImage: "bell.slash") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                } header: {
                    Text(L10n.t("Downloads"))
                } footer: {
                    Text(L10n.t("Mawj uses the closest quality each video offers."))
                }
                Section {
                    Picker(L10n.t("Parallel downloading"), selection: $parallelPieces) {
                        Text(L10n.t("Off")).tag(1)
                        Text(L10n.t("4 pieces")).tag(4)
                        Text(L10n.t("8 pieces")).tag(8)
                    }
                } footer: {
                    Text(
                        L10n.t("Downloads several pieces of a file at once, which is usually faster. Works with YouTube and streamed video. If a site refuses downloads, turn it off.")
                    )
                }
                Section {
                    NavigationLink {
                        BackgroundSettingsView()
                    } label: {
                        LabeledContent {
                            Text(backgroundMode.title).foregroundStyle(.secondary)
                        } label: {
                            Label(
                                L10n.t("Background Downloads"),
                                systemImage: backgroundNeedsFix ? "exclamationmark.triangle" : "arrow.down.app")
                        }
                    }
                } footer: {
                    if backgroundNeedsFix { Text(L10n.t("Downloads stop when you leave Mawj until this is fixed.")) }
                }
                Section {
                    Picker(L10n.t("Language"), selection: $appLanguage) {
                        Text(L10n.t("System Default")).tag(AppLanguage.system.rawValue)
                        Text("العربية").tag(AppLanguage.arabic.rawValue)
                        Text("English").tag(AppLanguage.english.rawValue)
                    }
                } header: {
                    Text(L10n.t("Language"))
                } footer: {
                    Text(L10n.t("Choose the app language. Arabic uses a right-to-left layout."))
                }
                Section {
                    NavigationLink {
                        SocialAccessSettingsView()
                    } label: {
                        Label(L10n.t("Cookies"), systemImage: "person.crop.circle.badge.checkmark")
                    }
                    NavigationLink {
                        AppLockSettingsView()
                    } label: {
                        Label(L10n.t("App Lock"), systemImage: "lock")
                    }
                    NavigationLink {
                        StorageSettingsView(store: store)
                    } label: {
                        HStack {
                            Label(L10n.t("Storage"), systemImage: "internaldrive")
                            Spacer()
                            if let usage {
                                Text(usage).foregroundStyle(.secondary)
                            } else if store.measuringStorage {
                                ProgressView().controlSize(.small)
                            }
                        }
                    }
                    NavigationLink {
                        AboutSettingsView()
                    } label: {
                        LabeledContent {
                            Text(AppVersion.release).foregroundStyle(.secondary)
                        } label: {
                            Label(L10n.t("About"), systemImage: "info.circle")
                        }
                    }
                }
            }.navigationTitle(L10n.t("Settings"))
                .task {
                    await refreshNotificationStatus()
                    await store.refreshStorage()
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { Task { await refreshNotificationStatus() } }
                }
        }
    }

    private func refreshNotificationStatus() async {
        notificationsDenied = await DownloadNotifier.isDenied()
    }
}

private struct StorageSettingsView: View {
    @Bindable var store: DownloadStore
    @State private var confirmingCacheClear = false
    var body: some View {
        Form {
            Section {
                if let storage = store.storage {
                    LabeledContent(L10n.t("Saved files"), value: MediaLabels.bytes(storage.savedBytes))
                    LabeledContent(L10n.t("Cache"), value: MediaLabels.bytes(storage.cacheBytes))
                    LabeledContent(L10n.t("Temporary files"), value: MediaLabels.bytes(storage.temporaryBytes))
                    if let available = storage.availableBytes {
                        LabeledContent(L10n.t("Available on device"), value: MediaLabels.bytes(available))
                    }
                } else {
                    ProgressView(L10n.t("Measuring storage…"))
                }
            } footer: {
                Text(L10n.t("Saved files are in Files › Mawj."))
            }
            Section {
                Button {
                    confirmingCacheClear = true
                } label: {
                    HStack {
                        Text(store.clearingCache ? L10n.t("Clearing cache…") : L10n.t("Clear cache"))
                        if store.clearingCache {
                            Spacer()
                            ProgressView().controlSize(.small)
                        }
                    }
                }.disabled(store.clearingCache)
            } footer: {
                Text(L10n.t("Saved files and active downloads are kept."))
            }
        }.navigationTitle(L10n.t("Storage")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if store.measuringStorage {
                        ProgressView().controlSize(.small).accessibilityLabel(L10n.t("Refreshing storage"))
                    } else {
                        Button(L10n.t("Refresh storage"), systemImage: "arrow.clockwise") {
                            Task { await store.refreshStorage() }
                        }.disabled(store.clearingCache)
                    }
                }
            }
            .task { await store.refreshStorage() }
            .refreshable { await store.refreshStorage() }
            .confirmationDialog(
                L10n.t("Clear cached thumbnails and extractor data?"), isPresented: $confirmingCacheClear,
                titleVisibility: .visible
            ) {
                Button(L10n.t("Clear cache")) { Task { await store.clearCaches() } }
                Button(L10n.t("Cancel"), role: .cancel) {}
            }
    }
}

private struct AboutSettingsView: View {
    var body: some View {
        Form {
            Section {
                LabeledContent(L10n.t("Version"), value: AppVersion.full)
                LabeledContent(
                    L10n.t("Build"),
                    value: Bundle.main.infoDictionary?["MawjBuildVariant"] as? String == "compatibility"
                        ? L10n.t("Compatibility · iOS 17+") : L10n.t("Modern · iOS 26+"))
                NavigationLink(L10n.t("Download help")) { DownloadHelpView() }
            }
            Section(L10n.t("Components")) {
                LabeledContent("yt-dlp", value: AppVersion.component("yt-dlp"))
                LabeledContent("FFmpeg", value: String(cString: mawj_ffmpeg_version()))
                LabeledContent("gallery-dl", value: AppVersion.component("gallery-dl"))
            }
            Section {
                NavigationLink(L10n.t("Open-source licenses")) { LicenseView().navigationBarTitleDisplayMode(.inline) }
                Link(L10n.t("SponsorBlock"), destination: URL(string: "https://sponsor.ajay.app")!)
            }
        }.navigationTitle(L10n.t("About")).navigationBarTitleDisplayMode(.inline)
    }
}

private struct DownloadHelpView: View {
    var body: some View {
        Form {
            Section(L10n.t("Options")) {
                Text(L10n.t("Choose quality, audio, and other options after checking a link. Choices match what it offers."))
            }
            Section(L10n.t("Downloads")) {
                Text(L10n.t("One download runs at a time. Links you add meanwhile wait in Up Next and start on their own."))
                Text(
                    L10n.t("If Mawj is in the background when one finishes, the next starts when you open Mawj, or right away with silent audio or Picture in Picture.")
                )
            }
            Section(L10n.t("Failed downloads")) {
                Text(L10n.t("Downloads that stop early stay on the Downloads screen. Retry continues where they stopped."))
            }
            Section(L10n.t("Share sheet")) {
                Text(L10n.t("Share a link to Mawj from any app. Download Now starts at once; More Options opens Mawj."))
            }
            Section(L10n.t("Photo galleries")) {
                Text(L10n.t("Paste a post, album, or image link. Up to 200 images; profiles and feeds aren't supported."))
            }
            Section(L10n.t("Background downloads")) {
                if #available(iOS 26, *) {
                    Text(L10n.t("iOS may pause background work. Force-closing Mawj stops downloads."))
                } else {
                    Text(L10n.t("Keep Mawj open for long downloads."))
                }
                Text(
                    L10n.t("Choose silent audio or Picture in Picture in Settings › Background Downloads to keep going longer.")
                )
            }
            Section(L10n.t("Saved files")) {
                Text(L10n.t("In Library, long-press a download to share, save to Photos, rename, select, or delete it."))
                Text(L10n.t("Saved files are also in Files › Mawj."))
            }
        }.navigationTitle(L10n.t("Download help")).navigationBarTitleDisplayMode(.inline)
    }
}

private enum AppVersion {
    static var release: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }
    static var full: String {
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        return "\(release) (\(build))"
    }
    /// A bundled component's version, recorded in Info.plist when the app is packaged.
    static func component(_ name: String) -> String {
        (Bundle.main.infoDictionary?["MawjComponentVersions"] as? [String: String])?[name] ?? "—"
    }
}

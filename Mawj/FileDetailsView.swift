import SwiftUI
import MawjCore

struct FileDetailsView: View {
    let item: JobItem
    @Bindable var store: DownloadStore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.dismiss) private var dismiss
    @State private var loading = false
    @State private var renaming = false
    @State private var previewing = false
    @State private var confirmingDelete = false

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)
    }
    private var container: String { item.fileURL?.pathExtension.uppercased() ?? "—" }
    private var resolution: String {
        guard let info = item.job.savedMediaInfo, let width = info.width, let height = info.height else { return "—" }
        return "\(width) × \(height)"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                DetailCardSection(title: L10n.t("At a glance")) {
                    LazyVGrid(columns: columns, spacing: 10) {
                        DetailMetricCard(
                            title: L10n.t("Size"), value: MediaLabels.bytes(item.job.bytes), symbol: "externaldrive")
                        DetailMetricCard(
                            title: L10n.t("Duration"), value: MediaLabels.duration(item.job.savedMediaInfo?.duration) ?? "—",
                            symbol: "clock")
                        DetailMetricCard(title: L10n.t("Container"), value: container, symbol: "doc")
                        if item.job.kind == .video {
                            DetailMetricCard(
                                title: L10n.t("Resolution"), value: resolution, symbol: "rectangle.expand.vertical")
                        } else {
                            DetailMetricCard(
                                title: L10n.t("Audio codec"),
                                value: item.job.savedMediaInfo?.audioCodec.map(MediaLabels.codec) ?? "—",
                                symbol: "waveform")
                        }
                    }
                }
                DetailCardSection(title: L10n.t("File")) {
                    VStack(spacing: 0) {
                        if let filename = item.job.filename {
                            DetailValueRow(title: L10n.t("Name"), value: filename, copyable: true)
                            Divider()
                        }
                        DetailValueRow(title: L10n.t("Type"), value: item.job.kind.rawValue.capitalized)
                        Divider()
                        DetailValueRow(
                            title: item.job.completed == nil ? L10n.t("Added") : L10n.t("Saved"),
                            value: (item.job.completed ?? item.job.created).formatted(
                                date: .abbreviated, time: .shortened))
                    }.padding(.horizontal, 16).modifier(MediaCardStyle(padding: 0, cornerRadius: 18))
                }
                mediaDetails
                if let warning = item.job.warning {
                    VStack(alignment: .leading, spacing: 10) {
                        Label(L10n.t("Saved with changes"), systemImage: "exclamationmark.triangle").font(
                            .subheadline.weight(.semibold)
                        ).foregroundStyle(.orange)
                        Text(warning).font(.subheadline).textSelection(.enabled)
                    }.frame(maxWidth: .infinity, alignment: .leading).modifier(
                        MediaCardStyle(padding: 16, cornerRadius: 18))
                }
                DetailCardSection(title: L10n.t("Source")) {
                    VStack(spacing: 0) {
                        DetailValueRow(title: L10n.t("Website"), value: item.job.sourceURL.host ?? L10n.t("Unknown"))
                        Divider()
                        DetailValueRow(title: L10n.t("Link"), value: item.job.sourceURL.absoluteString, copyable: true)
                        Divider()
                        Link(destination: item.job.sourceURL) {
                            HStack {
                                Text(L10n.t("Open source"))
                                Spacer()
                                Image(systemName: "arrow.up.right")
                            }.font(.subheadline.weight(.medium)).padding(.vertical, 15).contentShape(Rectangle())
                        }
                    }.padding(.horizontal, 16).modifier(MediaCardStyle(padding: 0, cornerRadius: 18))
                }
            }.padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 32)
        }
        .mawjSoftScrollEdges()
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle(L10n.t("File details")).navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(L10n.t("Preview"), systemImage: "play") { previewing = true }
                    if let url = item.fileURL {
                        ShareLink(item: url) { Label(L10n.t("Share file"), systemImage: "square.and.arrow.up") }
                    }
                    if PhotoLibraryCompatibility.canSave(item.job) {
                        Button(L10n.t("Save to Photos"), systemImage: "photo.badge.plus") {
                            Task { await store.saveToPhotos([item]) }
                        }
                    }
                    Button(L10n.t("Rename"), systemImage: "pencil") { renaming = true }
                    Divider()
                    Button(L10n.t("Delete file"), systemImage: "trash", role: .destructive) { confirmingDelete = true }
                } label: {
                    Label(L10n.t("File actions"), systemImage: "ellipsis")
                }.disabled(store.libraryBusyIDs.contains(item.id))
            }
        }
        .task { await loadDetails() }
        .refreshable { await loadDetails() }
        .sheet(isPresented: $renaming) { RenameFileSheet(item: item, store: store) }
        .sheet(isPresented: $previewing) { if let url = item.fileURL { FilePreview(url: url) } }
        .confirmationDialog(
            L10n.format("Delete this file (%@) from Mawj?", MediaLabels.bytes(item.job.bytes)), isPresented: $confirmingDelete,
            titleVisibility: .visible
        ) {
            Button(L10n.t("Delete file"), role: .destructive) {
                Task { if await store.deleteFiles([item.id]).contains(item.id) { dismiss() } }
            }
            Button(L10n.t("Cancel"), role: .cancel) {}
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: item.job.kind == .video ? "video" : "waveform")
                    .font(.title2).foregroundStyle(.orange).frame(width: 50, height: 50)
                    .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t("Saved to Library")).font(.subheadline.weight(.semibold)).foregroundStyle(.orange)
                    Text(item.job.kind.rawValue.capitalized).font(.caption).foregroundStyle(.secondary)
                }
            }
            Text(item.job.title).font(.title2.bold()).fixedSize(horizontal: false, vertical: true).textSelection(
                .enabled)
        }.frame(maxWidth: .infinity, alignment: .leading).modifier(MediaCardStyle(padding: 20))
    }

    @ViewBuilder private var mediaDetails: some View {
        DetailCardSection(title: L10n.t("Media")) {
            if let info = item.job.savedMediaInfo {
                VStack(spacing: 0) {
                    if let video = info.videoCodec {
                        DetailValueRow(title: L10n.t("Video codec"), value: MediaLabels.codec(video))
                        Divider()
                    }
                    if let audio = info.audioCodec {
                        DetailValueRow(title: L10n.t("Audio codec"), value: MediaLabels.codec(audio))
                        Divider()
                    }
                    if let sponsorBlock {
                        DetailValueRow(title: L10n.t("SponsorBlock"), value: sponsorBlock)
                        Divider()
                    }
                    if info.subtitles.isEmpty {
                        DetailValueRow(title: L10n.t("Subtitles"), value: L10n.t("None embedded"))
                    } else {
                        ForEach(Array(info.subtitles.enumerated()), id: \.offset) { index, subtitle in
                            if index > 0 { Divider() }
                            DetailValueRow(
                                title: info.subtitles.count == 1 ? L10n.t("Subtitles") : L10n.format("Subtitle %d", index + 1),
                                value: subtitleLabel(subtitle))
                        }
                    }
                }.padding(.horizontal, 16).modifier(MediaCardStyle(padding: 0, cornerRadius: 18))
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    if loading {
                        HStack(spacing: 10) {
                            ProgressView().controlSize(.small)
                            Text(L10n.t("Reading file details…")).font(.subheadline).foregroundStyle(.secondary)
                        }
                    } else {
                        Text(L10n.t("Additional media details are unavailable.")).font(.subheadline).foregroundStyle(.secondary)
                        Button(L10n.t("Read details again"), systemImage: "arrow.clockwise") { Task { await loadDetails() } }
                            .mawjGlassButton()
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).modifier(
                    MediaCardStyle(padding: 16, cornerRadius: 18))
            }
        }
    }

    /// What SponsorBlock changed, for downloads saved with it on.
    private var sponsorBlock: String? {
        let mode = item.job.effectiveOptions.sponsorMode
        guard mode != .off, let found = item.job.sponsorSegmentsFound else { return nil }
        let action = mode == .chapters ? "marked" : "removed"
        switch found {
        case 0: return L10n.t("No segments found")
        case 1: return L10n.format("1 segment %@", action)
        default: return L10n.format("%d segments %@", found, action)
        }
    }

    private func loadDetails() async {
        guard !loading else { return }
        loading = true
        await store.loadFileDetails(item)
        loading = false
    }
    private func subtitleLabel(_ info: SavedSubtitleInfo) -> String {
        if let name = info.name, !name.isEmpty, name != "SubtitleHandler" { return name }
        if let language = info.language { return Locale.current.localizedString(forLanguageCode: language) ?? language }
        return L10n.t("Unspecified language")
    }
}

struct RenameFileSheet: View {
    let item: JobItem
    @Bindable var store: DownloadStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var saving = false
    @State private var error: String?
    @FocusState private var focused: Bool
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L10n.t("File name"), text: $name).focused($focused)
                        .textInputAutocapitalization(.sentences).autocorrectionDisabled().submitLabel(.done)
                        .onSubmit(save)
                } footer: {
                    Text(
                        item.job.kind == .images
                            ? L10n.t("Photos keep their filenames inside the gallery.") : L10n.t("The file extension stays the same."))
                }
                if let error { Section { Text(error).font(.subheadline).foregroundStyle(.orange) } }
                if saving {
                    Section {
                        HStack {
                            ProgressView().controlSize(.small)
                            Text(L10n.t("Renaming file…")).foregroundStyle(.secondary)
                        }
                    }
                }
            }.navigationTitle(L10n.t("Rename file")).navigationBarTitleDisplayMode(.inline)
                .mawjHideBottomEdge(focused)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(L10n.t("Cancel")) { dismiss() }.disabled(saving) }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L10n.t("Save"), action: save).disabled(
                            saving || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
        }.presentationDetents([.medium, .large]).interactiveDismissDisabled(saving)
            .onAppear {
                name =
                    item.job.kind == .images
                    ? (item.job.filename ?? item.job.title)
                    : ((item.job.filename as NSString?)?.deletingPathExtension ?? item.job.title)
                focused = true
            }
    }
    private func save() {
        guard !saving else { return }
        saving = true
        error = nil
        Task {
            if let failure = await store.rename(item, stem: name) {
                error = failure
                saving = false
            } else {
                dismiss()
            }
        }
    }
}

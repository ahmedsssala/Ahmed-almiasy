import SwiftUI
import MawjCore

private enum LibrarySheet: Identifiable {
    case preview(URL)
    case rename(JobItem)
    case share([URL])
    var id: String {
        switch self {
        case .preview(let url): "preview-" + url.path
        case .rename(let item): "rename-" + item.id.uuidString
        case .share(let urls): "share-" + urls.map(\.path).joined(separator: "|")
        }
    }
}

struct LibraryView: View {
    @Bindable var store: DownloadStore
    @AppStorage(PreferenceKey.librarySort) private var sort: LibrarySort = .newest
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheet: LibrarySheet?
    @State private var detail: JobItem?
    @State private var deleting: [JobItem] = []
    @State private var busyDeleting = false
    @State private var selection: Set<UUID> = []
    @State private var selecting = false

    private var ordered: [JobItem] {
        store.library.sorted { sort.precedes($0.job, $1.job) }
    }
    private var selectedItems: [JobItem] { ordered.filter { selection.contains($0.id) } }
    private var deletionTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97, anchor: .top))
    }

    var body: some View {
        let library = ordered
        NavigationStack {
            ZStack {
                LibraryListScrollView {
                    ForEach(library) { item in
                        row(for: item)
                            .disabled(busyDeleting || store.libraryBusyIDs.contains(item.id))
                            .contextMenu { if !selecting { fileActions(for: item) } }
                            .modifier(LibraryCardScrollEffect())
                            .transition(.asymmetric(insertion: .opacity, removal: deletionTransition))
                    }
                }
                if library.isEmpty {
                    ContentUnavailableView(
                        L10n.t("No saved files"), systemImage: "play.rectangle",
                        description: Text(L10n.t("Downloaded videos, audio, and photo galleries will appear here."))
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(uiColor: .systemGroupedBackground))
                    .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.32), value: library.map(\.id))
            .navigationTitle(selecting ? selectionTitle : L10n.t("Library"))
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(isPresented: Binding(get: { detail != nil }, set: { if !$0 { detail = nil } })) {
                if let detail {
                    if detail.job.kind == .images {
                        GalleryDetailsView(item: detail, store: store)
                    } else {
                        FileDetailsView(item: detail, store: store)
                    }
                }
            }
            .toolbar { toolbar }
            .toolbar(selecting ? .hidden : .automatic, for: .tabBar)
            .onChange(of: store.library.map(\.id)) { _, ids in selection.formIntersection(ids) }
        }.sheet(item: $sheet) { presented in
            switch presented {
            case .preview(let url): FilePreview(url: url)
            case .rename(let item): RenameFileSheet(item: item, store: store)
            case .share(let urls): ActivityShareSheet(urls: urls).presentationDetents([.medium, .large])
            }
        }
        .confirmationDialog(
            deletionTitle, isPresented: Binding(get: { !deleting.isEmpty }, set: { if !$0 { deleting = [] } }),
            titleVisibility: .visible
        ) {
            Button(deleting.count == 1 ? L10n.t("Delete file") : L10n.format("Delete %d files", deleting.count), role: .destructive) {
                let ids = Set(deleting.map(\.id))
                deleting = []
                busyDeleting = true
                Task {
                    let removed = await store.deleteFiles(ids)
                    selection.subtract(removed)
                    if selection.isEmpty { stopSelecting() }
                    busyDeleting = false
                }
            }
            Button(L10n.t("Cancel"), role: .cancel) { deleting = [] }
        }
    }

    private func row(for item: JobItem) -> some View {
        let selected = selecting ? selection.contains(item.id) : nil
        return Button {
            if selecting { toggle(item) } else { preview(item) }
        } label: {
            LibraryCard(item: item, selected: selected)
        }.buttonStyle(.plain)
            .accessibilityAddTraits(selected == true ? .isSelected : [])
    }

    private func startSelecting(with item: JobItem) {
        withAnimation {
            selection = [item.id]
            selecting = true
        }
    }

    private func stopSelecting() {
        selecting = false
        selection = []
    }

    private func toggle(_ item: JobItem) {
        if selection.remove(item.id) == nil { selection.insert(item.id) }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if selecting {
            ToolbarItem(placement: .topBarLeading) {
                Button(L10n.t("Done")) { withAnimation { stopSelecting() } }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            if selecting {
                let all = Set(store.library.map(\.id))
                Button(selection == all ? L10n.t("Deselect All") : L10n.t("Select All")) {
                    selection = selection == all ? [] : all
                }
            } else {
                Menu {
                    Section(L10n.t("Sort by")) {
                        Picker(L10n.t("Sort by"), selection: $sort) {
                            ForEach(LibrarySort.allCases, id: \.self) { Text($0.label).tag($0) }
                        }.pickerStyle(.inline)
                    }
                } label: {
                    Label(L10n.t("Sort"), systemImage: "arrow.up.arrow.down")
                }
            }
        }
        if selecting {
            ToolbarItemGroup(placement: .bottomBar) {
                let items = selectedItems
                Button(L10n.t("Share"), systemImage: "square.and.arrow.up") {
                    sheet = .share(items.flatMap(\.savedURLs))
                }.disabled(items.isEmpty)
                Spacer()
                Button(L10n.t("Save to Photos"), systemImage: "photo.badge.plus") {
                    Task { await store.saveToPhotos(items) }
                }.disabled(!items.contains { PhotoLibraryCompatibility.canSave($0.job) })
                Spacer()
                Button(L10n.t("Delete"), systemImage: "trash", role: .destructive) { deleting = items }
                    .disabled(items.isEmpty).tint(.red)
            }
        }
    }

    private var selectionTitle: String {
        selection.isEmpty ? L10n.t("Select items") : L10n.format("%d selected", selection.count)
    }

    private var deletionTitle: String {
        let bytes = deleting.reduce(Int64(0)) { $0 + $1.job.bytes }
        return deleting.count == 1
            ? L10n.format("Delete this file (%@) from Mawj?", MediaLabels.bytes(bytes))
            : L10n.format("Delete %d files (%@) from Mawj?", deleting.count, MediaLabels.bytes(bytes))
    }

    private func preview(_ item: JobItem) {
        if item.job.kind == .images { detail = item } else if let url = item.fileURL { sheet = .preview(url) }
    }

    @ViewBuilder private func fileActions(for item: JobItem) -> some View {
        Button(L10n.t("Select"), systemImage: "checkmark.circle") { startSelecting(with: item) }
        Button(L10n.t("File details"), systemImage: "info.circle") { detail = item }
        Button(L10n.t("Rename"), systemImage: "pencil") { sheet = .rename(item) }
        if item.job.kind != .images, let url = item.fileURL {
            ShareLink(item: url) { Label(L10n.t("Share file"), systemImage: "square.and.arrow.up") }
        }
        if PhotoLibraryCompatibility.canSave(item.job) {
            Button(L10n.t("Save to Photos"), systemImage: "photo.badge.plus") { Task { await store.saveToPhotos([item]) } }
        }
        Button(L10n.t("Delete file"), systemImage: "trash", role: .destructive) { deleting = [item] }
    }
}

struct LibraryCard: View {
    var item: JobItem
    /// Whether the card is selected, or nil outside selection.
    var selected: Bool?
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MediaArtwork(url: item.libraryArtwork, kind: item.job.kind, maxPixelSize: 1200)
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(alignment: .topTrailing) {
                    if let selected {
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .font(.title2.weight(.semibold))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, selected ? Color.orange : Color.black.opacity(0.25))
                            .shadow(color: .black.opacity(0.3), radius: 3)
                            .padding(10)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
            VStack(alignment: .leading, spacing: 5) {
                Text(item.job.title).font(.headline).lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(details).font(.caption).foregroundStyle(.secondary)
                if let warning = DownloadWarnings.visible(item.job.warning, for: item.job.kind) {
                    Label(DownloadWarnings.summary(warning), systemImage: "exclamationmark.triangle").font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }.foregroundStyle(.primary)
            .modifier(MediaCardStyle())
            .accessibilityElement(children: .combine)
    }

    /// "Video · 4:12 · 85 MB", or "12 photos · 30 MB" for a gallery.
    private var details: String {
        let job = item.job
        let size = MediaLabels.bytes(job.bytes)
        if job.kind == .images { return L10n.format("%d photos · %@", job.galleryFiles?.count ?? 0, size) }
        let duration = MediaLabels.duration(job.savedMediaInfo?.duration)
        return [job.kind.rawValue.capitalized, duration, size].compactMap { $0 }.joined(separator: " · ")
    }
}

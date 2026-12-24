import SwiftUI
import MawjCore

private enum GallerySheet: Identifiable {
    case preview(Int)
    case rename, share
    var id: String {
        switch self {
        case .preview(let index): "preview-\(index)"
        case .rename: "rename"
        case .share: "share"
        }
    }
}

struct GalleryDetailsView: View {
    let item: JobItem
    @Bindable var store: DownloadStore
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: GallerySheet?
    @State private var confirmingDelete = false

    var body: some View {
        let urls = item.galleryURLs
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(item.job.title).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                    Text(L10n.format("%d photos · %@", urls.count, MediaLabels.bytes(item.job.bytes)))
                        .font(.subheadline).foregroundStyle(.secondary)
                    if !item.job.author.isEmpty { Text(item.job.author).font(.subheadline).foregroundStyle(.secondary) }
                    if let warning = DownloadWarnings.visible(item.job.warning, for: item.job.kind) {
                        Text(warning).font(.footnote).foregroundStyle(.secondary)
                    }
                    Link(L10n.t("Open source"), destination: item.job.sourceURL).font(.subheadline)
                }.frame(maxWidth: .infinity, alignment: .leading).modifier(MediaCardStyle(padding: 18))
                ForEach(Array(urls.enumerated()), id: \.element) { index, url in
                    Button {
                        sheet = .preview(index)
                    } label: {
                        VStack(alignment: .leading, spacing: 12) {
                            MediaArtwork(url: url, kind: .images, maxPixelSize: 1200)
                                .aspectRatio(4 / 3, contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            Text(L10n.format("Photo %d", index + 1)).font(.subheadline.weight(.medium))
                        }.foregroundStyle(.primary).modifier(MediaCardStyle())
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        ShareLink(item: url) { Label(L10n.t("Share photo"), systemImage: "square.and.arrow.up") }
                        if PhotoLibraryCompatibility.resource(forFilename: url.lastPathComponent) != nil {
                            Button(L10n.t("Save to Photos"), systemImage: "photo.badge.plus") {
                                Task { await store.saveToPhotos(urls: [url]) }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 24)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .mawjSoftScrollEdges()
        .navigationTitle(L10n.t("Gallery")).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(L10n.t("Share photos"), systemImage: "square.and.arrow.up") { sheet = .share }
                    if PhotoLibraryCompatibility.canSave(item.job) {
                        Button(L10n.t("Save to Photos"), systemImage: "photo.badge.plus") {
                            Task { await store.saveToPhotos([item]) }
                        }
                    }
                    Button(L10n.t("Rename gallery"), systemImage: "pencil") { sheet = .rename }
                    Divider()
                    Button(L10n.t("Delete gallery"), systemImage: "trash", role: .destructive) { confirmingDelete = true }
                } label: {
                    Label(L10n.t("Gallery actions"), systemImage: "ellipsis")
                }.disabled(store.libraryBusyIDs.contains(item.id))
            }
        }
        .confirmationDialog(
            L10n.format("Delete this gallery (%@) from Mawj?", MediaLabels.bytes(item.job.bytes)), isPresented: $confirmingDelete,
            titleVisibility: .visible
        ) {
            Button(L10n.t("Delete gallery"), role: .destructive) {
                Task { if await store.deleteFiles([item.id]).contains(item.id) { dismiss() } }
            }
            Button(L10n.t("Cancel"), role: .cancel) {}
        }
        .sheet(item: $sheet) { presented in
            switch presented {
            case .preview(let index):
                if let first = urls.first {
                    FilePreview(url: first, additionalURLs: Array(urls.dropFirst()), selectedIndex: index)
                }
            case .rename: RenameFileSheet(item: item, store: store)
            case .share: ActivityShareSheet(urls: urls)
            }
        }
    }
}

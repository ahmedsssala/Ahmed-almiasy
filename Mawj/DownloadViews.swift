import SwiftUI
import MawjCore

struct DownloadsView: View {
    @Bindable var store: DownloadStore
    let add: () -> Void
    let showProgress: (UUID) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var busy: Bool { store.isDownloadOccupied || !store.upNext.isEmpty }
    private var showsList: Bool { busy || !store.failed.isEmpty }

    var body: some View {
        NavigationStack {
            Group {
                if showsList {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 24) {
                            if let item = store.activeItem {
                                Button {
                                    showProgress(item.id)
                                } label: {
                                    ActiveDownloadRow(item: item)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("open-download-progress")
                                .accessibilityHint(L10n.t("Show download details and controls"))
                            } else if store.isDownloadOccupied {
                                ProgressView(L10n.t("Finishing up…")).frame(maxWidth: .infinity).padding(.vertical, 24)
                            }
                            if !store.upNext.isEmpty {
                                UpNextSection(items: store.upNext) { store.removeFromUpNext($0) }
                            }
                            if !store.failed.isEmpty {
                                FailedSection(store: store)
                            }
                        }
                        .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 24)
                        .animation(reduceMotion ? nil : .smooth, value: store.upNext.map(\.id) + store.failed.map(\.id))
                    }
                    .mawjSoftScrollEdges()
                } else {
                    LiquidPlusButton(diameter: 104, action: add)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(L10n.t("Mawj"))
            .navigationBarTitleDisplayMode(.large)
            .toolbar(.visible, for: .navigationBar)
            .toolbar {
                if showsList {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(L10n.t("Add a link"), systemImage: "plus", action: add)
                            .accessibilityHint(busy ? L10n.t("Adds a link to Up Next") : L10n.t("Choose a link to download"))
                    }
                }
            }
        }
    }
}

/// Links waiting for the current download. Each starts on its own when the one before it finishes.
private struct UpNextSection: View {
    let items: [JobItem]
    let remove: (JobItem) -> Void

    var body: some View {
        DetailCardSection(title: L10n.t("Up Next")) {
            VStack(spacing: 12) {
                ForEach(items) { item in
                    UpNextRow(item: item) { remove(item) }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

private struct UpNextRow: View {
    let item: JobItem
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            DownloadThumbnail(item: item)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.downloadTitle).font(.subheadline.weight(.semibold)).lineLimit(2)
                Text(item.downloadFormat).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(L10n.t("Remove from Up Next"), systemImage: "xmark.circle.fill", action: remove)
                .labelStyle(.iconOnly).font(.title3).buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        }
        .modifier(MediaCardStyle())
        .contextMenu {
            Button(L10n.t("Remove from Up Next"), systemImage: "xmark", role: .destructive, action: remove)
        }
    }
}

/// Downloads that stopped early, with why and a way to continue them.
private struct FailedSection: View {
    let store: DownloadStore

    var body: some View {
        DetailCardSection(title: L10n.t("Failed")) {
            VStack(spacing: 12) {
                ForEach(store.failed) { item in
                    FailedRow(item: item, retry: { store.retry(item) }, remove: { store.removeFailed(item) })
                        .disabled(item.id == store.runningID)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

private struct FailedRow: View {
    let item: JobItem
    let retry: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                DownloadThumbnail(item: item)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.downloadTitle).font(.subheadline.weight(.semibold)).lineLimit(2)
                    Text(item.downloadFormat).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                Button(L10n.t("Remove failed download"), systemImage: "xmark.circle.fill", action: remove)
                    .labelStyle(.iconOnly).font(.title3).buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
            }
            if let error = item.job.error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(4)
            }
            Button(action: retry) {
                CapsuleButtonTitle(title: L10n.t("Retry"), systemImage: "arrow.clockwise")
            }
            .mawjGlassButton().buttonBorderShape(.capsule).controlSize(.regular)
            .accessibilityIdentifier("retry-download")
        }
        .modifier(MediaCardStyle())
        .contextMenu {
            Button(L10n.t("Retry"), systemImage: "arrow.clockwise", action: retry)
            Button(L10n.t("Copy link"), systemImage: "doc.on.doc") { UIPasteboard.general.url = item.job.sourceURL }
            Button(L10n.t("Remove"), systemImage: "xmark", role: .destructive, action: remove)
        }
    }
}

private struct DownloadThumbnail: View {
    let item: JobItem
    var body: some View {
        MediaArtwork(url: item.downloadArtwork, kind: item.job.kind, maxPixelSize: 256)
            .frame(width: 72, height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

private struct LiquidPlusButton: View {
    let diameter: CGFloat
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: diameter * 0.4, weight: .light))
                .foregroundStyle(Color.mawjAccent)
                .frame(width: diameter, height: diameter)
        }
        .mawjGlassButton()
        .buttonBorderShape(.circle)
        .glassEffect(.regular, in: .circle)
        .accessibilityLabel(L10n.t("Add a link"))
        .accessibilityHint(L10n.t("Choose a link to download video, audio, or photos"))
    }
}

private struct ActiveDownloadRow: View {
    let item: JobItem
    var body: some View {
        HStack(spacing: 12) {
            DownloadThumbnail(item: item)
            VStack(alignment: .leading, spacing: 6) {
                Text(item.downloadTitle).font(.headline).lineLimit(2)
                Text(status).font(.caption).foregroundStyle(.secondary)
                if item.progressKnown {
                    ProgressView(value: item.clampedProgress).tint(.orange)
                } else if !item.isPaused {
                    ProgressView().controlSize(.mini)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .foregroundStyle(.primary).modifier(MediaCardStyle())
        .accessibilityElement(children: .combine)
    }
    private var status: String {
        if item.isPaused { return L10n.t("Paused") }
        switch item.job.state {
        case .resolving: return item.preparationLabel
        case .downloading:
            return item.progressKnown ? L10n.format("Downloading · %d%%", Int(item.clampedProgress * 100)) : L10n.t("Downloading")
        default: return item.phase.label
        }
    }
}

struct DownloadProgressSheet: View {
    let item: JobItem
    let cancel: () -> Void
    let togglePause: () -> Void
    /// Opens the Picture in Picture window, when that background mode is on.
    let openWindow: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var detent = PresentationDetent.large

    var body: some View {
        NavigationStack {
            ScrollView {
                DownloadProgressView(item: item, cancel: cancel, togglePause: togglePause)
                    .frame(maxWidth: 600).frame(maxWidth: .infinity)
                    .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 24)
            }
            .mawjSoftScrollEdges()
            .navigationTitle(L10n.t("Download")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let openWindow {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L10n.t("Picture in Picture"), systemImage: "pip.enter", action: openWindow)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("Done")) { dismiss() }.accessibilityIdentifier("dismiss-download-progress")
                }
            }
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(uiColor: .systemGroupedBackground))
        .accessibilityIdentifier("download-progress-sheet")
    }
}

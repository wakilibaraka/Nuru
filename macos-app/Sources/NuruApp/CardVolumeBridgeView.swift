// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Shared S5II card volume browser for Video Media Pool and Photo Studio:
// All | Photos | Videos, real video specs, hover-scrub, drag/Add to Timeline,
// byte-verified offload and SD-card eject protection.

import AppKit
import NuruPlayer
import SwiftUI
import UniformTypeIdentifiers

@MainActor
enum CardEjectGuard {
    static var timelinePaths: [String] = []
}

@MainActor
enum CardEjectUI {
    static func confirmAndEject(
        volume: MountedVolume, timelinePaths: [String]
    ) -> (ejected: Bool, message: String) {
        let refs = CardTimelineGuard.referencedPaths(timelinePaths, onVolume: volume)
        if !refs.isEmpty {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Eject \(volume.name)?"
            alert.informativeText = CardTimelineGuard.ejectWarningMessage(
                volumeName: volume.name, referencedClipCount: refs.count
            ) ?? ""
            alert.addButton(withTitle: "Eject Anyway")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else {
                return (false, "Eject cancelled — \(refs.count) timeline clip(s) still reference \(volume.name).")
            }
        }
        do {
            try NSWorkspace.shared.unmountAndEjectDevice(at: volume.url)
            return (true, "Ejected \(volume.name)")
        } catch {
            return (false, "Eject failed: \(error.localizedDescription)")
        }
    }
}

// MARK: - Model

@MainActor
final class CardVolumeBridgeModel: ObservableObject {
    let store: PhotoStore

    @Published var volumes: [MountedVolume] = []
    @Published var folderURL: URL?
    @Published var photos: [PhotoItem] = []
    @Published var videos: [CardVideoClip] = []
    @Published var mediaFilter: CardMediaFilter = .all
    @Published var criteria = CardVideoFilterCriteria()
    @Published var sortField: CardVideoSortField = .captureTime
    @Published var selectedClipID: String?
    @Published var status: String = "Read-only card browser — card is never written."
    @Published var busy = false
    @Published var offloadFolder: URL
    @Published var offloadRename = false
    @Published var offloadTemplate = CardVideoOffload.defaultRenameTemplate
    @Published var lastOffloadReport: CardVideoOffloadReport?
    @Published var autoAdvance = true

    var timelinePaths: [String] = []
    private var didOpenDefault = false
    private var observers: [NSObjectProtocol] = []
    private let lastFolderKey = "nuru.cardBridge.lastFolder"

    init(store: PhotoStore = PhotoStore()) {
        self.store = store
        let movies = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.offloadFolder = movies.appendingPathComponent("Nuru Shoots", isDirectory: true)
        refreshVolumes()
        observeVolumes()
    }

    private func observeVolumes() {
        let center = NotificationCenter.default
        let names: [Notification.Name] = [
            NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification,
        ]
        for name in names {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.refreshVolumes()
                    if let folder = self.folderURL, !FileManager.default.fileExists(atPath: folder.path) {
                        self.folderURL = nil
                        self.photos = []
                        self.videos = []
                        self.selectedClipID = nil
                        self.status = "Card volume removed."
                    }
                }
            }
            observers.append(token)
        }
    }

    func refreshVolumes() {
        volumes = CardVolumes.mountedRemovable()
    }

    func openDefaultIfNeeded() {
        guard !didOpenDefault else { return }
        didOpenDefault = true
        refreshVolumes()
        if let saved = UserDefaults.standard.string(forKey: lastFolderKey) {
            let url = URL(fileURLWithPath: saved, isDirectory: true)
            if FileManager.default.fileExists(atPath: url.path) {
                loadFolder(url)
                return
            }
        }
        if let folder = volumes.first?.folders.first?.url {
            loadFolder(folder)
        }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Scan Volume"
        panel.message = "Choose a mounted card DCIM folder or a shoot folder (cards stay read-only)"
        if panel.runModal() == .OK, let url = panel.url {
            loadFolder(url)
        }
    }

    func chooseOffloadFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose Shoot Folder"
        panel.message = "Verified copies of selected or picked card clips go here"
        panel.directoryURL = offloadFolder
        if panel.runModal() == .OK, let url = panel.url {
            offloadFolder = url
            status = "Offload folder: \(url.path)"
        }
    }

    var isReadOnlyCard: Bool {
        guard let folderURL else { return false }
        return CardVolumes.isReadOnlyCardLocation(folderURL)
            || CardVolumes.isOnRemovableVolume(folderURL)
    }

    func loadFolder(_ url: URL) {
        let standardized = url.standardizedFileURL
        folderURL = standardized
        UserDefaults.standard.set(standardized.path, forKey: lastFolderKey)
        busy = true
        selectedClipID = nil
        status = "Scanning \(standardized.lastPathComponent)…"
        let store = self.store
        Task.detached(priority: .userInitiated) { [weak self] in
            let isCard = CardVolumes.isReadOnlyCardLocation(standardized)
                || CardVolumes.isOnRemovableVolume(standardized)
            let photoItems: [PhotoItem]
            let photoCount: Int
            if isCard {
                let report = CardVolumeScanner.scan(
                    folder: standardized, store: store, readOnly: true
                )
                photoItems = report.items
                photoCount = report.jpgCount + report.rawCount
            } else {
                let report = PhotoStudio.scanReport(folder: standardized, store: store)
                photoItems = report.items
                photoCount = photoItems.count
            }
            let videoReport = CardVideoScanner.scan(
                folder: standardized, store: store, readOnly: isCard
            )
            await MainActor.run {
                guard let self else { return }
                self.photos = photoItems
                self.videos = videoReport.clips
                self.selectedClipID = videoReport.clips.first?.id
                self.busy = false
                let modeLabel = isCard ? "Read-only card" : "Local folder"
                var message = "\(modeLabel) · \(videoReport.clips.count) videos · \(photoCount) photos"
                if videoReport.skipped > 0 {
                    message += " · \(videoReport.skipped) unreadable"
                }
                if isCard { message += " · card untouched" }
                self.status = message
            }
        }
    }

    var visiblePhotos: [PhotoItem] {
        mediaFilter == .videos ? [] : photos
    }

    var visibleVideos: [CardVideoClip] {
        guard mediaFilter != .photos else { return [] }
        return CardVideoBrowser.sort(
            CardVideoBrowser.filter(videos, criteria: criteria), by: sortField
        )
    }

    var selectedVideo: CardVideoClip? {
        guard let selectedClipID else { return nil }
        return videos.first { $0.id == selectedClipID }
    }

    var pickedVideos: [CardVideoClip] {
        videos.filter { $0.rating == .circle || $0.rating == .keep }
    }

    var availableResolutions: [String] { CardVideoBrowser.availableResolutions(videos) }
    var availableFPS: [Double] { CardVideoBrowser.availableFPS(videos) }
    var availableCodecs: [String] { CardVideoBrowser.availableCodecs(videos) }
    var availableDates: [String] { CardVideoBrowser.availableDates(videos) }

    func selectVideo(_ clip: CardVideoClip) {
        selectedClipID = clip.id
    }

    private func updateClip(_ id: String, _ change: (inout CardVideoClip) -> Void) {
        guard let index = videos.firstIndex(where: { $0.id == id }) else { return }
        change(&videos[index])
    }

    func applyKey(_ key: String) {
        if selectedClipID == nil {
            selectedClipID = visibleVideos.first?.id
        }
        guard let id = selectedClipID,
              let index = videos.firstIndex(where: { $0.id == id }) else { return }
        var clip = videos[index]
        let handled = CardVideoBrowser.apply(key: key, to: &clip, store: store)
        guard handled else { return }
        videos[index] = clip
        status = "\(clip.name) · \(clip.rating.title)\(clip.starRating > 0 ? " · \(clip.starRating)★" : "")\(clip.colorTag.map { " · \($0.label)" } ?? "")"
        if autoAdvance, let listIndex = visibleVideos.firstIndex(where: { $0.id == id }),
           listIndex + 1 < visibleVideos.count {
            selectedClipID = visibleVideos[listIndex + 1].id
        }
    }

    func setRating(_ rating: MediaRating, for clip: CardVideoClip) {
        updateClip(clip.id) { $0.rating = rating }
        store.setRating(rating, for: clip.url)
        status = "\(clip.name) · \(rating.title)"
    }

    func setStars(_ stars: Int, for clip: CardVideoClip) {
        updateClip(clip.id) { $0.starRating = stars }
        store.setStarRating(stars, for: clip.url)
    }

    func setColor(_ tag: NuruClipColorTag, for clip: CardVideoClip) {
        let next: NuruClipColorTag? = clip.colorTag == tag ? nil : tag
        updateClip(clip.id) { $0.colorTag = next }
        store.setColorTag(next, for: clip.url)
    }

    func quickAdd(_ clips: [CardVideoClip]) {
        guard !clips.isEmpty else { return }
        for clip in clips {
            NotificationCenter.default.post(name: .nuruAddMediaURL, object: clip.url)
        }
        status = clips.count == 1
            ? "Added \(clips[0].name) to timeline (Quick Preview · On SD Card)."
            : "Added \(clips.count) clips to timeline (Quick Preview · On SD Card)."
    }

    func offloadAndAdd(_ clips: [CardVideoClip]) {
        guard !clips.isEmpty else {
            status = "Select a clip or mark Picks first."
            return
        }
        guard !busy else { return }
        guard CardOffload.isSafeDestination(offloadFolder) else {
            status = "Choose a writable Mac shoot folder first."
            return
        }
        busy = true
        status = "Copying \(clips.count) clip\(clips.count == 1 ? "" : "s") with byte verification…"
        let destination = offloadFolder
        let store = self.store
        let rename = offloadRename
        let template = offloadTemplate
        Task.detached(priority: .userInitiated) { [weak self] in
            let report = CardVideoOffload.offload(
                clips: clips, to: destination, store: store,
                rename: rename, template: template
            )
            await MainActor.run {
                guard let self else { return }
                self.busy = false
                self.lastOffloadReport = report
                if !report.destinations.isEmpty {
                    // Fix offload culling state in PhotoStore by basename already
                    // handled by CardVideoOffload; now add the local Mac copies.
                    for url in report.destinations {
                        NotificationCenter.default.post(name: .nuruAddMediaURL, object: url)
                    }
                }
                if report.errors.isEmpty {
                    self.status = "Verified copy: \(report.copiedFiles) clip(s), \(report.copiedBytes) bytes → \(destination.lastPathComponent). Added local Mac copies to timeline."
                } else if report.copiedFiles > 0 {
                    self.status = "Copied \(report.copiedFiles) clip(s), \(report.copiedBytes) bytes; \(report.errors.joined(separator: " · "))"
                } else {
                    self.status = "Offload failed: \(report.errors.joined(separator: " · "))"
                }
            }
        }
    }

    func eject(_ volume: MountedVolume) {
        let paths = timelinePaths.isEmpty ? CardEjectGuard.timelinePaths : timelinePaths
        let result = CardEjectUI.confirmAndEject(volume: volume, timelinePaths: paths)
        status = result.message
        if result.ejected {
            refreshVolumes()
            if let folder = folderURL,
               CardTimelineGuard.referencedPaths([folder.path], onVolume: volume).isEmpty == false {
                folderURL = nil
                photos = []
                videos = []
                selectedClipID = nil
            }
        }
    }
}

// MARK: - Shared video tile

struct CardVideoTile: View {
    let clip: CardVideoClip
    let palette: NuruPalette
    let selected: Bool
    var onSelect: () -> Void = {}
    var onQuickAdd: () -> Void = {}
    var onOffloadAdd: () -> Void = {}
    var onCull: (MediaRating) -> Void = { _ in }
    var onStars: (Int) -> Void = { _ in }
    var onColor: (NuruClipColorTag) -> Void = { _ in }

    @State private var poster: CGImage?
    @State private var scrubImage: CGImage?
    @State private var scrubTask: Task<Void, Never>?
    @State private var scrubTime: Double = 0
    @State private var scrubVisible = false
    @State private var posterTask: Task<Void, Never>?

    private var ratingGlyph: String {
        switch clip.rating {
        case .circle: return "P"
        case .keep: return "K"
        case .ng: return "X"
        case .outtake: return "O"
        case .unrated: return ""
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: palette.radiusControl)
                    .fill(palette.surfaceWell)
                if let image = scrubVisible ? (scrubImage ?? poster) : poster {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                } else {
                    VStack(spacing: 4) {
                        Image(systemName: "film")
                            .font(.system(size: 16))
                            .foregroundStyle(palette.textMuted)
                        Text("Loading…")
                            .font(.system(size: 8))
                            .foregroundStyle(palette.textMuted)
                    }
                }
                if scrubVisible {
                    VStack {
                        Spacer()
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(Color.black.opacity(0.45))
                                Rectangle().fill(palette.accentAmber)
                                    .frame(width: max(2, geo.size.width * CGFloat(min(max(scrubTime / max(clip.duration, 0.01), 0), 1))))
                            }
                        }
                        .frame(height: 2)
                    }
                }
                overlayBadges
                if scrubVisible {
                    VStack {
                        HStack {
                            Spacer()
                            Text("SCRUB \(formatTime(scrubTime))")
                                .font(.system(size: 7, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 2)
                                .background(Color.black.opacity(0.65))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 3))
                        }
                        Spacer()
                    }
                    .padding(4)
                    .allowsHitTesting(false)
                }
            }
            .frame(height: 82)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
            .overlay(
                RoundedRectangle(cornerRadius: palette.radiusControl)
                    .strokeBorder(
                        selected ? palette.accentAmber : palette.borderHairline,
                        lineWidth: selected ? 1.5 : 1
                    )
            )
            .overlay(
                GeometryReader { geo in
                    Color.clear
                        .contentShape(Rectangle())
                        .onContinuousHover { phase in
                            handleHover(phase, width: geo.size.width)
                        }
                }
            )
            .overlay(alignment: .bottomTrailing) {
                HStack(spacing: 3) {
                    Button(action: onQuickAdd) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(palette.accentOnAmber)
                            .background(Circle().fill(palette.accentAmber).padding(1))
                    }
                    .buttonStyle(.plain)
                    .nuruHoverLabel("Add to Timeline (Quick Preview · On SD Card)", palette: palette)
                    if clip.isOnReadOnlyCard {
                        Button(action: onOffloadAdd) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(palette.accentOnAmber)
                                .background(Circle().fill(palette.accentAmber).padding(1))
                        }
                        .buttonStyle(.plain)
                        .nuruHoverLabel("Offload & Add to Timeline (Recommended)", palette: palette)
                    }
                }
                .padding(4)
            }

            Text(clip.name)
                .font(NuruTypography.mono(size: 8.5, weight: selected ? .bold : .medium))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)

            HStack(spacing: 3) {
                specBadge(clip.resolutionLabel, prominent: true)
                specBadge(clip.fpsLabel)
                specBadge(clip.durationLabel)
            }
            HStack(spacing: 3) {
                specBadge(clip.codecLabel)
                if let date = clip.captureDateLabel { specBadge(date) }
            }
        }
        .padding(5)
        .background(selected ? palette.surfaceElevated : palette.surfacePanel)
        .clipShape(RoundedRectangle(cornerRadius: palette.radiusCard))
        .overlay(
            RoundedRectangle(cornerRadius: palette.radiusCard)
                .strokeBorder(
                    selected ? palette.accentAmber.opacity(0.75) : palette.borderHairline.opacity(0.7),
                    lineWidth: selected ? 1.2 : 1
                )
        )
        .contentShape(Rectangle())
        .onTapGesture { onSelect() }
        .onDrag {
            NSItemProvider(object: clip.url as NSURL)
        }
        .contextMenu {
            Button("Add to Timeline (Quick Preview)") { onQuickAdd() }
            if clip.isOnReadOnlyCard {
                Button("Offload & Add to Timeline (Recommended)") { onOffloadAdd() }
            }
            Divider()
            Button("Pick") { onCull(.circle) }
            Button("Keep") { onCull(.keep) }
            Button("Reject") { onCull(.ng) }
            Button("Unrate") { onCull(.unrated) }
            Divider()
            ForEach(1...5, id: \.self) { n in
                Button(String(repeating: "★", count: n)) { onStars(n) }
            }
            Divider()
            ForEach(NuruClipColorTag.allCases) { tag in
                Button(tag.label) { onColor(tag) }
            }
        }
        .nuruHoverLabel(
            "\(clip.name) · \(clip.resolutionLabel) · drag to timeline or use +",
            palette: palette
        )
        .task(id: clip.url.path) {
            await loadPoster()
        }
        .onDisappear {
            posterTask?.cancel()
            scrubTask?.cancel()
        }
    }

    @ViewBuilder
    private var overlayBadges: some View {
        VStack {
            HStack(alignment: .top, spacing: 3) {
                if !ratingGlyph.isEmpty {
                    Text(ratingGlyph)
                        .font(.system(size: 7.5, weight: .black))
                        .padding(.horizontal, 3)
                        .padding(.vertical, 2)
                        .background(ratingGlyph == "X" ? palette.accentRed : palette.accentAmber)
                        .foregroundStyle(ratingGlyph == "X" ? Color.white : palette.accentOnAmber)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }
                if clip.starRating > 0 {
                    Text(String(repeating: "★", count: clip.starRating))
                        .font(.system(size: 7, weight: .bold))
                        .padding(.horizontal, 3)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.62))
                        .foregroundStyle(.yellow)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }
                Spacer()
                if let tag = clip.colorTag {
                    Circle()
                        .fill(Color(nuruHex: tag.hex))
                        .frame(width: 8, height: 8)
                        .padding(2)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Circle())
                }
            }
            Spacer()
            if clip.isOnReadOnlyCard {
                HStack {
                    Text("READ-ONLY CARD")
                        .font(.system(size: 6, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1.5)
                        .background(Color.black.opacity(0.62))
                        .foregroundStyle(.white.opacity(0.9))
                        .clipShape(RoundedRectangle(cornerRadius: 2))
                    Spacer()
                }
            }
        }
        .padding(4)
        .allowsHitTesting(false)
    }

    private func specBadge(_ text: String, prominent: Bool = false) -> some View {
        Text(text)
            .font(.system(size: 7.5, weight: prominent ? .bold : .medium, design: .monospaced))
            .foregroundStyle(prominent ? palette.accentOnAmber : palette.textSecondary)
            .padding(.horizontal, 3.5)
            .padding(.vertical, 1.5)
            .background(prominent ? palette.accentAmber : palette.surfaceWell)
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .lineLimit(1)
            .minimumScaleFactor(0.65)
    }

    private func loadPoster() async {
        let time = CardVideoThumbnails.posterTime(duration: clip.duration)
        let key = ThumbnailCache.Key(path: clip.url.path, time: time)
        if let hit = CardVideoThumbnails.poster.cached(key) {
            await MainActor.run { poster = hit }
            return
        }
        posterTask?.cancel()
        let task = Task {
            let image = await CardVideoThumbnails.poster.frameAsync(url: clip.url, at: time)
            guard !Task.isCancelled else { return }
            await MainActor.run { poster = image }
        }
        posterTask = task
        await task.value
    }

    private func handleHover(_ phase: HoverPhase, width: CGFloat) {
        switch phase {
        case .active(let location):
            let fraction = min(max(location.x / max(width, 1), 0), 1)
            let time = min(max(fraction * clip.duration, 0), max(clip.duration - 0.05, 0))
            scrubTime = time
            scrubVisible = true
            scrubTask?.cancel()
            scrubTask = Task {
                try? await Task.sleep(nanoseconds: 55_000_000)
                guard !Task.isCancelled else { return }
                let image = await CardVideoThumbnails.scrub.frameAsync(url: clip.url, at: time)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    scrubImage = image
                    scrubTime = time
                }
            }
        case .ended:
            scrubTask?.cancel()
            scrubVisible = false
            scrubImage = nil
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

// MARK: - Photo tile (read-only browsing in Video Media Pool)

private struct CardBridgePhotoTile: View {
    let item: PhotoItem
    let palette: NuruPalette
    @State private var thumb: CGImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ZStack {
                RoundedRectangle(cornerRadius: palette.radiusControl)
                    .fill(palette.surfaceWell)
                if let thumb {
                    Image(decorative: thumb, scale: 1)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                } else {
                    Image(systemName: "photo")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.textMuted)
                }
                VStack {
                    HStack(spacing: 2) {
                        if item.starRating > 0 {
                            Text(String(repeating: "★", count: item.starRating))
                                .font(.system(size: 6.5, weight: .bold))
                                .padding(.horizontal, 2).padding(.vertical, 1)
                                .background(Color.black.opacity(0.6))
                                .foregroundStyle(.yellow)
                                .clipShape(RoundedRectangle(cornerRadius: 2))
                        }
                        Spacer()
                        if let tag = item.colorTag {
                            Circle().fill(Color(nuruHex: tag.hex)).frame(width: 7, height: 7)
                        }
                    }
                    Spacer()
                }
                .padding(3)
                .allowsHitTesting(false)
            }
            .frame(height: 64)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
            .overlay(
                RoundedRectangle(cornerRadius: palette.radiusControl)
                    .strokeBorder(palette.borderHairline, lineWidth: 1)
            )
            Text(item.name)
                .font(NuruTypography.mono(size: 8))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(4)
        .background(palette.surfacePanel)
        .clipShape(RoundedRectangle(cornerRadius: palette.radiusCard))
        .overlay(
            RoundedRectangle(cornerRadius: palette.radiusCard)
                .strokeBorder(palette.borderHairline.opacity(0.6), lineWidth: 1)
        )
        .nuruHoverLabel("\(item.name) · photo (edit in Photo mode)", palette: palette)
        .task(id: item.url.path) {
            thumb = PhotoThumbnailCache.shared.cached(url: item.url, maxPixelSize: 200)
            if thumb == nil {
                PhotoThumbnailCache.shared.load(url: item.url, maxPixelSize: 200) { image in
                    Task { @MainActor in thumb = image }
                }
            }
        }
    }
}

// MARK: - Shared panel view

struct CardVolumeBridgeView: View {
    @ObservedObject var model: CardVolumeBridgeModel
    let palette: NuruPalette
    let timelinePaths: [String]
    @FocusState private var keyFocus: Bool

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 118), spacing: 6)]
    }

    private var photoColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 92), spacing: 5)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            header
            volumeSection
            folderSection
            filterSection
            if model.busy {
                HStack(spacing: 5) {
                    ProgressView().controlSize(.mini)
                    Text("Scanning volume…")
                        .font(NuruTypography.ui(size: 9))
                        .foregroundStyle(palette.textSecondary)
                }
            }
            statusLine
            if model.mediaFilter != .photos {
                videoSection
            }
            if model.mediaFilter != .videos, !model.visiblePhotos.isEmpty {
                photoSection
            }
            if !model.busy, model.folderURL != nil,
               model.visibleVideos.isEmpty, model.visiblePhotos.isEmpty {
                Text(model.mediaFilter == .photos
                     ? "No photos match the current filter."
                     : "No .MOV / .MP4 clips found in this DCIM folder.")
                    .font(NuruTypography.ui(size: 9))
                    .foregroundStyle(palette.textMuted)
            }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($keyFocus)
        .onKeyPress { press in
            handleKey(press)
        }
        .onAppear {
            model.timelinePaths = timelinePaths
            CardEjectGuard.timelinePaths = timelinePaths
            model.openDefaultIfNeeded()
        }
        .onChange(of: timelinePaths) { _, paths in
            model.timelinePaths = paths
            CardEjectGuard.timelinePaths = paths
        }
    }

    private var header: some View {
        HStack(spacing: 5) {
            VStack(alignment: .leading, spacing: 1) {
                Text("S5II VOLUME BROWSER")
                    .font(NuruTypography.heading(size: 9, weight: .bold))
                    .tracking(0.7)
                    .foregroundStyle(palette.accentText)
                Text(model.folderURL?.lastPathComponent ?? "No volume selected")
                    .font(NuruTypography.mono(size: 8.5))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 2)
            Button {
                model.refreshVolumes()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
            }
            .buttonStyle(.plain)
            .nuruHoverLabel("Refresh Mounted Volumes", palette: palette)
        }
    }

    private var volumeSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            if model.volumes.isEmpty {
                HStack(spacing: 5) {
                    Image(systemName: "sdcard")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.textMuted)
                    Text("No SD card mounted — connect LUMIX S5II")
                        .font(NuruTypography.ui(size: 9))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                }
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
            } else {
                ForEach(model.volumes) { volume in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Image(systemName: "sdcard.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(palette.accentAmber)
                            Text(volume.name)
                                .font(NuruTypography.ui(size: 10, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                            if volume.isReadOnly {
                                Text("RO")
                                    .font(NuruTypography.mono(size: 7, weight: .bold))
                                    .padding(.horizontal, 3).padding(.vertical, 1)
                                    .background(palette.accentAmber.opacity(0.18))
                                    .foregroundStyle(palette.accentText)
                                    .clipShape(RoundedRectangle(cornerRadius: 2))
                            }
                            Spacer(minLength: 2)
                            Button {
                                model.eject(volume)
                            } label: {
                                Image(systemName: "eject")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)
                            }
                            .buttonStyle(.plain)
                            .nuruHoverLabel(
                                "Eject \(volume.name) — warns if timeline uses card clips",
                                palette: palette
                            )
                        }
                        Text("\(formatBytes(volume.usedBytes)) used · \(formatBytes(volume.freeBytes)) free")
                            .font(NuruTypography.mono(size: 8))
                            .foregroundStyle(palette.textMuted)
                        if !volume.folders.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 4) {
                                    ForEach(volume.folders) { folder in
                                        Button {
                                            model.loadFolder(folder.url)
                                        } label: {
                                            Text(folder.name)
                                                .font(NuruTypography.mono(size: 8.5, weight: .medium))
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 2.5)
                                                .foregroundStyle(
                                                    model.folderURL?.standardizedFileURL == folder.url.standardizedFileURL
                                                        ? palette.accentOnAmber : palette.textSecondary
                                                )
                                                .background(
                                                    model.folderURL?.standardizedFileURL == folder.url.standardizedFileURL
                                                        ? palette.accentAmber : palette.surfaceWell
                                                )
                                                .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                                        }
                                        .buttonStyle(.plain)
                                        .nuruHoverLabel("Open \(volume.name) / DCIM / \(folder.name)", palette: palette)
                                    }
                                }
                            }
                        }
                    }
                    .padding(6)
                    .background(palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                    .overlay(
                        RoundedRectangle(cornerRadius: palette.radiusControl)
                            .strokeBorder(palette.borderHairline, lineWidth: 1)
                    )
                }
            }
        }
    }

    private var folderSection: some View {
        HStack(spacing: 4) {
            Button {
                model.chooseFolder()
            } label: {
                Label("Scan Volume/Folder…", systemImage: "folder.badge.plus")
                    .font(NuruTypography.ui(size: 9, weight: .semibold))
                    .lineLimit(1)
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
            .nuruHoverLabel("Scan a mounted card DCIM folder or local shoot folder", palette: palette)
            Spacer(minLength: 2)
            if model.folderURL != nil {
                Text(model.isReadOnlyCard ? "READ-ONLY CARD" : "LOCAL")
                    .font(NuruTypography.mono(size: 7, weight: .bold))
                    .foregroundStyle(model.isReadOnlyCard ? palette.accentText : palette.textMuted)
                    .lineLimit(1)
            }
        }
    }

    private var filterSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Picker("Media", selection: $model.mediaFilter) {
                ForEach(CardMediaFilter.allCases) { filter in
                    Text(filter.title).tag(filter)
                }
            }
            .pickerStyle(.segmented)
            .controlSize(.mini)
            .labelsHidden()
            .nuruHoverLabel("Filter volume: All | Photos | Videos", palette: palette)

            if model.mediaFilter != .photos, !model.videos.isEmpty {
                HStack(spacing: 3) {
                    Menu {
                        ForEach(PhotoFlagFilter.allCases) { flag in
                            Button(flag.title) { model.criteria.flag = flag }
                        }
                    } label: {
                        filterChip(model.criteria.flag.title)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .nuruHoverLabel("Video flag filter (P Pick, X Reject)", palette: palette)

                    Menu {
                        Button("0★+") { model.criteria.minStars = 0 }
                        ForEach(1...5, id: \.self) { n in
                            Button("\(n)★+") { model.criteria.minStars = n }
                        }
                    } label: {
                        filterChip(model.criteria.minStars == 0 ? "0★+" : "\(model.criteria.minStars)★+")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .nuruHoverLabel("Minimum star rating", palette: palette)

                    Menu {
                        Button("All Colors") { model.criteria.colorTag = nil }
                        ForEach(NuruClipColorTag.allCases) { tag in
                            Button(tag.label) { model.criteria.colorTag = tag }
                        }
                    } label: {
                        filterChip(model.criteria.colorTag?.label ?? "Color")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .nuruHoverLabel("Color label filter (6–9)", palette: palette)
                    Spacer(minLength: 0)
                }
                HStack(spacing: 3) {
                    Menu {
                        Button("All Res") { model.criteria.resolution = nil }
                        ForEach(model.availableResolutions, id: \.self) { res in
                            Button(res) { model.criteria.resolution = res }
                        }
                    } label: {
                        filterChip(model.criteria.resolution ?? "Res")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .nuruHoverLabel("Resolution filter: 4K / 6K Open Gate", palette: palette)

                    Menu {
                        Button("All FPS") { model.criteria.fps = nil }
                        ForEach(model.availableFPS, id: \.self) { fps in
                            Button(fpsLabel(fps)) { model.criteria.fps = fps }
                        }
                    } label: {
                        filterChip(model.criteria.fps.map(fpsLabel) ?? "FPS")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .nuruHoverLabel("Frame-rate filter", palette: palette)

                    Menu {
                        Button("All Codecs") { model.criteria.codec = nil }
                        ForEach(model.availableCodecs, id: \.self) { codec in
                            Button(codec) { model.criteria.codec = codec }
                        }
                    } label: {
                        filterChip(model.criteria.codec ?? "Codec")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .nuruHoverLabel("Codec / 10-bit filter", palette: palette)
                    Spacer(minLength: 0)
                }
                HStack(spacing: 3) {
                    Menu {
                        Button("All Dates") { model.criteria.dateKey = nil }
                        ForEach(model.availableDates, id: \.self) { key in
                            Button(key) { model.criteria.dateKey = key }
                        }
                    } label: {
                        filterChip(model.criteria.dateKey ?? "Date")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .nuruHoverLabel("Capture date filter", palette: palette)

                    Menu {
                        ForEach(CardVideoSortField.allCases) { field in
                            Button(field.title) { model.sortField = field }
                        }
                    } label: {
                        filterChip("Sort: \(model.sortField.title)")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .nuruHoverLabel("Sort video clips", palette: palette)

                    Button("Clear") {
                        model.criteria = CardVideoFilterCriteria()
                    }
                    .buttonStyle(.plain)
                    .font(NuruTypography.ui(size: 8.5, weight: .semibold))
                    .foregroundStyle(palette.accentText)
                    .nuruHoverLabel("Clear video filters", palette: palette)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func filterChip(_ title: String) -> some View {
        HStack(spacing: 2) {
            Text(title)
                .font(NuruTypography.mono(size: 8, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
            Image(systemName: "chevron.down")
                .font(.system(size: 5.5, weight: .bold))
                .foregroundStyle(palette.textMuted)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 2.5)
        .background(palette.surfaceWell)
        .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
        .overlay(
            RoundedRectangle(cornerRadius: palette.radiusControl)
                .strokeBorder(palette.borderHairline, lineWidth: 1)
        )
    }

    private var statusLine: some View {
        Text(model.status)
            .font(NuruTypography.ui(size: 8.5))
            .foregroundStyle(palette.textMuted)
            .lineLimit(3)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var videoSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Text("VIDEOS · \(model.visibleVideos.count)")
                    .font(NuruTypography.mono(size: 8.5, weight: .bold))
                    .foregroundStyle(palette.textSecondary)
                if model.visibleVideos.count != model.videos.count {
                    Text("of \(model.videos.count)")
                        .font(NuruTypography.mono(size: 8))
                        .foregroundStyle(palette.textMuted)
                }
                Spacer()
                Text("P Pick · X Reject · 1–5 ★ · 6–9 Color")
                    .font(NuruTypography.mono(size: 7))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .nuruHoverLabel("Culling keys apply to the selected video clip", palette: palette)
            }

            if !model.videos.isEmpty {
                selectedActionBar
                LazyVGrid(columns: gridColumns, spacing: 6) {
                    ForEach(model.visibleVideos) { clip in
                        CardVideoTile(
                            clip: clip,
                            palette: palette,
                            selected: clip.id == model.selectedClipID,
                            onSelect: {
                                model.selectVideo(clip)
                                keyFocus = true
                            },
                            onQuickAdd: { model.quickAdd([clip]) },
                            onOffloadAdd: { model.offloadAndAdd([clip]) },
                            onCull: { model.setRating($0, for: clip) },
                            onStars: { model.setStars($0, for: clip) },
                            onColor: { model.setColor($0, for: clip) }
                        )
                        .id(clip.id)
                    }
                }
            }
        }
    }

    private var selectedActionBar: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let selected = model.selectedVideo {
                Text("Selected: \(selected.name) · \(selected.resolutionLabel) · \(selected.fpsLabel) · \(selected.durationLabel) · \(selected.codecLabel)")
                    .font(NuruTypography.mono(size: 7.5))
                    .foregroundStyle(palette.accentText)
                    .lineLimit(2)
            } else {
                Text("Select a clip, drag one onto the timeline, or use + on a tile.")
                    .font(NuruTypography.ui(size: 8.5))
                    .foregroundStyle(palette.textMuted)
            }
            HStack(spacing: 4) {
                Button {
                    if let selected = model.selectedVideo { model.quickAdd([selected]) }
                } label: {
                    Label("Add to Timeline", systemImage: "plus.rectangle.on.rectangle")
                        .font(NuruTypography.ui(size: 8.5, weight: .semibold))
                        .lineLimit(1)
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .disabled(model.selectedVideo == nil)
                .nuruHoverLabel("Quick Preview on Timeline — links SD card URL (badge shows On SD Card)", palette: palette)

                Button {
                    if let selected = model.selectedVideo { model.offloadAndAdd([selected]) }
                } label: {
                    Label("Offload & Add", systemImage: "arrow.down.doc")
                        .font(NuruTypography.ui(size: 8.5, weight: .semibold))
                        .lineLimit(1)
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.accentAmber)
                .foregroundStyle(palette.accentOnAmber)
                .controlSize(.mini)
                .disabled(model.selectedVideo == nil || model.busy)
                .nuruHoverLabel("Offload & Add to Timeline (Recommended) — byte-verified copy to Mac shoot folder", palette: palette)
            }
            HStack(spacing: 4) {
                Button {
                    model.offloadAndAdd(model.pickedVideos)
                } label: {
                    Label("Offload Picks (\(model.pickedVideos.count))", systemImage: "checkmark.circle")
                        .font(NuruTypography.ui(size: 8.5, weight: .semibold))
                        .lineLimit(1)
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .disabled(model.pickedVideos.isEmpty || model.busy)
                .nuruHoverLabel("Offload every Picked / Kept clip with byte verification and add to timeline", palette: palette)
                Spacer(minLength: 0)
                Button("Folder…") { model.chooseOffloadFolder() }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .nuruHoverLabel("Choose Mac shoot folder for verified offload", palette: palette)
            }
            Text("→ \(model.offloadFolder.path)")
                .font(NuruTypography.mono(size: 7.5))
                .foregroundStyle(palette.textMuted)
                .lineLimit(1)
                .truncationMode(.middle)
            Toggle("Rename on offload", isOn: $model.offloadRename)
                .toggleStyle(.checkbox)
                .controlSize(.mini)
                .font(NuruTypography.ui(size: 8.5))
                .foregroundStyle(palette.textSecondary)
                .nuruHoverLabel("Apply Nuru rename pattern when copying clips to Mac", palette: palette)
        }
        .padding(6)
        .background(palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
        .overlay(
            RoundedRectangle(cornerRadius: palette.radiusControl)
                .strokeBorder(palette.borderHairline, lineWidth: 1)
        )
    }

    private var photoSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("PHOTOS · \(model.visiblePhotos.count)")
                .font(NuruTypography.mono(size: 8.5, weight: .bold))
                .foregroundStyle(palette.textSecondary)
            LazyVGrid(columns: photoColumns, spacing: 5) {
                ForEach(model.visiblePhotos.prefix(200)) { item in
                    CardBridgePhotoTile(item: item, palette: palette)
                }
            }
            if model.visiblePhotos.count > 200 {
                Text("Showing first 200 photos — open Photo mode for the full set.")
                    .font(NuruTypography.ui(size: 8))
                    .foregroundStyle(palette.textMuted)
            }
        }
    }

    private func handleKey(_ press: KeyPress) -> KeyPress.Result {
        if press.modifiers.contains(.command) || press.modifiers.contains(.option)
            || press.modifiers.contains(.control) {
            return .ignored
        }
        let ch = press.characters.lowercased()
        if CardCull.rating(forKey: ch) != nil || CardCull.stars(forKey: ch) != nil
            || CardCull.colorTag(forKey: ch) != nil || ch == "k" {
            model.applyKey(ch)
            keyFocus = true
            return .handled
        }
        return .ignored
    }

    private func formatBytes(_ value: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: value)
    }

    private func fpsLabel(_ fps: Double) -> String {
        if abs(fps.rounded() - fps) < 0.02 { return "\(Int(fps.rounded())) fps" }
        return String(format: "%.2f fps", fps)
    }
}

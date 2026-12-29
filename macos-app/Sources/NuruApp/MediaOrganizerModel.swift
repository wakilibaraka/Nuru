// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Shared organizer state for Sidebar 1 and the detachable Media Pool window.

import AppKit
import Foundation
import NuruCore
import NuruPlayer

extension Notification.Name {
    static let nuruAddMediaURL = Notification.Name("nuru.addMediaURL")
}

@MainActor
final class MediaOrganizerModel: ObservableObject {
    @Published var items: [MediaItem] = []
    @Published var dimension: MediaGroupDimension = .timeSession {
        didSet { objectWillChange.send() }
    }
    @Published var sortOrder: MediaSortOrder = .newest {
        didSet { objectWillChange.send() }
    }
    @Published var shootCatalog = KiooShootCatalog()
    @Published var cloudSyncFolder: URL?
    @Published var cloudSyncRule: NuruCloudSyncRule = .picksAndEdits
    @Published var cloudSyncLayout: NuruCloudSyncFolderLayout = .shootSubcategory
    @Published var cloudSyncRendition: NuruCloudSyncRendition = .both
    @Published var pattern = "{session}_{n:03}"
    @Published var status: String?
    @Published var busy = false
    @Published var scannedFolder: URL?
    @Published var revision = 0

    let tagStore: MediaTagStore

    init(tagStore: MediaTagStore = MediaTagStore()) {
        self.tagStore = tagStore
        if let saved = UserDefaults.standard.string(forKey: "nuru.cloudSyncFolder"), !saved.isEmpty {
            cloudSyncFolder = URL(fileURLWithPath: saved)
        } else {
            cloudSyncFolder = NuruCloudSyncExporter.detectedGoogleDriveRoot()
        }
    }

    var groups: [MediaGroup] {
        _ = revision
        let ordered = MediaPoolOrganizer.sorted(items, by: sortOrder)
        return MediaPoolOrganizer.groups(
            items: ordered, by: dimension, smartBins: tagStore.smartBins, shootCatalog: shootCatalog
        )
    }

    var smartBins: [SmartBin] { tagStore.smartBins }

    func scan(folder: URL) {
        guard !busy else { return }
        busy = true
        status = "Scanning \(folder.lastPathComponent)…"
        scannedFolder = folder
        let store = tagStore
        Task.detached(priority: .userInitiated) {
            let loadedCatalog = KiooShootCatalog.loadFromShootFolder(folder)
            let found = MediaPoolOrganizer.scan(
                folder: folder, tagStore: store, shootCatalog: loadedCatalog
            )
            await MainActor.run {
                self.items = found
                if let loadedCatalog {
                    self.shootCatalog = loadedCatalog
                }
                self.busy = false
                self.revision += 1
                let catNote = loadedCatalog != nil ? " · shoot_catalog loaded" : ""
                self.status = "\(found.count) items in \(folder.lastPathComponent)\(catNote)"
            }
        }
    }

    func setTag(_ tag: NuruClipColorTag?, for item: MediaItem) {
        tagStore.setColorTag(tag, for: item.url.path)
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items[index].colorTag = tag
        }
        revision += 1
    }

    @discardableResult
    func ingestKiooSession(
        _ result: KiooSessionLoadResult,
        photoStore: PhotoStore? = nil,
        lutEntries: [LutEntry] = []
    ) -> KiooGalleryIngestReport {
        let report = KiooGalleryIngester.ingest(
            result: result,
            tagStore: tagStore,
            photoStore: photoStore,
            lutEntries: lutEntries
        )
        var merged = items
        var indexByPath: [String: Int] = [:]
        for (idx, existing) in merged.enumerated() {
            indexByPath[existing.url.path] = idx
        }
        for incoming in report.mediaItems {
            if let idx = indexByPath[incoming.url.path] {
                merged[idx] = incoming
            } else {
                indexByPath[incoming.url.path] = merged.count
                merged.append(incoming)
            }
        }
        items = merged
        if scannedFolder == nil {
            scannedFolder = result.mediaDir
        }
        revision += 1
        status = report.summary
        return report
    }

    @discardableResult
    func relinkProxies(
        originalsFolder: URL,
        session: KiooSessionInfo? = nil,
        photoStore: PhotoStore? = nil
    ) -> KiooRelinkReport {
        let res = KiooProxyRelinker.relinkGallery(
            items: items,
            originalsFolder: originalsFolder,
            session: session,
            tagStore: tagStore,
            photoStore: photoStore
        )
        items = res.items
        revision += 1
        status = "Gallery relink: \(res.report.summary)"
        return res.report
    }

    func saveSmartBin(name: String, matching group: MediaGroup) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var bin = SmartBin(name: trimmed)
        switch dimension {
        case .timeSession: bin.sessionContains = group.title
        case .mediaType: bin.kind = MediaKind(rawValue: group.id)
        case .kiooRating: bin.rating = MediaRating(rawValue: group.id)
        case .colorTag: bin.colorTag = NuruClipColorTag(rawValue: group.id)
        case .calendarDate, .partOfDay, .hourOfDay, .shootChapter, .genre, .lensAspect, .smartBin:
            status = "Group by Session, Type, Rating, or Color Tag to save a Smart Bin."
            return
        }
        tagStore.addSmartBin(bin)
        revision += 1
        status = "Saved Smart Bin “\(trimmed)”"
    }

    func removeSmartBin(id: String) {
        guard let uuid = UUID(uuidString: id) else { return }
        tagStore.removeSmartBin(id: uuid)
        revision += 1
    }

    func renameAllInScan() {
        guard !items.isEmpty else { return }
        let plans = MediaPoolOrganizer.renamePlan(items: items, pattern: pattern)
        guard !plans.isEmpty else {
            status = "Names already match the pattern."
            return
        }
        let alert = NSAlert()
        alert.messageText = "Rename \(plans.count) file\(plans.count == 1 ? "" : "s")?"
        alert.informativeText = "Pattern: \(pattern)\nExample: \(plans[0].destination.lastPathComponent)"
        alert.addButton(withTitle: "Rename")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            let done = try MediaPoolOrganizer.applyRename(plans)
            status = "Renamed \(done) file\(done == 1 ? "" : "s")"
            if let folder = scannedFolder { scan(folder: folder) }
        } catch {
            status = error.localizedDescription
        }
    }

    func exportClones(to root: URL) {
        guard !items.isEmpty else { return }
        busy = true
        status = "Cloning grouped files…"
        let copy = items, dim = dimension, pat = pattern, bins = smartBins, cat = shootCatalog
        Task.detached(priority: .userInitiated) {
            let result: Result<Int, Error> = Result {
                try MediaPoolOrganizer.exportClones(
                    items: copy, to: root, dimension: dim, pattern: pat, smartBins: bins
                )
            }
            _ = cat
            await MainActor.run {
                self.busy = false
                switch result {
                case .success(let count): self.status = "Cloned \(count) files into \(root.lastPathComponent)"
                case .failure(let error): self.status = error.localizedDescription
                }
            }
        }
    }

    func startShoot(presetId: String, name: String, parentEvent: String = "", dayLabel: String = "") {
        shootCatalog.startShoot(presetId: presetId, name: name, parentEvent: parentEvent, dayLabel: dayLabel)
        revision += 1
        if let active = shootCatalog.activeShoot {
            status = "Started shoot: \(active.displayLabel) · \(active.activeSubcategory)"
        }
    }

    func tagItem(_ item: MediaItem, shootId: String? = nil, subcategory: String? = nil, genre: NuruShootGenre? = nil) {
        shootCatalog.tag(fileNames: [item.name], shootId: shootId, subcategory: subcategory, genre: genre)
        revision += 1
    }

    func setCloudSyncFolder(_ url: URL) {
        cloudSyncFolder = url
        UserDefaults.standard.set(url.path, forKey: "nuru.cloudSyncFolder")
        status = "CloudSync folder: \(url.lastPathComponent)"
    }

    func syncToCloudFolder() {
        guard let root = cloudSyncFolder else {
            status = "Choose a Google Drive / CloudSync folder first."
            return
        }
        guard !items.isEmpty else {
            status = "Scan a shoot folder first."
            return
        }
        busy = true
        status = "Syncing to \(root.lastPathComponent)…"
        let copy = items, rule = cloudSyncRule, layout = cloudSyncLayout, rnd = cloudSyncRendition, cat = shootCatalog
        Task.detached(priority: .userInitiated) {
            let result = Result {
                try NuruCloudSyncExporter.sync(
                    items: copy, to: root, rule: rule, layout: layout, rendition: rnd, catalog: cat
                )
            }
            await MainActor.run {
                self.busy = false
                switch result {
                case .success(let r):
                    self.status = "CloudSync: \(r.synced) synced · \(r.skipped) skipped\(r.failed > 0 ? " · \(r.failed) failed" : "")"
                case .failure(let error):
                    self.status = error.localizedDescription
                }
            }
        }
    }

    func exportDualViews(to root: URL) {
        guard !items.isEmpty else { return }
        busy = true
        status = "Cloning dual views…"
        let copy = items, dim = dimension, pat = pattern, bins = smartBins
        Task.detached(priority: .userInitiated) {
            let result: Result<Int, Error> = Result {
                try MediaPoolOrganizer.exportDualViews(
                    items: copy, to: root, timeDimension: .timeSession,
                    groupDimension: dim == .smartBin ? .kiooRating : dim,
                    pattern: pat, smartBins: bins
                )
            }
            await MainActor.run {
                self.busy = false
                switch result {
                case .success(let count): self.status = "Cloned \(count) files into By_Time and By_Group"
                case .failure(let error): self.status = error.localizedDescription
                }
            }
        }
    }
}

@MainActor
final class ScopeWindowModel: ObservableObject {
    @Published var data: ScopeData?
    @Published var mode: ScopeMode = .waveform
}

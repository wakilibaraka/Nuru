// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Phase 10.1–10.2: Photo Studio workspace, model and command-bus helpers.

import AppKit
import struct NuruCore.KiooSessionInfo
import NuruPlayer
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Filters and model

enum PhotoFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case picks = "Picks"
    case unrated = "Unrated"
    case rejected = "Rejected"
    case outtake = "Outtakes"

    var id: String { rawValue }

    func matches(_ item: PhotoItem) -> Bool {
        switch self {
        case .all: return true
        case .picks: return item.rating == .circle || item.rating == .keep
        case .unrated: return item.rating == .unrated
        case .rejected: return item.rating == .ng
        case .outtake: return item.rating == .outtake
        }
    }
}

struct CopiedPhotoLook: Equatable {
    var grade: GradeSettings
    var lutPath: String?
}

@MainActor
final class PhotoStudioModel: ObservableObject {
    let store: PhotoStore
    let renderer: PhotoStudioRenderer

    @Published var folderURL: URL?
    @Published var items: [PhotoItem] = []
    @Published var selectedID: String?
    @Published var filter: PhotoFilter = .all
    @Published var recipe = PhotoRecipe()
    @Published var preview: CGImage?
    @Published var previewPixelSize = "—"
    @Published var showWipe = false
    @Published var wipeFraction: Double = 0.5
    @Published var abSplit = false
    @Published var previewZoom: Double = 1.0
    @Published var previewPanX: Double = 0
    @Published var previewPanY: Double = 0
    @Published var compareMode = false
    @Published var abCompare = PhotoABCompareState()
    @Published var gridColumns: Int = GalleryGridDensity.defaultColumns
    @Published var compareImage: CGImage?
    @Published var compareName = ""
    @Published var scopeMode: ScopeMode = .histogram
    @Published var scopePreLUT = false
    @Published var scopeData: ScopeData?
    @Published var scopeRawData: ScopeData?
    @Published var auditIssues: [String: [ExifAuditIssue]] = [:]
    @Published var auditSummary: [String: Int] = [:]
    @Published var batch: Set<String> = []
    @Published var lutEntries: [LutEntry] = []
    @Published var exportFolder: URL
    @Published var isBusy = false
    @Published var progress: Double = 0
    @Published var status = "Choose a shoot folder to start."
    @Published var lastErrors: [String] = []
    @Published var lastCount = 0
    @Published var lastAction = ""
    @Published var scanFilesSeen = 0
    @Published var scanDuplicates = 0

    private var copiedLook: CopiedPhotoLook?
    private var resumeABSplit = false
    private var metadataCache: [String: ExifMetadata] = [:]
    private var previewGeneration = 0
    private var previewTask: Task<Void, Never>?

    init(store: PhotoStore = PhotoStore(), renderer: PhotoStudioRenderer = PhotoStudioRenderer()) {
        self.store = store
        self.renderer = renderer
        self.exportFolder = Self.defaultExportsRoot()
    }

    static func defaultExportsRoot() -> URL {
        let pictures = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Pictures")
        return pictures.appendingPathComponent("Nuru Photo Studio Exports", isDirectory: true)
    }

    var selectedItem: PhotoItem? {
        guard let selectedID else { return nil }
        return items.first { $0.id == selectedID }
    }

    var filteredItems: [PhotoItem] {
        items.filter { filter.matches($0) }
    }

    var picks: [PhotoItem] {
        items.filter { $0.rating == .circle || $0.rating == .keep }
    }

    var selectedIssues: [ExifAuditIssue] {
        guard let selectedItem else { return [] }
        return auditIssues[selectedItem.name] ?? []
    }

    // MARK: Folder + scan

    func openDefaultIfNeeded() {
        try? FileManager.default.createDirectory(at: exportFolder, withIntermediateDirectories: true)
        guard items.isEmpty else { return }
        if let saved = UserDefaults.standard.string(forKey: "nuru.photoStudio.lastFolder") {
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: saved, isDirectory: &isDir), isDir.boolValue {
                scanSync(folder: URL(fileURLWithPath: saved))
                return
            }
        }
        lutEntries = LutLibrary.scan()
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Scan Photos"
        if panel.runModal() == .OK, let url = panel.url {
            scanSync(folder: url)
        }
    }

    @discardableResult
    func scanSync(folder: URL) -> Int {
        let report = PhotoStudio.scanReport(folder: folder, store: store)
        folderURL = folder
        items = report.items
        scanFilesSeen = report.filesSeen
        scanDuplicates = report.duplicates
        metadataCache.removeAll()
        auditIssues = [:]
        auditSummary = [:]
        batch = []
        filter = .all
        selectedID = nil
        preview = nil
        lutEntries = LutLibrary.scan()
        UserDefaults.standard.set(folder.path, forKey: "nuru.photoStudio.lastFolder")
        if let first = items.first {
            setSelected(first)
        } else {
            recipe = PhotoRecipe()
            scopeData = nil
            scopeRawData = nil
        }
        lastAction = "scan"
        lastCount = items.count
        lastErrors = []
        status = "Scanned \(items.count) unique photos · \(report.filesSeen) files on disk · \(report.duplicates) APFS clones skipped"
        return items.count
    }

    @discardableResult
    func ingestKiooGallery(result: KiooSessionLoadResult) -> KiooGalleryIngestReport {
        if lutEntries.isEmpty {
            lutEntries = LutLibrary.scan()
        }
        let report = KiooGalleryIngester.ingest(
            result: result,
            tagStore: nil,
            photoStore: store,
            lutEntries: lutEntries
        )
        if folderURL == nil {
            folderURL = result.mediaDir
        }
        var merged = items
        var indexByName: [String: Int] = [:]
        for (idx, existing) in merged.enumerated() {
            indexByName[existing.name.lowercased()] = idx
        }
        for incoming in report.photoItems {
            if let idx = indexByName[incoming.name.lowercased()] {
                merged[idx] = incoming
            } else {
                indexByName[incoming.name.lowercased()] = merged.count
                merged.append(incoming)
            }
        }
        items = merged
        if selectedID == nil, let first = items.first {
            setSelected(first)
        } else if let selected = selectedItem {
            recipe = store.recipe(for: selected.url)
            refreshPreview(debounce: false)
        }
        lastAction = "kioo_gallery_ingest"
        lastCount = report.photoItems.count
        status = report.summary
        return report
    }

    @discardableResult
    func relinkProxies(originalsFolder: URL, session: KiooSessionInfo? = nil) -> KiooRelinkReport {
        let asMedia: [MediaItem] = items.map { p in
            MediaItem(
                url: p.url,
                kind: .photo,
                captureDate: p.capturedAt,
                session: session?.sessionName ?? "",
                aspect: MediaPoolOrganizer.aspectLabel(width: Double(p.width), height: Double(p.height)),
                lens: nil,
                rating: p.rating,
                colorTag: p.colorTag,
                capturedTzOffset: p.capturedTzOffset,
                location: p.location,
                customLabel: p.customLabel,
                lookRecipe: p.lookRecipe,
                voiceNoteFile: p.voiceNoteFile,
                voiceStudioPreset: p.voiceStudioPreset,
                proxyURL: p.proxyURL
            )
        }
        let res = KiooProxyRelinker.relinkGallery(
            items: asMedia,
            originalsFolder: originalsFolder,
            session: session,
            tagStore: nil,
            photoStore: store
        )
        var updatedPhotos: [PhotoItem] = []
        updatedPhotos.reserveCapacity(items.count)
        for (old, relinked) in zip(items, res.items) {
            var next = old
            next.url = relinked.url
            next.name = relinked.name
            next.proxyURL = relinked.proxyURL
            updatedPhotos.append(next)
        }
        items = updatedPhotos
        if let selected = selectedItem {
            recipe = store.recipe(for: selected.url)
            refreshPreview(debounce: false)
        }
        lastAction = "kioo_photo_relink"
        lastCount = res.report.relinked
        status = "Photo relink: \(res.report.summary)"
        return res.report
    }

    func setSelected(_ item: PhotoItem) {
        selectedID = item.id
        recipe = store.recipe(for: item.url)
        refreshPreview(debounce: false)
    }

    @discardableResult
    func select(index: Int) -> Bool {
        guard items.indices.contains(index) else { return false }
        setSelected(items[index])
        return true
    }

    @discardableResult
    func select(name: String) -> Bool {
        let needle = name.lowercased()
        if let item = items.first(where: {
            $0.name.lowercased() == needle
                || $0.url.deletingPathExtension().lastPathComponent.lowercased() == needle
        }) {
            setSelected(item)
            return true
        }
        return false
    }

    func stepSelection(_ delta: Int) {
        let list = filter == .all ? items : filteredItems
        guard !list.isEmpty else { return }
        let current = list.firstIndex { $0.id == selectedID } ?? 0
        let next = min(max(current + delta, 0), list.count - 1)
        setSelected(list[next])
    }

    // MARK: Recipe edits

    func commitRecipe(debounce: Bool = true) {
        guard let item = selectedItem else { return }
        store.setRecipe(recipe, for: item.url)
        refreshPreview(debounce: debounce)
    }

    private func syncKiooAdjustFromGrade() {
        guard recipe.useKiooBrightnessCurve == true else { return }
        var adjust = recipe.kiooAdjust ?? KiooLabEditParams()
        adjust.contrast = Double(recipe.grade.contrast)
        adjust.brightness = min(max(Double(recipe.grade.exposure / 3.0 * 100.0), -100), 100)
        adjust.saturation = Double(recipe.grade.saturation)
        adjust.hue = Double(recipe.grade.hue)
        adjust.temperature = Double(recipe.grade.temperature)
        adjust.tint = Double(recipe.grade.tint)
        recipe.kiooAdjust = adjust
    }

    func setGrade(_ keyPath: WritableKeyPath<GradeSettings, Float>, _ value: Float) {
        recipe.grade[keyPath: keyPath] = value
        syncKiooAdjustFromGrade()
        commitRecipe()
    }

    func setGradeValue(_ name: String, _ value: Float) -> Bool {
        switch name {
        case "lut_strength": recipe.grade.lutStrength = value
        case "temperature": recipe.grade.temperature = value
        case "tint": recipe.grade.tint = value
        case "exposure": recipe.grade.exposure = value
        case "shadows": recipe.grade.shadows = value
        case "highlights": recipe.grade.highlights = value
        case "contrast": recipe.grade.contrast = value
        case "saturation": recipe.grade.saturation = value
        default: return false
        }
        syncKiooAdjustFromGrade()
        commitRecipe()
        return true
    }

    func resetGrade() {
        recipe.grade = GradeSettings()
        recipe.lutPath = nil
        recipe.kiooAdjust = nil
        recipe.useKiooBrightnessCurve = nil
        commitRecipe(debounce: false)
    }

    func setKiooFilmEffects(_ mutate: (inout KiooFilmEditEffects) -> Void) {
        var fx = recipe.kiooFilmEffects ?? KiooFilmEditEffects()
        mutate(&fx)
        recipe.kiooFilmEffects = fx
        commitRecipe()
    }

    func setKiooAdjust(_ mutate: (inout KiooLabEditParams) -> Void) {
        var adjust = recipe.kiooAdjust ?? KiooLabEditParams()
        mutate(&adjust)
        recipe.kiooAdjust = adjust
        commitRecipe()
    }

    func setDoubleExposureBlend(_ blend: KiooDoubleExposureBlend) {
        recipe.doubleExposureBlend = blend
        if var fx = recipe.kiooFilmEffects {
            fx.doubleExposureBlend = blend
            recipe.kiooFilmEffects = fx
        }
        commitRecipe(debounce: false)
    }

    func setLUT(_ path: String?) {
        recipe.lutPath = (path?.isEmpty ?? true) ? nil : path
        commitRecipe(debounce: false)
    }

    func setCropAspect(_ aspect: Double?) {
        recipe.cropAspect = aspect
        commitRecipe(debounce: false)
    }

    func rotate(_ delta: Int) {
        recipe.rotationQuarterTurns = ((recipe.rotationQuarterTurns + delta) % 4 + 4) % 4
        commitRecipe(debounce: false)
    }

    func setStraighten(_ value: Double) {
        recipe.straightenDegrees = min(15, max(-15, value))
        commitRecipe()
    }

    func setBorderFrame(_ on: Bool) {
        recipe.borderFrame = on
        commitRecipe(debounce: false)
    }

    func setDoubleExposure(path: String?, opacity: Double? = nil) {
        recipe.doubleExposurePath = (path?.isEmpty ?? true) ? nil : path
        if let opacity { recipe.doubleExposureOpacity = min(1, max(0, opacity)) }
        if recipe.doubleExposurePath == nil {
            if var fx = recipe.kiooFilmEffects {
                fx.doubleExposureFileName = nil
                fx.doubleExposureOpacity = 0
                recipe.kiooFilmEffects = fx
            }
        } else if let path = recipe.doubleExposurePath {
            var fx = recipe.kiooFilmEffects ?? KiooFilmEditEffects()
            fx.doubleExposureFileName = URL(fileURLWithPath: path).lastPathComponent
            fx.doubleExposureOpacity = recipe.doubleExposureOpacity * 100.0
            recipe.kiooFilmEffects = fx
        }
        commitRecipe(debounce: false)
    }

    func chooseDoubleExposure() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.image, .jpeg, .png, .heic, .tiff]
        panel.prompt = "Overlay"
        if panel.runModal() == .OK, let url = panel.url {
            setDoubleExposure(path: url.path)
            status = "Double exposure: \(url.lastPathComponent)"
        }
    }

    func setWipe(fraction: Double? = nil) {
        if let fraction { wipeFraction = min(1, max(0, fraction)) }
        refreshPreview(debounce: true)
    }

    func toggleWipe() {
        showWipe.toggle()
        if showWipe {
            resetPreviewZoom()
        } else {
            abSplit = false
            if abCompare.showingOriginal { abCompare.toggleOriginal() }
        }
        status = showWipe ? "Before/After split — drag line or scroll to move" : "Before/After off"
        refreshPreview(debounce: false)
    }

    func toggleCompare() {
        abCompare.toggleSideBySide()
        compareMode = abCompare.sideBySide
        abSplit = false
        if compareMode {
            showWipe = false
            status = comparePeer() == nil
                ? "Compare: Original vs Graded"
                : "Compare: selected photo next to the next photo"
        } else {
            compareImage = nil
            compareName = ""
            status = "Compare off"
        }
        refreshPreview(debounce: false)
    }

    func toggleABOriginal() {
        abCompare.toggleOriginal()
        compareMode = false
        abSplit = abCompare.showingOriginal
        if abSplit {
            showWipe = true
            wipeFraction = 0.5
            resetPreviewZoom()
            compareImage = nil
            compareName = ""
            status = "A/B split: Original | Graded — drag line or scroll to move"
        } else {
            showWipe = false
            status = "A/B split off"
        }
        refreshPreview(debounce: false)
    }

    func setABHoldOriginal(_ holding: Bool) {
        if holding {
            resumeABSplit = abSplit
            abSplit = false
            showWipe = false
            abCompare.setHoldOriginal(true)
            compareMode = false
            compareImage = nil
            compareName = ""
            status = "A/B Hold: Original"
        } else {
            abCompare.setHoldOriginal(false)
            compareMode = false
            if resumeABSplit {
                abSplit = true
                showWipe = true
                abCompare.showingOriginal = true
                status = "A/B split: Original | Graded"
            } else {
                abSplit = false
                showWipe = false
                status = "A/B: Graded"
            }
            resumeABSplit = false
        }
        refreshPreview(debounce: false)
    }

    func setPreviewZoom(_ value: Double) {
        guard !(showWipe || abSplit) else { return }
        previewZoom = min(8, max(1, value))
        if previewZoom <= 1.001 {
            previewPanX = 0
            previewPanY = 0
        }
    }

    func adjustPreviewZoom(by delta: Double, fine: Bool = false) {
        setPreviewZoom(previewZoom * pow(1.06, delta * (fine ? 0.2 : 1.0)))
    }

    func resetPreviewZoom() {
        previewZoom = 1
        previewPanX = 0
        previewPanY = 0
    }

    func setPreviewPan(x: Double, y: Double) {
        guard previewZoom > 1.001 else {
            previewPanX = 0
            previewPanY = 0
            return
        }
        let limit = 700.0
        previewPanX = min(max(x, -limit), limit)
        previewPanY = min(max(y, -limit), limit)
    }

    func cycleLUT(delta: Double) {
        guard !lutEntries.isEmpty else { return }
        let current = recipe.lutPath.flatMap { path in
            lutEntries.firstIndex(where: { $0.url.path == path })
        }
        let dir = delta > 0 ? 1 : -1
        let next = current.map { ($0 + dir + lutEntries.count) % lutEntries.count } ?? 0
        setLUT(lutEntries[next].url.path)
        status = "LUT: \(lutEntries[next].name)"
    }

    func setGridColumns(_ columns: Int) {
        gridColumns = GalleryGridDensity.clampColumns(columns)
    }

    private func comparePeer() -> PhotoItem? {
        let list = filteredItems
        guard list.count > 1, let selectedID,
              let index = list.firstIndex(where: { $0.id == selectedID }) else { return nil }
        return list[(index + 1) % list.count]
    }

    func refreshPreview(debounce: Bool = true) {
        previewGeneration += 1
        let generation = previewGeneration
        previewTask?.cancel()
        guard let item = selectedItem else {
            preview = nil
            previewPixelSize = "—"
            scopeData = nil
            scopeRawData = nil
            compareImage = nil
            compareName = ""
            return
        }
        let url = item.url
        let baseRecipe = recipe
        let displayRecipe = (abCompare.showingOriginal && !showWipe)
            ? abCompare.effectiveRecipe(from: baseRecipe)
            : baseRecipe
        let wipe = (showWipe || abSplit) ? wipeFraction : nil
        let renderer = self.renderer
        let isSideBySide = compareMode
        let peer = isSideBySide ? comparePeer() : nil
        previewTask = Task { [weak self] in
            if debounce { try? await Task.sleep(nanoseconds: 35_000_000) }
            if Task.isCancelled { return }
            let output = await Task.detached(priority: .userInitiated) {
                () -> (preview: CGImage?, post: ScopeData?, raw: ScopeData?, peer: CGImage?) in
                var preview = renderer.render(url: url, recipe: displayRecipe, maxDimension: 1200, wipeFraction: wipe)
                if displayRecipe.borderFrame, let rendered = preview {
                    preview = PhotoBorderFrame.addBorder(
                        to: rendered,
                        metadata: PhotoStudio.exifMetadata(for: url) ?? ExifMetadata(),
                        file: url.lastPathComponent
                    ) ?? rendered
                }
                let gradedSmall = renderer.render(url: url, recipe: baseRecipe, maxDimension: 640)
                let rawSmall = renderer.renderRaw(url: url, recipe: baseRecipe, maxDimension: 640)
                let post = gradedSmall.flatMap { FrameAnalysis.analyze(image: $0) }
                let pre = rawSmall.flatMap { FrameAnalysis.analyze(image: $0) }
                let peerImage: CGImage?
                if let peer {
                    peerImage = renderer.renderRaw(url: peer.url, recipe: PhotoRecipe(), maxDimension: 640)
                } else if isSideBySide {
                    peerImage = rawSmall
                } else {
                    peerImage = nil
                }
                return (preview, post, pre, peerImage)
            }.value
            guard !Task.isCancelled, let self, generation == self.previewGeneration else { return }
            self.preview = output.preview
            self.previewPixelSize = output.preview.map { "\($0.width)×\($0.height)" } ?? "—"
            self.scopeData = output.post
            self.scopeRawData = output.raw
            self.compareImage = output.peer
            self.compareName = peer?.name ?? (isSideBySide ? "Original" : "")
        }
    }

    // MARK: Culling, copy/paste look, auto WB, EXIF audit

    private func updateRating(_ rating: MediaRating, at index: Int) {
        guard items.indices.contains(index) else { return }
        var copy = items
        copy[index].rating = rating
        items = copy
        store.setRating(rating, for: copy[index].url)
    }

    @discardableResult
    func cullSelected(_ rating: MediaRating) -> Bool {
        guard let item = selectedItem, let index = items.firstIndex(where: { $0.id == item.id }) else {
            return false
        }
        updateRating(rating, at: index)
        lastAction = "cull"
        lastCount = 1
        status = "\(item.name): \(rating.title)"
        return true
    }

    @discardableResult
    func cull(names: [String], rating: MediaRating) -> Int {
        var count = 0
        let wanted = Set(names.map { $0.lowercased() })
        for (index, item) in items.enumerated() where wanted.contains(item.name.lowercased())
            || wanted.contains(item.url.deletingPathExtension().lastPathComponent.lowercased()) {
            updateRating(rating, at: index)
            count += 1
        }
        lastAction = "cull"
        lastCount = count
        status = "Culled \(count) photo(s) as \(rating.title)"
        return count
    }

    func copyLook() {
        guard selectedItem != nil else { return }
        copiedLook = CopiedPhotoLook(grade: recipe.grade, lutPath: recipe.lutPath)
        lastAction = "copy_grade"
        status = "Copied look from \(selectedItem?.name ?? "photo")"
    }

    @discardableResult
    func pasteLook(names: [String]? = nil, mode: String? = nil) -> Int {
        guard let look = copiedLook else {
            status = "Copy a look first"
            return 0
        }
        let targets: [PhotoItem]
        if let names {
            let wanted = Set(names.map { $0.lowercased() })
            targets = items.filter {
                wanted.contains($0.name.lowercased())
                    || wanted.contains($0.url.deletingPathExtension().lastPathComponent.lowercased())
            }
        } else if mode == "picks" || (mode == nil && batch.isEmpty) {
            targets = picks
        } else if mode == "all" {
            targets = items
        } else if mode == "batch" {
            targets = items.filter { batch.contains($0.id) }
        } else if let selected = selectedItem {
            targets = [selected]
        } else {
            targets = []
        }
        return applyLook(look, to: targets)
    }

    private func applyLook(_ look: CopiedPhotoLook, to targets: [PhotoItem]) -> Int {
        var count = 0
        for target in targets {
            var r = store.recipe(for: target.url)
            r.grade = look.grade
            r.lutPath = look.lutPath
            store.setRecipe(r, for: target.url)
            if target.id == selectedID { recipe = r }
            count += 1
        }
        lastAction = "paste_grade"
        lastCount = count
        refreshPreview(debounce: false)
        status = "Pasted look to \(count) photo(s)"
        return count
    }

    @discardableResult
    func applyToPicks() -> Int {
        guard selectedItem != nil else { return 0 }
        let look = CopiedPhotoLook(grade: recipe.grade, lutPath: recipe.lutPath)
        let targets = picks
        let count = applyLook(look, to: targets)
        lastAction = "apply_to_picks"
        status = "Applied look to \(count) pick(s)"
        return count
    }

    @discardableResult
    func applyCurrentRecipe(names: [String]? = nil, mode: String? = nil) -> Int {
        let targets: [PhotoItem]
        if let names {
            let wanted = Set(names.map { $0.lowercased() })
            targets = items.filter {
                wanted.contains($0.name.lowercased())
                    || wanted.contains($0.url.deletingPathExtension().lastPathComponent.lowercased())
            }
        } else if mode == "picks" {
            targets = picks
        } else if mode == "all" {
            targets = items
        } else if mode == "batch" {
            targets = items.filter { batch.contains($0.id) }
        } else if let selected = selectedItem {
            targets = [selected]
        } else {
            targets = []
        }
        let snapshot = recipe
        for target in targets { store.setRecipe(snapshot, for: target.url) }
        lastAction = "grade"
        lastCount = targets.count
        status = "Applied recipe to \(targets.count) photo(s)"
        return targets.count
    }

    @discardableResult
    func autoWhiteBalanceSync() -> (temperature: Float, tint: Float)? {
        guard let item = selectedItem,
              let result = renderer.autoWhiteBalance(url: item.url) else {
            status = "Auto-WB needs a readable photo"
            return nil
        }
        recipe.grade.temperature = min(100, max(-100, result.temperature.rounded()))
        recipe.grade.tint = min(100, max(-100, result.tint.rounded()))
        commitRecipe(debounce: false)
        lastAction = "auto_wb"
        status = String(format: "Auto WB · T %+.0f · Tint %+.0f", recipe.grade.temperature, recipe.grade.tint)
        return (recipe.grade.temperature, recipe.grade.tint)
    }

    func metadata(for item: PhotoItem) -> ExifMetadata {
        if let hit = metadataCache[item.name] { return hit }
        let meta = PhotoStudio.exifMetadata(for: item.url) ?? ExifMetadata()
        metadataCache[item.name] = meta
        return meta
    }

    @discardableResult
    func runAudit() -> [String: Int] {
        var issuesByFile: [String: [ExifAuditIssue]] = [:]
        var summary: [String: Int] = [:]
        for item in items {
            let issues = ExifAudit.audit(file: item.name, meta: metadata(for: item))
            if !issues.isEmpty {
                issuesByFile[item.name] = issues
                for issue in issues { summary[issue.code, default: 0] += 1 }
            }
        }
        auditIssues = issuesByFile
        auditSummary = summary
        lastAction = "audit"
        lastCount = issuesByFile.values.reduce(0) { $0 + $1.count }
        let slow = summary["slow_shutter"] ?? 0
        let stuck = summary["stuck_wb"] ?? 0
        let high = summary["high_iso_stopped_down"] ?? 0
        let aspect = summary["non_3_2"] ?? 0
        status = "EXIF audit · \(issuesByFile.count) file(s) flagged · slow \(slow) · WB \(stuck) · high ISO \(high) · aspect \(aspect)"
        return summary
    }

    // MARK: Delivery

    func chooseExportFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Use Folder"
        if panel.runModal() == .OK, let url = panel.url {
            exportFolder = url
        }
    }

    private func targets(names: [String]?, mode: String?) -> [PhotoItem] {
        if let names {
            let wanted = Set(names.map { $0.lowercased() })
            return items.filter {
                wanted.contains($0.name.lowercased())
                    || wanted.contains($0.url.deletingPathExtension().lastPathComponent.lowercased())
            }
        }
        switch mode {
        case "all": return items
        case "batch": return items.filter { batch.contains($0.id) }
        case "selection":
            if let selectedItem { return [selectedItem] }
            return []
        case "picks":
            return picks
        default:
            if !batch.isEmpty { return items.filter { batch.contains($0.id) } }
            if !picks.isEmpty { return picks }
            if let selectedItem { return [selectedItem] }
            return []
        }
    }

    @discardableResult
    func exportBatchAsync(
        formatName: String = "jpeg", to path: String? = nil,
        names: [String]? = nil, mode: String? = nil,
        maxDimension: Int? = nil, quality: Double = 0.9,
        includeEXIF: Bool = false, watermarkText: String? = nil
    ) -> Bool {
        guard !isBusy else { status = "Busy: \(lastAction)"; return false }
        let format = PhotoExportFormat(rawValue: formatName.lowercased()) ?? .jpeg
        let selected = targets(names: names, mode: mode)
        guard !selected.isEmpty else {
            status = "Batch export: no photos selected"
            return false
        }
        let folder = path.map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? exportFolder.appendingPathComponent("Batch", isDirectory: true)
        let urls = selected.map(\.url)
        let store = self.store
        let renderer = self.renderer
        isBusy = true
        progress = 0
        lastAction = "export_batch"
        lastErrors = []
        lastCount = 0
        status = "Exporting \(urls.count) \(format.title) file(s)…"
        Task { [weak self] in
            let outcome = await Task.detached(priority: .userInitiated) {
                PhotoStudioExport.exportBatch(
                    urls: urls, store: store, renderer: renderer, to: folder, format: format,
                    maxDimension: maxDimension, quality: quality,
                    includeEXIF: includeEXIF, watermarkText: watermarkText
                )
            }.value
            guard let self else { return }
            self.isBusy = false
            self.progress = 1
            self.lastCount = outcome.count
            self.lastErrors = outcome.errors
            self.status = "Exported \(outcome.count) \(format.title) file(s) to \(folder.path)"
                + (outcome.errors.isEmpty ? "" : " · \(outcome.errors.count) error(s)")
        }
        return true
    }

    @discardableResult
    func exportCarouselsAsync(
        to path: String? = nil, names: [String]? = nil, mode: String? = nil,
        aspects: [String]? = nil, maxDimension: Int? = 1600
    ) -> Bool {
        guard !isBusy else { status = "Busy: \(lastAction)"; return false }
        let selected = targets(names: names, mode: mode)
        guard !selected.isEmpty else {
            status = "Carousel export: no photos selected"
            return false
        }
        let folder = path.map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? exportFolder.appendingPathComponent("Carousels", isDirectory: true)
        let urls = selected.map(\.url)
        let store = self.store
        let renderer = self.renderer
        isBusy = true
        progress = 0
        lastAction = "export_carousel"
        lastErrors = []
        lastCount = 0
        status = "Exporting carousels (4:5, 1:1, 9:16, 3:2)…"
        Task { [weak self] in
            let outcome = await Task.detached(priority: .userInitiated) {
                PhotoStudioExport.exportCarousels(
                    urls: urls, store: store, renderer: renderer, to: folder,
                    aspectNames: aspects, maxDimension: maxDimension
                )
            }.value
            guard let self else { return }
            self.isBusy = false
            self.progress = 1
            self.lastCount = outcome.count
            self.lastErrors = outcome.errors
            self.status = "Exported \(outcome.count) carousel image(s) to \(folder.path)"
                + (outcome.errors.isEmpty ? "" : " · \(outcome.errors.count) error(s)")
        }
        return true
    }

    @discardableResult
    func exportCubeSync(to path: String? = nil) -> String? {
        guard let item = selectedItem else { return nil }
        let stem = item.url.deletingPathExtension().lastPathComponent
        let target = path.map { URL(fileURLWithPath: $0) }
            ?? exportFolder.appendingPathComponent("Looks", isDirectory: true)
                .appendingPathComponent("\(stem).cube")
        let ok = renderer.exportCube(recipe: recipe, title: "NURU \(stem)", to: target)
        lastAction = "export_cube"
        if ok {
            store.addLookPreset(PhotoLookPreset(
                name: "\(stem) · cube", cubeFile: target.lastPathComponent, grade: recipe.grade
            ))
            lastCount = 1
            status = "Exported \(target.lastPathComponent) · \(target.path)"
            return target.path
        }
        lastErrors = ["Cube export failed"]
        status = "Cube export failed"
        return nil
    }

    @discardableResult
    func cloneAlbumSync(to path: String? = nil, names: [String]? = nil, mode: String? = nil) -> Int {
        let selected = targets(names: names, mode: mode)
        guard !selected.isEmpty else { status = "Clone album: no photos selected"; return 0 }
        let folder = path.map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? exportFolder.appendingPathComponent("Album", isDirectory: true)
        let count = PhotoStudioExport.cloneAlbum(items: selected, to: folder)
        lastAction = "clone_album"
        lastCount = count
        status = "Cloned \(count) photo(s) to \(folder.path)"
        return count
    }

    @discardableResult
    func kiooExportSync(to path: String? = nil) -> (culls: Int, recipes: Int, path: String)? {
        let base = folderURL ?? exportFolder
        let target = path.map { URL(fileURLWithPath: $0) }
            ?? base.appendingPathComponent("kioo_session_v1.json")
        do {
            let result = try PhotoStudioKiooSync.export(items: items, store: store, to: target)
            lastAction = "kioo_export"
            lastCount = result.culls
            status = "Kioo sync export: \(result.culls) culls, \(result.recipes) look recipe(s) → \(target.path)"
            return (result.culls, result.recipes, target.path)
        } catch {
            lastErrors = [error.localizedDescription]
            status = "Kioo sync export failed: \(error.localizedDescription)"
            return nil
        }
    }

    @discardableResult
    func kiooImportSync(path: String) -> (culls: Int, lookPresets: Int)? {
        var copy = items
        do {
            let result = try PhotoStudioKiooSync.importSync(
                from: URL(fileURLWithPath: path), items: &copy, store: store
            )
            items = copy
            if let selected = selectedItem { recipe = store.recipe(for: selected.url) }
            refreshPreview(debounce: false)
            lastAction = "kioo_import"
            lastCount = result.culls
            status = "Kioo sync import: \(result.culls) cull(s), \(result.lookPresets) look recipe(s)"
            return (result.culls, result.lookPresets)
        } catch {
            lastErrors = [error.localizedDescription]
            status = "Kioo sync import failed: \(error.localizedDescription)"
            return nil
        }
    }

    func toggleBatch(_ item: PhotoItem) {
        if batch.contains(item.id) { batch.remove(item.id) } else { batch.insert(item.id) }
        objectWillChange.send()
    }

    // MARK: Command-bus state snapshot

    func recipeSnapshot() -> [String: Any] {
        let g = recipe.grade
        return [
            "lut_strength": g.lutStrength, "temperature": g.temperature, "tint": g.tint,
            "exposure": g.exposure, "shadows": g.shadows, "highlights": g.highlights,
            "contrast": g.contrast, "saturation": g.saturation, "bypass": g.bypass,
            "lut_path": recipe.lutPath ?? "",
            "crop_aspect": recipe.cropAspect ?? NSNull(),
            "rotation": recipe.rotationQuarterTurns,
            "straighten": recipe.straightenDegrees,
            "border_frame": recipe.borderFrame,
            "double_exposure_path": recipe.doubleExposurePath ?? "",
            "double_exposure_opacity": recipe.doubleExposureOpacity,
        ]
    }

    func statePayload() -> [String: Any] {
        var counts: [String: Int] = [:]
        for item in items { counts[item.rating.rawValue, default: 0] += 1 }
        let scope: [String: Any] = [
            "bins": scopeData?.histogram.count ?? 0,
            "el_zones": scopeData?.elZones.count ?? 0,
            "shadow_coverage": scopeData?.shadowCoverage ?? 0,
            "highlight_coverage": scopeData?.highlightCoverage ?? 0,
            "raw_bins": scopeRawData?.histogram.count ?? 0,
            "pre_lut": scopePreLUT,
            "mode": scopeMode.rawValue,
        ]
        return [
            "folder": folderURL?.path ?? "",
            "count": items.count,
            "files_seen": scanFilesSeen,
            "duplicates": scanDuplicates,
            "filtered": filteredItems.count,
            "filter": filter.rawValue,
            "ratings": counts,
            "picks": picks.count,
            "selected": selectedItem?.name ?? "",
            "selected_path": selectedItem?.url.path ?? "",
            "selected_index": selectedItem.flatMap { item in items.firstIndex { $0.id == item.id } } ?? -1,
            "recipe": recipeSnapshot(),
            "preview": preview != nil,
            "preview_pixels": previewPixelSize,
            "compare": compareMode,
            "ab_original": abCompare.showingOriginal,
            "ab_split": abSplit,
            "preview_zoom": previewZoom,
            "grid_columns": gridColumns,
            "compare_name": compareName,
            "compare_preview": compareImage != nil,
            "scope": scope,
            "audit": auditSummary,
            "audit_files": auditIssues.count,
            "busy": isBusy,
            "progress": progress,
            "last_action": lastAction,
            "last_count": lastCount,
            "last_errors": lastErrors,
            "export_folder": exportFolder.path,
            "batch": batch.count,
            "copied_look": copiedLook != nil,
            "has_luts": lutEntries.count,
        ]
    }
}

// MARK: - Sheet

struct PhotoStudioWorkspace: View {
    @ObservedObject var model: PhotoStudioModel
    let palette: NuruPalette
    var onClose: () -> Void
    var externalPreview: Bool = false
    var externalDisplayName: String? = nil
    @FocusState private var keyFocus: Bool
    @State private var pinchBaseColumns: Int?
    @State private var pinchBaseZoom: Double?
    @State private var previewDragStart: (x: Double, y: Double)?
    @State private var holdingAB = false
    @State private var inspectorCollapsed = false

    private var amber: Color { palette.accentAmber }
    private var accentText: Color { palette.accentText }
    private var onAmber: Color { palette.accentOnAmber }
    private var panel: Color { palette.surfacePanel }
    private var rail: Color { palette.surfaceRail }
    private var text: Color { palette.textPrimary }
    private var muted: Color { palette.textMuted }
    // The preview stage stays Film Black in every theme, so its labels use fixed light ink.
    private let stageText = Color(nuruHex: "#F4F1EA")
    private let stageMuted = Color(nuruHex: "#A8A298")

    var body: some View {
        GeometryReader { geo in
            let layout = PhotoWorkspaceLayout.forSize(
                width: Double(geo.size.width),
                height: Double(geo.size.height)
            )
            VStack(spacing: 0) {
                if externalPreview {
                    externalPreviewBody
                } else {
                    HStack(spacing: 0) {
                        photoGrid
                            .frame(width: CGFloat(layout.gridWidth))
                        paneDivider
                        VStack(spacing: 0) {
                            previewStage
                            actionBar
                            NuruHairline(palette: palette)
                            bottomStrip
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        if inspectorCollapsed {
                            paneDivider
                            Button {
                                toggleInspector()
                            } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: "sidebar.right")
                                        .font(.system(size: 12, weight: .semibold))
                                    Text("INSPECTOR")
                                        .font(NuruTypography.mono(size: 8, weight: .bold))
                                        .rotationEffect(.degrees(90))
                                        .fixedSize()
                                        .padding(.top, 12)
                                }
                                .frame(width: 28)
                                .frame(maxHeight: .infinity)
                                .foregroundStyle(accentText)
                                .background(rail.opacity(0.85))
                            }
                            .buttonStyle(.plain)
                            .nuruHoverLabel("Show Photo Inspector", shortcut: "⌥⌘]", palette: palette)
                            .accessibilityLabel("Show photo inspector")
                        } else {
                            paneDivider
                            inspector
                                .frame(width: CGFloat(layout.inspectorWidth))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .animation(.easeInOut(duration: 0.18), value: inspectorCollapsed)
                }
                NuruHairline(palette: palette)
                footer(compact: layout.compact)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .background(palette.canvasBg)
        .foregroundStyle(text)
        .tint(palette.accentAmber)
        .focusable()
        .focusEffectDisabled()
        .focused($keyFocus)
        .onAppear {
            model.openDefaultIfNeeded()
            keyFocus = true
        }
        .onKeyPress { press in
            handleKey(press)
        }
        .onReceive(NotificationCenter.default.publisher(for: .nuruToggleRightDrawer)) { _ in
            toggleInspector()
        }
    }

    private var externalPreviewBody: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "display.2")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(accentText)
                Text("STAGE + FILMSTRIP ON \(externalDisplayName ?? "DISPLAY 2").uppercased()")
                    .font(NuruTypography.mono(size: 9, weight: .bold))
                    .foregroundStyle(accentText)
                Spacer(minLength: 6)
                Text("INSPECTOR · PRIMARY DISPLAY")
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(muted)
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(rail)
            NuruHairline(palette: palette)
            actionBar
            NuruHairline(palette: palette)
            inspector
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            NuruHairline(palette: palette)
            bottomStrip
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func toggleInspector() {
        withAnimation(.easeInOut(duration: 0.18)) {
            inspectorCollapsed.toggle()
        }
        keyFocus = true
    }

    private var paneDivider: some View {
        Rectangle()
            .fill(palette.borderHairline)
            .frame(width: 1)
            .frame(maxHeight: .infinity)
    }

    private func handleKey(_ press: KeyPress) -> KeyPress.Result {
        // Leave Command/Option/Control shortcuts to AppKit menus and the shell
        // monitor so global shortcuts (copy, paste, export, window controls) work.
        if press.modifiers.contains(.command) || press.modifiers.contains(.option)
            || press.modifiers.contains(.control) {
            return .ignored
        }
        let ch = press.characters.lowercased()
        switch ch {
        case "p": model.cullSelected(.circle); return .handled
        case "k": model.cullSelected(.keep); return .handled
        case "x": model.cullSelected(.ng); return .handled
        case "u": model.cullSelected(.unrated); return .handled
        case "b": model.toggleWipe(); return .handled
        case "\\": model.toggleABOriginal(); return .handled
        case "c": model.copyLook(); return .handled
        case "v": model.pasteLook(mode: "selection"); return .handled
        default: break
        }
        switch press.key {
        case .leftArrow: model.stepSelection(-1); return .handled
        case .rightArrow: model.stepSelection(1); return .handled
        case .escape: onClose(); return .handled
        default: return .ignored
        }
    }

    // MARK: Grid

    private var photoGrid: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(NuruL10n.t("Photo Studio").uppercased())
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.7)
                        .foregroundStyle(accentText)
                    Text(model.folderURL?.lastPathComponent ?? NuruL10n.t("No folder"))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(muted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 4)
                Button(NuruL10n.t("Choose Folder…")) { model.chooseFolder() }
                    .controlSize(.mini)
                    .lineLimit(1)
                    .nuruHoverLabel("Choose Photo Folder", palette: palette)
            }
            .padding(.horizontal, 10)
            .frame(height: 36)
            .background(panel)
            NuruHairline(palette: palette)
            HStack(spacing: 6) {
                Picker("Filter", selection: $model.filter) {
                    ForEach(PhotoFilter.allCases) { f in
                        Text(f.rawValue).tag(f)
                    }
                }
                .labelsHidden()
                .controlSize(.small)
                .frame(width: 110)
                Spacer()
                Text("\(model.filteredItems.count) / \(model.items.count)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(muted)
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            HStack(spacing: 5) {
                Button {
                    model.setGridColumns(model.gridColumns + 1)
                } label: {
                    Image(systemName: "minus.magnifyingglass")
                        .font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .foregroundStyle(muted)
                .disabled(model.gridColumns >= GalleryGridDensity.maxColumns)
                .nuruHoverLabel("More Columns", palette: palette)
                .accessibilityLabel("More columns")

                NuruScrubber(
                    value: Binding(
                        get: { Double(GalleryGridDensity.maxColumns + GalleryGridDensity.minColumns - model.gridColumns) },
                        set: { model.setGridColumns(GalleryGridDensity.maxColumns + GalleryGridDensity.minColumns - Int($0.rounded())) }
                    ),
                    range: Double(GalleryGridDensity.minColumns)...Double(GalleryGridDensity.maxColumns),
                    defaultValue: 4,
                    step: 1,
                    palette: palette
                )
                .frame(width: 96)
                .accessibilityLabel("Grid density")

                Button {
                    model.setGridColumns(model.gridColumns - 1)
                } label: {
                    Image(systemName: "plus.magnifyingglass")
                        .font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .foregroundStyle(muted)
                .disabled(model.gridColumns <= GalleryGridDensity.minColumns)
                .nuruHoverLabel("Fewer Columns", palette: palette)
                .accessibilityLabel("Fewer columns")

                Text("\(model.gridColumns)×")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(muted)
                    .frame(width: 18, alignment: .trailing)
            }
            .padding(.horizontal, 10)
            .frame(height: 24)
            if model.items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 28))
                        .foregroundStyle(amber.opacity(0.8))
                    Text("No photos yet")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Choose a Lumix shoot folder (JPG, HEIC, PNG, TIFF or RAW).")
                        .font(.system(size: 10))
                        .foregroundStyle(muted)
                        .multilineTextAlignment(.center)
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let columns = Array(
                    repeating: GridItem(.flexible(), spacing: 6),
                    count: GalleryGridDensity.clampColumns(model.gridColumns)
                )
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(model.filteredItems) { item in
                            PhotoThumbCell(
                                item: item,
                                selected: item.id == model.selectedID,
                                batch: model.batch.contains(item.id),
                                amber: amber
                            ) {
                                model.setSelected(item)
                                keyFocus = true
                            } onBatch: {
                                model.toggleBatch(item)
                            } onCull: { rating in
                                if let index = model.items.firstIndex(where: { $0.id == item.id }) {
                                    var copy = model.items
                                    copy[index].rating = rating
                                    model.items = copy
                                    model.store.setRating(rating, for: item.url)
                                }
                            }
                        }
                    }
                    .padding(8)
                }
                .simultaneousGesture(
                    MagnificationGesture()
                        .onChanged { value in
                            if pinchBaseColumns == nil { pinchBaseColumns = model.gridColumns }
                            let base = pinchBaseColumns ?? model.gridColumns
                            model.setGridColumns(
                                GalleryGridDensity.columnsForPinch(baseColumns: base, magnification: Double(value))
                            )
                        }
                        .onEnded { _ in
                            pinchBaseColumns = nil
                        }
                )
            }
        }
        .background(panel)
    }

    // MARK: Preview

    private var previewStage: some View {
        ZStack {
            palette.stageBg
            if model.compareMode, let image = model.preview, let peer = model.compareImage {
                let singlePhotoCompare = model.compareName == "Original"
                HStack(spacing: 6) {
                    if singlePhotoCompare {
                        comparePane("A · ORIGINAL", name: model.selectedItem?.name ?? "", image: peer)
                        comparePane("B · GRADED", name: model.selectedItem?.name ?? "", image: image)
                    } else {
                        comparePane("A · SELECTED", name: model.selectedItem?.name ?? "", image: image)
                        comparePane("B · NEXT", name: model.compareName, image: peer)
                    }
                }
                .padding(10)
            } else if let image = model.preview {
                let splitActive = model.showWipe || model.abSplit
                GeometryReader { geo in
                    ZStack {
                        Image(decorative: image, scale: 1)
                            .resizable()
                            .scaledToFit()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .scaleEffect(model.previewZoom)
                            .offset(x: model.previewPanX, y: model.previewPanY)
                            .clipped()
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture(minimumDistance: 1)
                                    .onChanged { value in
                                        guard !splitActive, model.previewZoom > 1.01 else { return }
                                        if previewDragStart == nil {
                                            previewDragStart = (model.previewPanX, model.previewPanY)
                                        }
                                        let start = previewDragStart ?? (model.previewPanX, model.previewPanY)
                                        model.setPreviewPan(
                                            x: start.0 + Double(value.translation.width),
                                            y: start.1 + Double(value.translation.height)
                                        )
                                        keyFocus = true
                                    }
                                    .onEnded { _ in previewDragStart = nil }
                            )
                            .onTapGesture(count: 2) {
                                model.resetPreviewZoom()
                                keyFocus = true
                            }
                        if splitActive {
                            SplitDividerOverlay(fraction: Binding(
                                get: { model.wipeFraction },
                                set: { model.setWipe(fraction: $0) }
                            ))
                        }
                    }
                    .overlay(alignment: .topLeading) {
                        if splitActive {
                            badge(model.abSplit ? "A · ORIGINAL" : "RAW · BEFORE").padding(10)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if splitActive {
                            badge(model.abSplit ? "B · GRADED" : "GRADE + LUT · AFTER").padding(10)
                        }
                    }
                    .simultaneousGesture(
                        MagnificationGesture()
                            .onChanged { value in
                                if pinchBaseZoom == nil { pinchBaseZoom = model.previewZoom }
                                let base = pinchBaseZoom ?? model.previewZoom
                                model.setPreviewZoom(base * Double(value))
                                keyFocus = true
                            }
                            .onEnded { _ in pinchBaseZoom = nil }
                    )
                    .scrollWheelAdjust { dx, dy, flags in
                        let delta = ScrollWheelMath.dominant(dx: dx, dy: dy)
                        guard abs(delta) > 0.0001 else { return false }
                        if model.showWipe || model.abSplit {
                            model.setWipe(fraction: ScrollWheelMath.splitFraction(
                                value: model.wipeFraction,
                                delta: delta,
                                fine: flags.contains(.option),
                                coarse: flags.contains(.shift)
                            ))
                            model.status = String(format: "A/B split %.0f%%", model.wipeFraction * 100)
                        } else {
                            model.adjustPreviewZoom(by: delta, fine: flags.contains(.option))
                        }
                        keyFocus = true
                        return true
                    }
                }
                .clipped()
                .padding(10)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "camera.aperture")
                        .font(.system(size: 40))
                        .foregroundStyle(amber.opacity(0.75))
                    Text(model.items.isEmpty ? "Choose a shoot folder" : "Loading preview…")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(stageText)
                    if let item = model.selectedItem {
                        Text("\(item.name) · \(item.width)×\(item.height) · \(ByteCountFormatter.string(fromByteCount: item.fileSize, countStyle: .file))")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(stageMuted)
                            .lineLimit(1)
                    }
                }
            }
            VStack {
                Spacer()
                HStack(spacing: 8) {
                    if let item = model.selectedItem {
                        Text("\(item.name) · \(model.previewPixelSize)")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Color.black.opacity(0.62))
                            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                    }
                    Spacer()
                    if model.showWipe || model.abSplit {
                        let label = model.abSplit ? "A/B" : "Wipe"
                        Text("\(label) \(Int(model.wipeFraction * 100))%")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Color.black.opacity(0.62))
                            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                    }
                    if model.previewZoom > 1.01 {
                        Text(String(format: "Zoom %.1f×", model.previewZoom))
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Color.black.opacity(0.62))
                            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                    }
                }
                .padding(10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onTapGesture { keyFocus = true }
    }

    private func badge(_ s: String) -> some View {
        Text(s)
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .padding(.horizontal, 6).padding(.vertical, 3)
            .background(Color.black.opacity(0.70))
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
    }

    private func comparePane(_ label: String, name: String, image: CGImage) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                badge(label)
                Text(name)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(stageMuted)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black)
        }
    }

    // MARK: Actions

    private var actionBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                actionButton("P Pick", hoverTitle: "Pick", shortcut: "P", active: model.selectedItem?.rating == .circle) {
                    model.cullSelected(.circle); keyFocus = true
                }
                actionButton("K Keep", hoverTitle: "Keep", shortcut: "K", active: model.selectedItem?.rating == .keep) {
                    model.cullSelected(.keep); keyFocus = true
                }
                actionButton("X Reject", hoverTitle: "Reject", shortcut: "X", active: model.selectedItem?.rating == .ng) {
                    model.cullSelected(.ng); keyFocus = true
                }
                actionButton("U", hoverTitle: "Unrate", shortcut: "U", active: false) { model.cullSelected(.unrated); keyFocus = true }
                Spacer(minLength: 4)
                actionButton(model.abSplit ? "A/B Line" : "A/B", hoverTitle: "A/B Split", shortcut: "\\", active: model.abSplit) {
                    model.toggleABOriginal()
                    keyFocus = true
                }
                holdABButton
                actionButton(inspectorCollapsed ? "Show Inspector" : "Hide Inspector", hoverTitle: "Toggle Inspector", shortcut: "⌥⌘]", active: !inspectorCollapsed) {
                    toggleInspector()
                }
            }
            PhotoActionFlowLayout(spacing: 6) {
                actionButton(model.showWipe ? "Wipe ON" : "Before/After", hoverTitle: "Before / After Wipe", shortcut: "B", active: model.showWipe) {
                    model.toggleWipe()
                    keyFocus = true
                }
                actionButton("Compare", hoverTitle: "Compare Mode", active: model.compareMode) {
                    model.toggleCompare()
                    keyFocus = true
                }
                actionButton("Copy Look", hoverTitle: "Copy Look", shortcut: "C", active: false) { model.copyLook(); keyFocus = true }
                actionButton("Paste Look", hoverTitle: "Paste Look", shortcut: "V", active: false) { model.pasteLook(mode: "selection"); keyFocus = true }
                actionButton("Apply to Picks", hoverTitle: "Apply Look to Picks", active: false) { model.applyToPicks(); keyFocus = true }
                actionButton("Auto WB", hoverTitle: "Auto White Balance", active: false) { model.autoWhiteBalanceSync(); keyFocus = true }
                actionButton("Audit EXIF", hoverTitle: "Audit EXIF", active: !model.auditIssues.isEmpty) { model.runAudit(); keyFocus = true }
            }
            if model.showWipe || model.abSplit {
                NuruScrubber(
                    value: Binding(
                        get: { model.wipeFraction },
                        set: { model.setWipe(fraction: $0) }
                    ),
                    range: 0...1,
                    defaultValue: 0.5,
                    palette: palette
                )
                .frame(width: 140)
                .accessibilityLabel(model.abSplit ? "A/B split position" : "Wipe position")
                .accessibilityValue("\(Int(model.wipeFraction * 100))%")
                .help("Scroll wheel or drag to move the split line · double-click to centre")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(rail.opacity(0.92))
    }

    private var holdABButton: some View {
        Image(systemName: holdingAB ? "eye.slash.fill" : "eye")
            .font(.system(size: 10, weight: .semibold))
            .padding(.horizontal, 6).padding(.vertical, 5)
            .background(holdingAB ? amber : Color.white.opacity(0.08))
            .foregroundStyle(holdingAB ? onAmber : text)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
            .nuruHoverLabel("Peek Original", palette: palette)
            .accessibilityLabel("Peek original, press and hold")
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !holdingAB {
                            holdingAB = true
                            model.setABHoldOriginal(true)
                            keyFocus = true
                        }
                    }
                    .onEnded { _ in
                        holdingAB = false
                        model.setABHoldOriginal(false)
                    }
            )
    }

    private func actionButton(
        _ title: String, hoverTitle: String? = nil, shortcut: String? = nil,
        active: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .buttonStyle(.plain)
        .font(.system(size: 10, weight: .semibold))
        .padding(.horizontal, 7).padding(.vertical, 4)
        .background(active ? amber : Color.white.opacity(0.08))
        .foregroundStyle(active ? onAmber : text)
        .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
        .nuruHoverLabel(hoverTitle ?? title, shortcut: shortcut, palette: palette)
    }

    // MARK: Bottom strip

    private var bottomStrip: some View {
        HStack(spacing: 8) {
            Text("P/K/X cull · ←/→ browse · \\ A/B line · B wipe · C/V look · wheel zoom/split")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(muted)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            if model.isBusy {
                ProgressView().controlSize(.mini)
                Text("Working…")
                    .font(.system(size: 10))
                    .foregroundStyle(accentText)
            }
            if model.lastCount > 0 {
                Text("\(model.lastAction): \(model.lastCount)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(muted)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(rail.opacity(0.65))
    }

    // MARK: Inspector

    private var inspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                exifSection
                gradeSection
                filmEffectsSection
                framingSection
                doubleExposureSection
                scopesSection
                deliverySection
            }
            .padding(12)
        }
        .background(panel)
    }

    private var exifSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            sectionTitle("Shot & EXIF", trailing: model.selectedItem.map { "\($0.rating.title) · \(Int($0.fileSize / 1024)) KB" } ?? "")
            if let item = model.selectedItem {
                let meta = model.metadata(for: item)
                exifLine(meta.camera ?? "Camera —", value: meta.lens ?? "Lens —")
                exifLine("\(meta.focalText) · \(meta.apertureText)", value: "\(meta.shutterText) · \(meta.isoText)")
                exifLine("\(meta.width)×\(meta.height) · \(meta.aspectLabel)", value: meta.whiteBalanceManual ? "WB manual" : "WB auto/unknown")
                if meta.captureDate != nil {
                    Text(meta.captureDate ?? "").font(.system(size: 10, design: .monospaced)).foregroundStyle(muted)
                }
                if model.selectedIssues.isEmpty {
                    Text("No EXIF audit flags for this photo.")
                        .font(.system(size: 10))
                        .foregroundStyle(muted)
                } else {
                    ForEach(model.selectedIssues) { issue in
                        HStack(alignment: .top, spacing: 5) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 9))
                                .foregroundStyle(accentText)
                            Text(issue.summary)
                                .font(.system(size: 10))
                                .foregroundStyle(accentText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                if let item = model.selectedItem, item.rating != .unrated {
                    Text("Audit total: \(model.auditIssues.values.reduce(0) { $0 + $1.count }) flag(s) in \(model.auditIssues.count) file(s)")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(muted)
                }
            } else {
                Text("Select a photo to see its camera data.")
                    .font(.system(size: 10))
                    .foregroundStyle(muted)
            }
        }
    }

    private func exifLine(_ left: String, value: String) -> some View {
        HStack(spacing: 4) {
            Text(left).font(.system(size: 10, weight: .medium)).lineLimit(1)
            Spacer()
            Text(value).font(.system(size: 10, design: .monospaced)).foregroundStyle(muted).lineLimit(1)
        }
    }

    private var gradeSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Look & Grade", trailing: model.hasLUTLabel)
            HStack(spacing: 6) {
                Text("LUT").font(.system(size: 10, weight: .semibold)).foregroundStyle(muted).frame(width: 68, alignment: .leading)
                Picker("LUT", selection: Binding(
                    get: { model.recipe.lutPath ?? "" },
                    set: { model.setLUT($0.isEmpty ? nil : $0) }
                )) {
                    Text("None").tag("")
                    let groups = LutLibrary.groupedWithPinned(model.lutEntries)
                    if let pinned = groups.first(where: { $0.category == "Pinned" }) {
                        Section("Pinned") {
                            ForEach(pinned.entries) { entry in
                                Text("★ \(entry.name)")
                                    .tag(entry.url.path)
                            }
                        }
                    }
                    ForEach(groups.filter { $0.category != "Pinned" }) { group in
                        Section(group.category) {
                            ForEach(group.entries) { entry in
                                Text(entry.name).tag(entry.url.path)
                            }
                        }
                    }
                }
                .labelsHidden()
                .controlSize(.mini)
                .frame(maxWidth: .infinity)
            }
            .scrollWheelAdjust { dx, dy, _ in
                let delta = ScrollWheelMath.dominant(dx: dx, dy: dy)
                guard abs(delta) > 0.0001 else { return false }
                model.cycleLUT(delta: delta)
                return true
            }
            .help("Scroll wheel to cycle LUTs")
            gradeSlider("LUT strength", keyPath: \.lutStrength, range: 0...1, format: "%.2f", defaultValue: 1)
            gradeSlider("Temperature", keyPath: \.temperature, range: -100...100, format: "%+.0f")
            gradeSlider("Tint", keyPath: \.tint, range: -100...100, format: "%+.0f")
            gradeSlider("Exposure", keyPath: \.exposure, range: -3...3, format: "%+.2f")
            gradeSlider("Shadows", keyPath: \.shadows, range: -100...100, format: "%+.0f")
            gradeSlider("Highlights", keyPath: \.highlights, range: -100...100, format: "%+.0f")
            gradeSlider("Contrast", keyPath: \.contrast, range: -100...100, format: "%+.0f")
            gradeSlider("Saturation", keyPath: \.saturation, range: -100...100, format: "%+.0f")
            Button("Reset grade") {
                model.resetGrade()
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(accentText)
        }
    }

    private func gradeSlider(
        _ title: String, keyPath: WritableKeyPath<GradeSettings, Float>,
        range: ClosedRange<Double>, format: String, defaultValue: Double = 0
    ) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(muted)
                .frame(width: 68, alignment: .leading)
            NuruScrubber(
                value: Binding(
                    get: { Double(model.recipe.grade[keyPath: keyPath]) },
                    set: { model.setGrade(keyPath, Float($0)) }
                ),
                range: range,
                defaultValue: defaultValue,
                palette: palette
            )
            .accessibilityLabel(title)
            .accessibilityValue(String(format: format, model.recipe.grade[keyPath: keyPath]))
            .help("Scroll wheel or drag to adjust · Shift coarse · Option fine · double-click to reset")
            Text(String(format: format, model.recipe.grade[keyPath: keyPath]))
                .font(.system(size: 9, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(muted)
                .frame(width: 38, alignment: .trailing)
        }
    }

    private var filmEffectsSection: some View {
        let fx = model.recipe.kiooFilmEffects ?? KiooFilmEditEffects()
        return VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Film Effects", trailing: fx.blurKind == .none ? "Kioo FX" : fx.blurKind.label)
            filmSlider("Grain", value: Double(fx.grain), range: 0...100, format: "%.0f") { value in
                model.setKiooFilmEffects { $0.grain = value }
            }
            filmSlider("Fade", value: Double(model.recipe.kiooAdjust?.fade ?? 0), range: 0...100, format: "%.0f") { value in
                model.setKiooAdjust { $0.fade = value }
            }
            filmSlider("Adj grain", value: Double(model.recipe.kiooAdjust?.grain ?? 0), range: 0...100, format: "%.0f") { value in
                model.setKiooAdjust { $0.grain = value }
            }
            filmSlider("Halation", value: Double(fx.halation), range: 0...100, format: "%.0f") { value in
                model.setKiooFilmEffects { $0.halation = value }
            }
            filmSlider("Glow", value: Double(fx.glow), range: 0...100, format: "%.0f") { value in
                model.setKiooFilmEffects { $0.glow = value }
            }
            filmSlider("Relight", value: Double(fx.relight), range: -50...100, format: "%+.0f") { value in
                model.setKiooFilmEffects { $0.relight = value }
            }
            HStack(spacing: 6) {
                Text("Blur")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(muted)
                    .frame(width: 68, alignment: .leading)
                Picker("Blur", selection: Binding(
                    get: { fx.blurKind },
                    set: { kind in model.setKiooFilmEffects { $0.blurKind = kind } }
                )) {
                    ForEach(KiooFilmBlurKind.allCases, id: \.self) { kind in
                        Text(kind.label).tag(kind)
                    }
                }
                .labelsHidden()
                .controlSize(.mini)
                .frame(maxWidth: .infinity)
            }
            filmSlider("Blur amount", value: Double(fx.blurAmount), range: 0...100, format: "%.0f") { value in
                model.setKiooFilmEffects { $0.blurAmount = value }
            }
            HStack(spacing: 6) {
                Text("Mask")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(muted)
                    .frame(width: 68, alignment: .leading)
                Picker("Mask", selection: Binding(
                    get: { fx.maskScope },
                    set: { scope in model.setKiooFilmEffects { $0.maskScope = scope } }
                )) {
                    ForEach(KiooEditMaskScope.allCases, id: \.self) { scope in
                        Text(scope.label).tag(scope)
                    }
                }
                .labelsHidden()
                .controlSize(.mini)
                .frame(maxWidth: .infinity)
            }
            if fx.maskScope != .both {
                filmSlider("Mask X", value: fx.maskCenterX, range: 0.05...0.95, format: "%.2f", defaultValue: 0.5) { value in
                    model.setKiooFilmEffects { $0.maskCenterX = value }
                }
                filmSlider("Mask Y", value: fx.maskCenterY, range: 0.05...0.95, format: "%.2f", defaultValue: 0.5) { value in
                    model.setKiooFilmEffects { $0.maskCenterY = value }
                }
            }
        }
    }

    private func filmSlider(
        _ title: String, value: Double, range: ClosedRange<Double>, format: String,
        defaultValue: Double = 0,
        onChange: @escaping (Double) -> Void
    ) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(muted)
                .frame(width: 68, alignment: .leading)
            NuruScrubber(
                value: Binding(get: { value }, set: { onChange($0) }),
                range: range,
                defaultValue: defaultValue,
                palette: palette
            )
            .accessibilityLabel(title)
            .accessibilityValue(String(format: format, value))
            .help("Scroll wheel or drag to adjust · Shift coarse · Option fine · double-click to reset")
            Text(String(format: format, value))
                .font(.system(size: 9, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(muted)
                .frame(width: 38, alignment: .trailing)
        }
    }

    private var framingSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            sectionTitle("Framing", trailing: model.recipe.cropAspect.map { String(format: "%.2f:1", $0) } ?? "Original")
            HStack(spacing: 4) {
                cropChip("Original", aspect: nil)
                cropChip("3:2", aspect: 1.5)
                cropChip("4:5", aspect: 0.8)
                cropChip("1:1", aspect: 1.0)
                cropChip("9:16", aspect: 9.0 / 16.0)
            }
            HStack(spacing: 6) {
                Button("Rotate ⟲") { model.rotate(-1) }
                    .controlSize(.mini)
                Button("Rotate ⟳") { model.rotate(1) }
                    .controlSize(.mini)
                Toggle("Paper border", isOn: Binding(
                    get: { model.recipe.borderFrame },
                    set: { model.setBorderFrame($0) }
                ))
                .toggleStyle(.checkbox)
                .controlSize(.mini)
                .font(.system(size: 10))
            }
            HStack(spacing: 6) {
                Text("Straighten").font(.system(size: 10, weight: .medium)).foregroundStyle(muted).frame(width: 68, alignment: .leading)
                NuruScrubber(
                    value: Binding(
                        get: { model.recipe.straightenDegrees },
                        set: { model.setStraighten($0) }
                    ),
                    range: -15...15,
                    defaultValue: 0,
                    palette: palette
                )
                .accessibilityLabel("Straighten")
                .accessibilityValue(String(format: "%+.1f°", model.recipe.straightenDegrees))
                .help("Scroll wheel or drag to straighten · Shift coarse · Option fine · double-click to reset")
                Text(String(format: "%+.1f°", model.recipe.straightenDegrees))
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(muted)
                    .frame(width: 38, alignment: .trailing)
            }
        }
    }

    private func cropChip(_ title: String, aspect: Double?) -> some View {
        let active = model.recipe.cropAspect == aspect
        return Button(title) { model.setCropAspect(aspect) }
            .buttonStyle(.plain)
            .font(.system(size: 9, weight: .semibold))
            .padding(.horizontal, 6).padding(.vertical, 3)
            .background(active ? amber : Color.white.opacity(0.08))
            .foregroundStyle(active ? onAmber : text)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
    }

    private var doubleExposureSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Double Exposure", trailing: model.recipe.doubleExposurePath == nil ? "Off" : "Linear \(model.recipe.effectiveDoubleExposureBlend.label)")
            HStack(spacing: 6) {
                Text(model.recipe.doubleExposurePath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "No overlay")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Button("Choose…") { model.chooseDoubleExposure() }
                    .controlSize(.mini)
                if model.recipe.doubleExposurePath != nil {
                    Button("Clear") { model.setDoubleExposure(path: nil) }
                        .controlSize(.mini)
                }
            }
            HStack(spacing: 6) {
                Text("Blend").font(.system(size: 10, weight: .medium)).foregroundStyle(muted).frame(width: 68, alignment: .leading)
                Picker("Blend", selection: Binding(
                    get: { model.recipe.effectiveDoubleExposureBlend },
                    set: { model.setDoubleExposureBlend($0) }
                )) {
                    ForEach(KiooDoubleExposureBlend.allCases, id: \.self) { blend in
                        Text(blend.label).tag(blend)
                    }
                }
                .labelsHidden()
                .controlSize(.mini)
                .frame(maxWidth: .infinity)
            }
            HStack(spacing: 6) {
                Text("Opacity").font(.system(size: 10, weight: .medium)).foregroundStyle(muted).frame(width: 68, alignment: .leading)
                NuruScrubber(
                    value: Binding(
                        get: { model.recipe.doubleExposureOpacity },
                        set: { model.setDoubleExposure(path: model.recipe.doubleExposurePath, opacity: $0) }
                    ),
                    range: 0...1,
                    defaultValue: 0.5,
                    palette: palette
                )
                .accessibilityLabel("Double exposure opacity")
                .accessibilityValue(String(format: "%.0f%%", model.recipe.doubleExposureOpacity * 100))
                Text(String(format: "%.0f%%", model.recipe.doubleExposureOpacity * 100))
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(muted)
                    .frame(width: 38, alignment: .trailing)
            }
        }
    }

    private var scopesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Scopes", trailing: model.scopePreLUT ? "Pre-LUT · raw" : "Post-LUT · graded")
            ScopesPanel(
                data: model.scopePreLUT ? model.scopeRawData : model.scopeData,
                mode: $model.scopeMode,
                onClose: nil
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle("Pre-LUT source", isOn: $model.scopePreLUT)
                .toggleStyle(.switch)
                .controlSize(.mini)
                .font(.system(size: 10))
        }
    }

    private var deliverySection: some View {
        VStack(alignment: .leading, spacing: 7) {
            sectionTitle("Deliver", trailing: "\(model.picks.count) pick(s)")
            HStack(spacing: 6) {
                Text(model.exportFolder.path)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Button("Choose…") { model.chooseExportFolder() }
                    .controlSize(.mini)
            }
            HStack(spacing: 6) {
                Button("Batch Export") { model.exportBatchAsync(formatName: "jpeg") }
                    .controlSize(.mini)
                    .disabled(model.isBusy)
                Button("Export JPEG") { model.exportBatchAsync(formatName: "jpeg", mode: "selection") }
                    .controlSize(.mini)
                    .disabled(model.isBusy)
                Button("HEIF") { model.exportBatchAsync(formatName: "heif", mode: "selection") }
                    .controlSize(.mini)
                    .disabled(model.isBusy)
            }
            HStack(spacing: 6) {
                Button("Carousels 4:5·1:1·9:16·3:2") {
                    model.exportCarouselsAsync()
                }
                .controlSize(.mini)
                .disabled(model.isBusy)
            }
            HStack(spacing: 6) {
                Button("Export .cube") { model.exportCubeSync() }
                    .controlSize(.mini)
                Button("Kioo Export") { model.kiooExportSync() }
                    .controlSize(.mini)
                Button("Kioo Import…") { chooseKiooImport() }
                    .controlSize(.mini)
            }
            HStack(spacing: 6) {
                Button("Clone Album (APFS)") { model.cloneAlbumSync() }
                    .controlSize(.mini)
            }
            if !model.lastErrors.isEmpty {
                Text(model.lastErrors.prefix(3).joined(separator: "\n"))
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(palette.accentRedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func chooseKiooImport() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.json]
        panel.prompt = "Import Sync"
        if panel.runModal() == .OK, let url = panel.url {
            model.kiooImportSync(path: url.path)
        }
    }

    private func sectionTitle(_ title: String, trailing: String) -> some View {
        HStack {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(accentText)
            Spacer()
            if !trailing.isEmpty {
                Text(trailing)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(muted)
                    .lineLimit(1)
            }
        }
    }

    // MARK: Footer

    private func footer(compact: Bool) -> some View {
        HStack(spacing: 8) {
            if model.isBusy {
                ProgressView(value: model.progress)
                    .frame(width: 90)
                    .tint(amber)
            }
            Text(model.status)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(muted)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            if !compact {
                Text("Lumix S5II · DC-S5M2 · 3:2 open gate")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(muted)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 28)
        .background(rail)
    }
}

/// Wraps the secondary Photo Studio actions instead of clipping or truncating labels.
private struct PhotoActionFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .greatestFiniteMagnitude
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(
            width: proposal.width.map { min(widest, $0) } ?? widest,
            height: y + rowHeight
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > bounds.width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(
                at: CGPoint(x: bounds.minX + x, y: bounds.minY + y),
                proposal: ProposedViewSize(size)
            )
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Thumbnail cell

private struct PhotoThumbCell: View {
    let item: PhotoItem
    let selected: Bool
    let batch: Bool
    let amber: Color
    var onSelect: () -> Void
    var onBatch: () -> Void
    var onCull: (MediaRating) -> Void
    @State private var thumb: CGImage?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let thumb {
                Image(decorative: thumb, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle().fill(Color.white.opacity(0.05))
                    .overlay(Image(systemName: "photo").foregroundStyle(.white.opacity(0.25)))
            }
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(selected ? amber : Color.white.opacity(0.08), lineWidth: selected ? 2 : 1)
        )
        .overlay(alignment: .topTrailing) {
            Button {
                onBatch()
            } label: {
                Image(systemName: batch ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 11))
                    .foregroundStyle(batch ? amber : Color.white.opacity(0.6))
                    .padding(3)
                    .background(Color.black.opacity(0.45))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(batch ? "Remove from batch" : "Add to batch")
        }
        .overlay(alignment: .topLeading) {
            if item.rating != .unrated {
                Text(ratingGlyph(item.rating))
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 4).padding(.vertical, 2)
                    .background(ratingColor(item.rating).opacity(0.92))
                    .foregroundStyle(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                    .padding(3)
            }
        }
        .overlay(alignment: .bottom) {
            Text(item.name)
                .font(.system(size: 7, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.horizontal, 3)
                .frame(maxWidth: .infinity)
                .background(Color.black.opacity(0.62))
                .foregroundStyle(.white.opacity(0.85))
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .contextMenu {
            Button("Pick") { onCull(.circle) }
            Button("Keep") { onCull(.keep) }
            Button("Reject") { onCull(.ng) }
            Button("Outtake") { onCull(.outtake) }
            Button("Unrate") { onCull(.unrated) }
        }
        .task(id: "\(item.url.path)|\(item.rating.rawValue)") {
            thumb = PhotoThumbnailCache.shared.cached(url: item.url, maxPixelSize: 240)
            if thumb == nil {
                PhotoThumbnailCache.shared.load(url: item.url, maxPixelSize: 240) { image in
                    thumb = image
                }
            }
        }
    }

    private func ratingGlyph(_ rating: MediaRating) -> String {
        switch rating {
        case .circle: return "P"
        case .keep: return "K"
        case .ng: return "X"
        case .outtake: return "O"
        case .unrated: return ""
        }
    }

    private func ratingColor(_ rating: MediaRating) -> Color {
        switch rating {
        case .circle: return amber
        case .keep: return Color(red: 0.45, green: 0.80, blue: 0.55)
        case .ng: return Color(red: 1.0, green: 0.36, blue: 0.32)
        case .outtake: return Color(red: 0.65, green: 0.50, blue: 0.90)
        case .unrated: return .gray
        }
    }
}

private extension PhotoStudioModel {
    var hasLUTLabel: String {
        recipe.lutPath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "No LUT"
    }
}

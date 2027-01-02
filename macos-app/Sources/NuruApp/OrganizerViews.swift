// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.1: Media Pool organizer browser shared by the sidebar and the
// detachable utility window.

import AppKit
import NuruPlayer
import SwiftUI

struct OrganizerBrowser: View {
    @ObservedObject var model: MediaOrganizerModel
    let palette: NuruPalette
    let maxItemsPerGroup: Int

    @State private var expanded: Set<String> = []
    @State private var smartBinTarget: MediaGroup?
    @State private var smartBinName = ""
    @State private var galleryView = false
    @State private var gridColumns = GalleryGridDensity.defaultColumns
    @State private var pinchBaseColumns: Int?

    init(model: MediaOrganizerModel, palette: NuruPalette, maxItemsPerGroup: Int = 60) {
        self.model = model
        self.palette = palette
        self.maxItemsPerGroup = maxItemsPerGroup
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("ORGANIZER")
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
                Spacer()
                if model.busy { ProgressView().controlSize(.mini) }
                HStack(spacing: 2) {
                    Button {
                        galleryView = false
                    } label: {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 9, weight: .semibold))
                            .frame(width: 20, height: 16)
                            .foregroundStyle(!galleryView ? palette.accentOnAmber : palette.textSecondary)
                            .background(!galleryView ? palette.accentAmber : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    .buttonStyle(.plain)
                    .help("List view")

                    Button {
                        galleryView = true
                    } label: {
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: 9, weight: .semibold))
                            .frame(width: 20, height: 16)
                            .foregroundStyle(galleryView ? palette.accentOnAmber : palette.textSecondary)
                            .background(galleryView ? palette.accentAmber : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    .buttonStyle(.plain)
                    .help("Gallery grid view (pinch or drag density slider)")
                }
                .padding(2)
                .background(palette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            HStack(spacing: 6) {
                Button {
                    chooseFolder()
                } label: {
                    Label("Scan Folder…", systemImage: "folder.badge.plus")
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)
                .disabled(model.busy)
                .help("Scan Shoot Folder…")
                Menu {
                    Button("Apply Rename Pattern…") { model.renameAllInScan() }
                        .disabled(model.items.isEmpty)
                    Button("Export Grouped Clones…") { chooseExport(dual: false) }
                        .disabled(model.items.isEmpty)
                    Button("Export Dual Views…") { chooseExport(dual: true) }
                        .disabled(model.items.isEmpty)
                    Divider()
                    Menu("Start Shoot Preset") {
                        ForEach(kNuruBuiltInShootPresets) { preset in
                            Button(preset.label) {
                                model.startShoot(presetId: preset.id, name: preset.label)
                            }
                        }
                    }
                    Divider()
                    Button("Set Google Drive / CloudSync Folder…") { chooseCloudSyncFolder() }
                    Button("Sync Qualifying to CloudSync") { model.syncToCloudFolder() }
                        .disabled(model.items.isEmpty || model.cloudSyncFolder == nil)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .disabled(model.busy)
                .help("Batch rename, shoot presets, APFS clones, Google Drive CloudSync")
            }
            HStack(spacing: 5) {
                Picker("Group by", selection: $model.dimension) {
                    ForEach(MediaGroupDimension.allCases) { dim in
                        Text(dim.title).tag(dim)
                    }
                }
                .pickerStyle(.menu)
                .controlSize(.small)
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: true, vertical: false)
                Button {
                    model.sortOrder = model.sortOrder.next
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 9, weight: .semibold))
                        Text(model.sortOrder.label)
                            .font(NuruTypography.mono(size: 9))
                            .lineLimit(1)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
                .controlSize(.small)
                .help("Sort order: \(model.sortOrder.label) (click to cycle)")
            }
            if let folder = model.cloudSyncFolder {
                HStack(spacing: 5) {
                    Image(systemName: "icloud.and.arrow.up")
                        .font(.system(size: 9))
                        .foregroundStyle(palette.accentText)
                    Text(folder.lastPathComponent)
                        .font(NuruTypography.mono(size: 8.5))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Button("Sync") { model.syncToCloudFolder() }
                        .controlSize(.mini)
                        .disabled(model.items.isEmpty || model.busy)
                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([folder])
                    } label: {
                        Image(systemName: "folder")
                            .font(.system(size: 9))
                    }
                    .buttonStyle(.plain)
                    .help("Reveal CloudSync folder in Finder")
                }
            }

            if !model.items.isEmpty {
                TextField("Rename pattern", text: $model.pattern)
                    .textFieldStyle(.roundedBorder)
                    .font(NuruTypography.mono(size: 10))
                    .controlSize(.small)
                    .help("Tokens: {name} {session} {type} {rating} {date} {n} {n:03}")
                Text("\(model.items.count) items · pattern tokens {name} {session} {date} {n:03}")
                    .font(NuruTypography.mono(size: 8.5))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(2)
            }
            if let status = model.status {
                Text(status)
                    .font(NuruTypography.ui(size: 10))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(3)
            }

            if galleryView && !model.items.isEmpty {
                HStack(spacing: 5) {
                    Button {
                        gridColumns = GalleryGridDensity.clampColumns(gridColumns + 1)
                    } label: {
                        Image(systemName: "minus.magnifyingglass")
                            .font(.system(size: 9))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(palette.textMuted)
                    .disabled(gridColumns >= GalleryGridDensity.maxColumns)

                    Slider(
                        value: Binding(
                            get: { Double(GalleryGridDensity.maxColumns + GalleryGridDensity.minColumns - gridColumns) },
                            set: { gridColumns = GalleryGridDensity.clampColumns(GalleryGridDensity.maxColumns + GalleryGridDensity.minColumns - Int($0.rounded())) }
                        ),
                        in: Double(GalleryGridDensity.minColumns)...Double(GalleryGridDensity.maxColumns),
                        step: 1
                    )
                    .controlSize(.mini)
                    .tint(palette.accentAmber)

                    Button {
                        gridColumns = GalleryGridDensity.clampColumns(gridColumns - 1)
                    } label: {
                        Image(systemName: "plus.magnifyingglass")
                            .font(.system(size: 9))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(palette.textMuted)
                    .disabled(gridColumns <= GalleryGridDensity.minColumns)

                    Text("\(gridColumns)×")
                        .font(NuruTypography.mono(size: 8.5, weight: .semibold))
                        .foregroundStyle(palette.textMuted)
                        .frame(width: 18, alignment: .trailing)
                }
            }
            ForEach(model.groups) { group in
                organizerGroup(group)
            }
            if model.items.isEmpty && !model.busy {
                Text("Scan a Lumix S5II shoot folder to group by session, type, rating, lens/aspect, color tags and Smart Bins.")
                    .font(NuruTypography.ui(size: 10))
                    .foregroundStyle(palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .alert("Save Smart Bin", isPresented: Binding(
            get: { smartBinTarget != nil },
            set: { if !$0 { smartBinTarget = nil } }
        )) {
            TextField("Bin name", text: $smartBinName)
            Button("Save") {
                if let target = smartBinTarget {
                    model.saveSmartBin(name: smartBinName, matching: target)
                }
                smartBinTarget = nil
            }
            Button("Cancel", role: .cancel) { smartBinTarget = nil }
        } message: {
            Text("Uses the current group's criteria from “\(smartBinTarget?.title ?? "")”.")
        }
    }

    @ViewBuilder
    private func organizerGroup(_ group: MediaGroup) -> some View {
        let isOpen = expanded.contains(group.id)
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Button {
                    if isOpen { expanded.remove(group.id) } else { expanded.insert(group.id) }
                } label: {
                    Image(systemName: isOpen ? "chevron.down" : "chevron.right")
                        .font(.system(size: 8, weight: .bold))
                        .frame(width: 12)
                    Text(group.title)
                        .font(NuruTypography.ui(size: 10, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                    Text("\(group.items.count)")
                        .font(NuruTypography.mono(size: 8.5, weight: .semibold))
                        .foregroundStyle(palette.accentText)
                    Spacer(minLength: 0)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    if model.dimension != .lensAspect && model.dimension != .smartBin {
                        Button("Save as Smart Bin…") {
                            smartBinName = group.title
                            smartBinTarget = group
                        }
                    }
                    if model.dimension == .smartBin {
                        Button("Delete Smart Bin") { model.removeSmartBin(id: group.id) }
                    }
                }
                if model.dimension == .smartBin {
                    Button {
                        model.removeSmartBin(id: group.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 8.5))
                            .foregroundStyle(palette.textMuted)
                    }
                    .buttonStyle(.plain)
                    .help("Delete Smart Bin")
                }
            }
            if isOpen {
                if galleryView {
                    let cols = Array(
                        repeating: GridItem(.flexible(), spacing: 5),
                        count: GalleryGridDensity.clampColumns(gridColumns)
                    )
                    LazyVGrid(columns: cols, spacing: 5) {
                        ForEach(group.items.prefix(maxItemsPerGroup)) { item in
                            OrganizerGalleryTile(
                                item: item,
                                palette: palette,
                                onAdd: {
                                    NotificationCenter.default.post(name: .nuruAddMediaURL, object: item.url)
                                },
                                onSetTag: { tag in model.setTag(tag, for: item) },
                                onTagGenre: { g in model.tagItem(item, genre: g) }
                            )
                        }
                    }
                    .padding(.leading, 8)
                    .padding(.vertical, 4)
                    .simultaneousGesture(
                        MagnificationGesture()
                            .onChanged { value in
                                if pinchBaseColumns == nil { pinchBaseColumns = gridColumns }
                                let base = pinchBaseColumns ?? gridColumns
                                gridColumns = GalleryGridDensity.columnsForPinch(
                                    baseColumns: base, magnification: Double(value)
                                )
                            }
                            .onEnded { _ in
                                pinchBaseColumns = nil
                            }
                    )
                } else {
                    ForEach(group.items.prefix(maxItemsPerGroup)) { item in
                        organizerItem(item)
                    }
                }
                if group.items.count > maxItemsPerGroup {
                    Text("+\(group.items.count - maxItemsPerGroup) more — narrow the group or detach the Media Pool window")
                        .font(NuruTypography.mono(size: 8.5))
                        .foregroundStyle(palette.textMuted)
                        .padding(.leading, 18)
                }
            }
        }
    }

    @ViewBuilder
    private func organizerItem(_ item: MediaItem) -> some View {
        HStack(spacing: 5) {
            Menu {
                ForEach(NuruClipColorTag.allCases, id: \.self) { tag in
                    Button(tag.label) { model.setTag(tag, for: item) }
                }
                Divider()
                Menu("Tag Genre") {
                    ForEach(NuruShootGenre.allCases) { g in
                        Button(g.label) { model.tagItem(item, genre: g) }
                    }
                }
                Divider()
                Button("Clear Color Tag") { model.setTag(nil, for: item) }
            } label: {
                Circle()
                    .fill(item.colorTag?.color ?? palette.textMuted.opacity(0.35))
                    .frame(width: 9, height: 9)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Color tag")
            Button {
                NotificationCenter.default.post(name: .nuruAddMediaURL, object: item.url)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: item.kind == .video ? "film" : (item.kind == .photo ? "photo" : "waveform"))
                        .font(.system(size: 8.5))
                        .foregroundStyle(palette.textSecondary)
                    Text(item.name)
                        .font(NuruTypography.mono(size: 9.5))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                    if item.rating != .unrated {
                        Text(item.rating.title.uppercased())
                            .font(NuruTypography.mono(size: 7.5, weight: .bold))
                            .foregroundStyle(ratingColor(item.rating))
                            .lineLimit(1)
                    }
                    if let slate = item.takeSlate, !slate.isEmpty {
                        Text(slate)
                            .font(NuruTypography.mono(size: 8))
                            .foregroundStyle(palette.accentText)
                            .lineLimit(1)
                    }
                    if let label = item.customLabel, !label.isEmpty {
                        Text(label)
                            .font(NuruTypography.mono(size: 8))
                            .foregroundStyle(palette.accentText)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if let place = item.location?.placeLabel, !place.isEmpty {
                        Text(place)
                            .font(NuruTypography.mono(size: 8))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                    }
                    Text("\(item.kind.rawValue) · \(item.aspect)")
                        .font(NuruTypography.mono(size: 8))
                        .foregroundStyle(palette.textMuted)
                        .lineLimit(1)
                }
            }
            .buttonStyle(.plain)
            .help(organizerTooltip(for: item))
        }
        .padding(.leading, 16)
        .frame(height: 18)
    }

    private func organizerTooltip(for item: MediaItem) -> String {
        var parts = ["Add \(item.name) to the timeline"]
        if item.rating != .unrated { parts.append("Rating: \(item.rating.title.uppercased())") }
        if let slate = item.takeSlate, !slate.isEmpty { parts.append("Take: \(slate)") }
        if !item.takeCueCodes.isEmpty { parts.append(item.takeCueCodes.joined(separator: " · ")) }
        if let notes = item.takeNotes, !notes.isEmpty { parts.append("Notes: \(notes)") }
        if let tz = item.capturedTzOffset, !tz.isEmpty { parts.append("TZ \(tz)") }
        if let place = item.location?.placeLabel, !place.isEmpty { parts.append(place) }
        if let recipe = item.lookRecipe, !recipe.isEmpty { parts.append("Look: \(recipe)") }
        if let vo = item.voiceNoteFile, !vo.isEmpty { parts.append("VO: \(vo)") }
        return parts.joined(separator: " · ")
    }

    private func ratingColor(_ rating: MediaRating) -> Color {
        switch rating {
        case .circle: return .green
        case .keep: return .orange
        case .ng: return .red
        case .outtake: return .purple
        case .unrated: return palette.textMuted
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Scan"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.scan(folder: url)
    }

    private func chooseExport(dual: Bool) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Export Clones"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if dual { model.exportDualViews(to: url) } else { model.exportClones(to: url) }
    }

    private func chooseCloudSyncFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select CloudSync Folder"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.setCloudSyncFolder(url)
    }
}

private struct OrganizerGalleryTile: View {
    let item: MediaItem
    let palette: NuruPalette
    var onAdd: () -> Void
    var onSetTag: (NuruClipColorTag?) -> Void
    var onTagGenre: (NuruShootGenre) -> Void

    @State private var thumb: CGImage?
    private static let videoThumbs = ThumbnailCache(capacity: 48, maxPixelSize: 160)

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let thumb {
                Image(decorative: thumb, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle()
                    .fill(palette.surfaceElevated)
                    .overlay(
                        Image(systemName: item.kind == .video ? "film" : (item.kind == .photo ? "photo" : "waveform"))
                            .font(.system(size: 13))
                            .foregroundStyle(palette.textMuted)
                    )
            }
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(item.colorTag?.color ?? palette.borderHairline, lineWidth: item.colorTag == nil ? 1 : 1.5)
        )
        .overlay(alignment: .topLeading) {
            if let tag = item.colorTag {
                Circle()
                    .fill(tag.color)
                    .frame(width: 7, height: 7)
                    .padding(3)
            }
        }
        .overlay(alignment: .bottom) {
            Text(item.name)
                .font(NuruTypography.mono(size: 7.5))
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.horizontal, 3)
                .frame(maxWidth: .infinity)
                .background(Color.black.opacity(0.60))
                .foregroundStyle(Color.white.opacity(0.88))
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onAdd)
        .contextMenu {
            Button("Add to Timeline", action: onAdd)
            Divider()
            ForEach(NuruClipColorTag.allCases, id: \.self) { tag in
                Button(tag.label) { onSetTag(tag) }
            }
            Divider()
            Menu("Tag Genre") {
                ForEach(NuruShootGenre.allCases) { g in
                    Button(g.label) { onTagGenre(g) }
                }
            }
            Divider()
            Button("Clear Color Tag") { onSetTag(nil) }
        }
        .help("Add \(item.name) to timeline")
        .task(id: item.url.path) {
            if item.kind == .photo {
                thumb = PhotoThumbnailCache.shared.cached(url: item.url, maxPixelSize: 200)
                if thumb == nil {
                    PhotoThumbnailCache.shared.load(url: item.url, maxPixelSize: 200) { image in
                        thumb = image
                    }
                }
            } else if item.kind == .video {
                let key = ThumbnailCache.Key(path: item.url.path, time: 0.3)
                thumb = Self.videoThumbs.cached(key)
                if thumb == nil {
                    Self.videoThumbs.thumbnail(url: item.url, at: 0.3) { image in
                        thumb = image
                    }
                }
            }
        }
    }
}

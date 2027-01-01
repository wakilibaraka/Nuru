# Graph Report - Nuru  (2027-01-02)

## Corpus Check
- 200 files · ~517,051 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 3, .toml 2, .cube 2)

## Summary
- 5635 nodes · 15052 edges · 229 communities (196 shown, 33 thin omitted)
- Extraction: 85% EXTRACTED · 15% INFERRED · 0% AMBIGUOUS · INFERRED: 2236 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `cb015915`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- PlayerScreen
- NuruError
- StabilizationSettings
- Project
- keyframes_and_layers.rs
- .scheduleAutosave
- kioo_import.rs
- ExportAspectMode
- NuruPalette
- .analyze
- Identifiable
- NuruTimeOfDayBucket
- QuickExportPreset
- VoiceRecorder
- View
- MetalFrameRenderer
- StabilizationCacheData
- KiooLanServer
- .render
- StabilizationStrength
- .mono
- media.rs
- DirectorExport
- SuperResolutionUpscaler
- LUTs by creator
- KeyAction
- mod.rs
- AudioEngineMixer
- V2AutoProxyManager
- .testZeroWatermarkGuardAcrossPhotoAndVideoExports
- PhotoStore
- ReversePlaybackCache
- RenderParameters
- MediaOrganizerModel
- ClipKind
- NuruCompositorContext
- VideoPlaybackEngine
- project.rs
- LocalAssetItem
- .applyWorkspace
- .relinkGallery
- Film Emulation (37 entries)
- autosave.rs
- desqueeze.rs
- Cinematic & Moody (35 entries)
- String
- .audioSidebarContent
- Sendable
- lut.rs
- .reverse
- kioo.rs
- PlaybackGate
- ExportRequest
- Nuru — Status Log
- AVFoundation
- NuruLanguageSettings
- grade.rs
- capture_screenshots.py
- .makeMovie
- Foundation
- VoiceStudioProcessor
- String
- BlendMode
- BlendModeKind
- LutEntry
- NuruCompositorContext
- PhotoStudioTests
- Sendable
- Skin Tone & Melanin (24 entries)
- Roadmap
- OverlayCompositor
- History
- MetalCompositorTests
- prepare-test-media.sh
- SessionStore
- build_lut_collection.py
- LocalCommandServer
- ScrubCache
- CoreGraphics
- PlayerRenderView
- ExportCodec
- fx.rs
- Travel, Street & Everyday (21 entries)
- steps
- LocalAISheet
- runPhase12Livecheck
- MediaGroupDimension
- PhotoStudioModel
- In-Camera S5II Recipes (20 entries)
- FxOverlayTests
- PhotoItem
- ScopesPanel
- Double
- TitleRenderSpec
- .compositeFrame
- build_manual.py
- audiosync.rs
- NuruShootGenre
- LocalAssistant
- GuideOverlay
- VoiceStudioPreset
- VoicePreset
- steps
- TransitionKind
- LocalAI.swift
- LocalAITests
- ShellLayoutPreferences
- PlaybackPipelineTests
- build_log_converters.py
- TrackRef
- NuruCornerStyle
- MediaRating
- make-demo-footage.py
- Official & Technical (15 entries)
- AiMaskMode
- KiooMediaEditHandoffTests
- ShapeMaskKind
- types.rs
- .analyze
- OverlayItem
- AudioMixClip
- EditStressTests
- VoiceStudioTests
- TimelineError
- ScopesPanel
- 7 · Shortcuts & Cheat Sheets
- KeymapManager
- AudioReverbPreset
- ExportController
- KeyModifiers
- ExportAudioMixTests
- PlayerScreen
- TransitionEffectKind
- Command bus (local tools and assistant proposals)
- Black & White (12 entries)
- Detailed cards by category
- build_rough_cut
- AudioSyncTests
- Direction
- KiooSession
- 5 · Feature Reference
- Lightroom Presets & Grades (11 entries)
- runNativeWrite
- URL
- Size
- Building, packaging, releasing
- Silver Screen Export
- 2 · Essential Tier
- NuruCrashReporter
- KeymapPreset
- StabilizationStrength
- XCTestCase
- CodingKeys
- Codable
- StallGuard
- UtilityWindowController
- .test2PassVisionStabilizationReducesJitterPreventsBlackEdgesAndReusesCache
- CodingKeys
- ARRI & Alexa Looks (9 entries)
- Style
- NuruThemeID
- CreativeOverlaysTests
- .body
- Motion
- Nuru — Phase 0: Porting Plan (audit and architecture)
- LocalAssetCategory
- Nuru — Agent Guide (`AGENTS.md`)
- .mergeMediaEdits
- 6 · Scenario Recipes
- WaveformCache
- NuruTextResponderRouter
- String
- LayerEffectKind
- kioo_import.rs
- Log & Colour Conversions (7 entries)
- 1 · Quick-Start
- 3 · Creator Tier
- ClipLook
- 8 · Troubleshooting & Glossary
- Recording from a capture card
- ScopeMode
- LUT creators — YouTube, Instagram and website links
- UpscaleMode
- Third-party software in Phosphor Film
- Changelog
- Codecs, the S5II/S5IIX, and the legal side
- Anamorphic desqueeze
- PhotoFilter
- README.md
- CaptionItem
- ReverbPreset
- Behind
- Decisions
- 4 · Cinema Pro Tier
- Nuru — Living User Manual (v2.2)
- S5II body cheat sheet
- .parse
- fetch-luts.sh
- Security
- SwiftUI
- XCTestCase
- ClipFx
- Trademarks
- Licensing
- 5.13 Photo Studio — field-to-delivery
- KiooFilmEditEffects
- LocalAssetSource
- AUDIO-SYNC.md
- Package.swift
- .init
- export-benchmark.sh
- make-app-icon.sh
- package-app.sh
- playback-benchmark.sh
- smoke-installed.sh
- timeline-benchmark.sh
- verify-handoff.sh
- nuru-core
- VisionStabilizerError
- TimelineClip
- 10. Phase 6 — Local AI (implemented 2026-12-25)
- 2026-12-29 — Slice 13.3: All 26 Lumix S5II Languages Localization (`.xcstrings`) & RTL Support
- NuruOnboarding
- 9. Phase 3.3–3.5 + LUT library + side-panel plan (started 2026-12-24)
- 5. Cross-App Speed, CPU/GPU & Battery Efficiency Blueprint

## God Nodes (most connected - your core abstractions)
1. `PlayerScreen` - 370 edges
2. `Project` - 119 edges
3. `NuruError` - 103 edges
4. `ProjectHandle` - 100 edges
5. `VideoPlaybackEngine` - 94 edges
6. `PhotoStudioModel` - 90 edges
7. `NuruPalette` - 86 edges
8. `MetalFrameRenderer` - 84 edges
9. `TimelineClip` - 71 edges
10. `KeyAction` - 66 edges

## Surprising Connections (you probably didn't know these)
- `5.12 Themes, modular shell and workspaces` --references--> `NuruScrubber`  [INFERRED]
  docs/manual/chapters/05_feature_reference.md → macos-app/Sources/NuruApp/ThemeComponents.swift
- `2026-12-24 — Slice 3.1: Native timeline playback, scrub and edits` --references--> `TimelineClip`  [INFERRED]
  STATUS_LOG.md → macos-app/Sources/NuruPlayer/VideoPlaybackEngine.swift
- `2026-12-25 — Master roadmap restructured (`PLAN.md`), shared Kioo design tokens & parity blueprint (docs only)` --references--> `MetalFrameRenderer`  [INFERRED]
  STATUS_LOG.md → macos-app/Sources/NuruPlayer/MetalFrameRenderer.swift
- `Stacked tracks and clip tools` --references--> `ScrubCache`  [INFERRED]
  docs/manual/chapters/05_feature_reference.md → macos-app/Sources/NuruPlayer/ScrubCache.swift
- `Photo Studio limits` --references--> `ScopesPanel`  [INFERRED]
  docs/manual/chapters/05_feature_reference.md → macos-app/Sources/NuruApp/WorkspaceViews.swift

## Import Cycles
- 2-file cycle: `core-rs/src/ffi/media.rs -> core-rs/src/ffi/mod.rs -> core-rs/src/ffi/media.rs`

## Communities (229 total, 33 thin omitted)

### Community 0 - "PlayerScreen"
Cohesion: 0.03
Nodes (45): .activeThemeShortLabel, .compactStatsLine, .fullDetailsText, .projectTitleMenu, .rightIconRail, .themePickerMenu, .workspaceHeaderBar, .cropLabel (+37 more)

### Community 1 - "NuruError"
Cohesion: 0.07
Nodes (13): KiooRoughCutInfo, ProjectHandle, fits_essential(), ProjectHandle, BookmarkInfo, clip_info(), ClipInfo, ensure_unlocked() (+5 more)

### Community 2 - "StabilizationSettings"
Cohesion: 0.13
Nodes (15): FXSettings, .isNeutral, ModeEffectsKeeper, .hasSavedEffects, ReferenceWipeMode, diff, .displayName, off (+7 more)

### Community 3 - "Project"
Cohesion: 0.08
Nodes (87): add_bookmark(), add_clip(), add_image_opens_gap_and_snaps(), adding_to_empty_track_does_not_ripple(), clear_keyframe_channel(), Clipboard, close(), close_gaps() (+79 more)

### Community 4 - "keyframes_and_layers.rs"
Cohesion: 0.04
Nodes (57): clip_compatible_with_track(), set_keyframe(), cubic_bezier(), ease_out_bounce(), Easing, Bounce, CubicBezier, EaseIn (+49 more)

### Community 5 - ".scheduleAutosave"
Cohesion: 0.08
Nodes (4): .transportBar, .controls, .timelineToolbar, 2026-12-26 — Creator 10-minute YouTube workflow live check: multiclip, music, grades, export fixes

### Community 6 - "kioo_import.rs"
Cohesion: 0.23
Nodes (21): color_tag_value(), f64_field(), i64_field(), KiooLabEditParams, KiooLens, KiooLocation, KiooLut, KiooMediaEditEntry (+13 more)

### Community 7 - "ExportAspectMode"
Cohesion: 0.09
Nodes (20): GuideMode, dual, .label, .next, off, social, thirds, .exportPlan (+12 more)

### Community 8 - "NuruPalette"
Cohesion: 0.07
Nodes (15): TrimDrag, TrimEdge, end, start, .timelineBar, TimelinePlayheadCap, .body, TimelinePlayheadStem (+7 more)

### Community 9 - ".analyze"
Cohesion: 0.07
Nodes (19): CoreMLMagicMaskStatus, .isReady, missing, ready, .summary, MagicMaskAnalysisResult, MagicMaskCacheStore, MaskReaderState (+11 more)

### Community 10 - "Identifiable"
Cohesion: 0.10
Nodes (10): .groups, MediaGroup, MediaItem, .baseName, .id, .name, MediaPoolOrganizer, RenamePlan (+2 more)

### Community 11 - "NuruTimeOfDayBucket"
Cohesion: 0.07
Nodes (22): MediaSortOrder, .id, .label, name, newest, .next, oldest, size (+14 more)

### Community 12 - "QuickExportPreset"
Cohesion: 0.15
Nodes (13): QuickExportPreset, .codec, gif, .id, .label, .localizedLabel, master10Bit, p1080 (+5 more)

### Community 13 - "VoiceRecorder"
Cohesion: 0.06
Nodes (18): .body, .activeVOMarker, .voMarkers, AudioOutputProbe, VoiceoverMarker, VoiceRecorder, .isCountingDown, .isRecording (+10 more)

### Community 14 - "View"
Cohesion: 0.07
Nodes (25): PhotoStudioWorkspace, .accentText, .amber, .body, .bottomStrip, .exifSection, .filmEffectsSection, .framingSection (+17 more)

### Community 15 - "MetalFrameRenderer"
Cohesion: 0.09
Nodes (14): pumpLivePlayback(), CompositorTexturePool, MetalFrameError, noCommandQueue, noDevice, pipelineFailed, renderFailed, textureCacheFailed (+6 more)

### Community 16 - "StabilizationCacheData"
Cohesion: 0.19
Nodes (6): StabilizationCacheData, .cropPercent, StabilizationCacheStore, StabilizationSample, StabilizationTrajectoryPoint, VisionStabilizer2Pass

### Community 17 - "KiooLanServer"
Cohesion: 0.07
Nodes (10): KiooLanServer, .bonjourActive, .isRunning, .lastError, .port, RequestBuffer, .token, AuditRegressionTests (+2 more)

### Community 18 - ".render"
Cohesion: 0.16
Nodes (5): KiooFilmEffectsRenderer, KiooFilmGrain, RNG, KiooLabCurve, KiooPixelBuffer

### Community 19 - "StabilizationStrength"
Cohesion: 0.14
Nodes (7): StabilizationTransform, .isActive, VideoStabilizer, StabilizationTests, RGB, 2026-12-27 — Video stabilization for preview and export (`cf1c304`), 2026-12-29 — Slice 12.5: 2-Pass Vision Stabilization & Hybrid Super Resolution

### Community 20 - ".mono"
Cohesion: 0.04
Nodes (65): .colorInspectorContent, .cropInspectorContent, .desqueezeInspectorContent, .detailsBar, .effectsInspectorContent, .exportInspectorContent, .leftIconRail, .lutsInspectorContent (+57 more)

### Community 21 - "media.rs"
Cohesion: 0.08
Nodes (48): clap_sync_8k(), clap_sync_sample_rate(), ClapSyncInfo, clean_speech_wav(), coverage_label(), desqueeze_presets(), export_formats(), export_part_path() (+40 more)

### Community 23 - "DirectorExport"
Cohesion: 0.19
Nodes (3): CapCutExportReport, .summary, DirectorExport

### Community 24 - "SuperResolutionUpscaler"
Cohesion: 0.09
Nodes (14): CoreMLUpscaleStatus, .isReady, missing, ready, .summary, SuperResolutionError, coreMLInferenceFailed, .errorDescription (+6 more)

### Community 25 - "LUTs by creator"
Cohesion: 0.04
Nodes (47): ARRI, Ben Turley (LUTCalc), Born Graded, Bransford Media, Caleb Hoover, CameraRig (Sven Bayer), Cullen Kelly, Devon Williams (+39 more)

### Community 26 - "KeyAction"
Cohesion: 0.04
Nodes (47): KeyAction, addBookmark, addMarker, captureFrame, .category, closeGaps, copyGrade, cut (+39 more)

### Community 27 - "mod.rs"
Cohesion: 0.08
Nodes (41): captions_from_srt(), captions_to_srt(), parse_kioo_session(), recover_autosave(), create_project(), ESSENTIAL_LIMIT_MESSAGE, load_pfilm(), add_trim_undo_redo() (+33 more)

### Community 28 - "AudioEngineMixer"
Cohesion: 0.15
Nodes (7): .body, AudioEngineMixer, .activeRates, .activeVoiceCount, EnvelopeFeeder, Voice, .isMuted

### Community 29 - "V2AutoProxyManager"
Cohesion: 0.23
Nodes (3): V2AutoProxyManager, V2AutoProxyPolicy, V2AutoProxyResolution

### Community 31 - "PhotoStore"
Cohesion: 0.20
Nodes (5): PhotoLookPreset, .id, PhotoStore, .lookPresets, Payload

### Community 32 - "ReversePlaybackCache"
Cohesion: 0.26
Nodes (5): ReversePlaybackCache, .cachedByteCount, CachedChunk, .cachedChunkCount, ChunkKey

### Community 33 - "RenderParameters"
Cohesion: 0.07
Nodes (37): runPhase12Livecheck(), AiMaskModeKind, .displayName, magicMask, magicRemover, off, .shaderValue, AiMaskSettings (+29 more)

### Community 34 - "MediaOrganizerModel"
Cohesion: 0.13
Nodes (8): MediaOrganizerModel, .dimension, .smartBins, .sortOrder, OrganizerBrowser, .body, DetachedMediaPoolView, .body

### Community 35 - "ClipKind"
Cohesion: 0.18
Nodes (11): first_video(), follow_canvas(), fit_within(), fit_within_limits(), ClipKind, EffectLayer, Handwriting, Image (+3 more)

### Community 36 - "NuruCompositorContext"
Cohesion: 0.08
Nodes (14): Phase 12 Stability, 4:2:2 vs 4:2:0 Decode & V2+ Auto-Proxy (Slice 12.7), NuruMetalVideoCompositor, .requiredPixelBufferAttributesForRenderContext, .sourcePixelBufferAttributes, Phase12StabilityTests, Follow-up slice (2026-12-28), Future plan — Adobe interchange through Kioo, Nuru — Master Roadmap (`PLAN.md`) (+6 more)

### Community 37 - "VideoPlaybackEngine"
Cohesion: 0.06
Nodes (24): describeGeometry(), describeGrade(), peakRAMMB(), PlaybackBenchmarkResult, processCPUSeconds(), runPlaybackBenchmark(), runTimelineBenchmark(), TimelineBenchmarkResult (+16 more)

### Community 38 - "project.rs"
Cohesion: 0.04
Nodes (51): Caption, captions_follow_cuts(), CaptionStyle, delete_range(), from_srt(), messy_srt(), parse_stamp(), shift() (+43 more)

### Community 39 - "LocalAssetItem"
Cohesion: 0.16
Nodes (6): LocalAssetItem, LocalAssetLibrary, BuiltInSFXDef, ProceduralStickerSpec, MotionKeyframeSpec, MotionPresetSpec

### Community 41 - ".relinkGallery"
Cohesion: 0.08
Nodes (13): KiooGalleryIngester, KiooGalleryIngestReport, .summary, KiooHandoffError, .errorDescription, sessionNotFound, unreadableProject, KiooProxyRelinker (+5 more)

### Community 42 - "Film Emulation (37 entries)"
Cohesion: 0.05
Nodes (38): 113. CameraRig Kodak Real-Time LUTs, 115. CameraRig Kodak 65-point LUTs, 11. Portra 400, 124. 1992, 125. Firebird, 126. Daisy, 128. Earth, 129. Hibiscus (+30 more)

### Community 43 - "autosave.rs"
Cohesion: 0.11
Nodes (14): alive(), Copy_, find(), only_films_from_dead_sessions_come_back(), Recovered, Session, broken_files_are_refused_not_read_past_the_end(), cache_dir() (+6 more)

### Community 44 - "desqueeze.rs"
Cohesion: 0.10
Nodes (25): Coverage, FullFrame, Super35, DELIVERY_ASPECTS, Desqueeze, Geometry, known_lenses(), known_lenses_are_sound() (+17 more)

### Community 45 - "Cinematic & Moody (35 entries)"
Cohesion: 0.06
Nodes (36): 108. CameraRig Night Real-Time LUTs, 138. IWLTBAP 6500, 139. IWLTBAP 6800, 140. IWLTBAP 8120, 141. IWLTBAP 8370, 142. IWLTBAP 8700, 143. IWLTBAP 8700-V2, 144. IWLTBAP 9110 (+28 more)

### Community 46 - "String"
Cohesion: 0.09
Nodes (27): KiooItemMetadata, MediaKind, audio, photo, proxy, .title, video, MediaLocation (+19 more)

### Community 47 - ".audioSidebarContent"
Cohesion: 0.16
Nodes (4): .audioSidebarContent, PlayerScreen, VoiceStudioInspectorSection, .activePreset

### Community 48 - "Sendable"
Cohesion: 0.05
Nodes (46): Role, audio, camera, narration, Color, NuruCornerRadii, NuruCornerStyleID, boxy (+38 more)

### Community 49 - "lut.rs"
Cohesion: 0.13
Nodes (26): atlas_matches_lookup(), channel_order_red_fastest(), cube_1d_expands(), cube_text(), discreet_lut_integer_table(), domain_is_respected(), expand_1d(), EXPAND_1D_TO (+18 more)

### Community 50 - ".reverse"
Cohesion: 0.09
Nodes (14): AudioDucking, ClipToolError, .errorDescription, ffmpegFailed, message, noFFmpeg, noFrame, unreadable (+6 more)

### Community 51 - "kioo.rs"
Cohesion: 0.13
Nodes (12): parse_kioo_session_file(), parse_kioo_session_str(), adversarial_kioo_json_and_native_parity(), director_cut_assembles_in_scene_order_with_keep_fallback_and_vo_markers(), legacy_missing_timezone_still_parses(), legacy_plain_look_recipe_stays_a_string_without_media_edit_meta(), parses_gallery_items_and_preserves_backward_compatibility(), parses_kioo_media_edit_meta_and_take_record_cues() (+4 more)

### Community 52 - "PlaybackGate"
Cohesion: 0.14
Nodes (9): PlaybackGate, .isPlaying, .pendingCount, WorkKind, ai, analysis, scrub, thumbnail (+1 more)

### Community 53 - "ExportRequest"
Cohesion: 0.21
Nodes (7): ExportRenderSettings, .hasDefaultWatermark, ExportRequest, runExport(), ExportTests, 2026-12-25 — Per-clip LUT export, saved mute/solo, letterbox test, live UI fixes (0.5.1), 2026-12-27 — Stabilization live check and export fix for long clips

### Community 54 - "Nuru — Status Log"
Cohesion: 0.06
Nodes (33): AboutView, .body, 2026-12-24 — Housekeeping: bundle ID and engines path, 2026-12-24 — Live test fixes: file open/drop, single window, timeline thumbnails, 2026-12-24 — Phase 0: Audit & architecture, 2026-12-24 — Slice 1.1: Pure Rust core (`core-rs`), 2026-12-24 — Slice 1.2: Undo/redo + UniFFI Swift bridge, 2026-12-24 — Slice 2.1: Zero-copy 10-bit playback + macOS app shell (+25 more)

### Community 55 - "AVFoundation"
Cohesion: 0.15
Nodes (11): AVFoundation, Combine, CoreImage, CoreMedia, CoreML, CoreVideo, Metal, MetalFX (+3 more)

### Community 56 - "NuruLanguageSettings"
Cohesion: 0.13
Nodes (12): NuruL10n, .bundle, NuruLanguageOption, .displayName, .id, NuruLanguageSettings, .effectiveLanguageCode, .effectiveLocale (+4 more)

### Community 57 - "grade.rs"
Cohesion: 0.15
Nodes (16): apply(), apply_rgba(), bake(), baked_table_matches_direct_math(), ChromaKey, clamp_ranges(), GAMMA, GradeParams (+8 more)

### Community 58 - "capture_screenshots.py"
Cohesion: 0.19
Nodes (15): apply_steps(), capture(), compile_winlist(), default_photo_name(), die(), export_prefs(), find_photo_folder(), find_video() (+7 more)

### Community 59 - ".makeMovie"
Cohesion: 0.20
Nodes (3): SpeedPackTests, Counter, .count

### Community 60 - "Foundation"
Cohesion: 0.09
Nodes (8): AudioToolbox, CoreAudio, Darwin, Foundation, usage(), Network, NuruCore, XCTest

### Community 61 - "VoiceStudioProcessor"
Cohesion: 0.27
Nodes (5): SpeechCleanupResult, VoiceStudioProcessor, .deepFilterNetEnginesDirectory, .defaultCacheDirectory, .vocalSeparatorEnginesDirectory

### Community 62 - "String"
Cohesion: 0.13
Nodes (10): Offline Local Asset Library & Creative Overlays (Slice 12.3b), CaptionText, CaptionWord, HeardSegment, SpeechCancel, .isCancelled, SpeechCaptioner, ProcessResult (+2 more)

### Community 63 - "BlendMode"
Cohesion: 0.07
Nodes (26): BlendMode, Add, .ALL, Color, ColorBurn, ColorDodge, Darken, Difference (+18 more)

### Community 64 - "BlendModeKind"
Cohesion: 0.07
Nodes (26): BlendModeKind, add, color, colorBurn, colorDodge, darken, difference, divide (+18 more)

### Community 65 - "LutEntry"
Cohesion: 0.25
Nodes (4): LutEntry, LutGroup, .id, LutLibrary

### Community 66 - "NuruCompositorContext"
Cohesion: 0.12
Nodes (5): NuruCompositorContext, NuruInstructionLayer, NuruInstructionTransition, NuruVideoCompositionInstruction, CompositionPlan

### Community 67 - "PhotoStudioTests"
Cohesion: 0.13
Nodes (4): GrayWorld, LinearDoubleExposure, PhotoStudioTests, Shoot

### Community 68 - "Sendable"
Cohesion: 0.24
Nodes (5): ThumbnailCache, .byteBudget, .count, Key, .totalBytes

### Community 69 - "Skin Tone & Melanin (24 entries)"
Cohesion: 0.08
Nodes (25): 101. CameraRig SkinTone Checker, WB & False-Color LUTs, 102. CameraRig Lumix SkinTone Balance LUT & Monitor V2, 103. CameraRig DaVinci SkinTone LUT (65-point), 104. CameraRig Lumix SkinTone Style LUTs + NaturalV2, 105. CameraRig DaVinci SkinTone Style LUTs + NaturalV2 (65-point), 106. CameraRig Dynamic Range & Skin Tone Optimization, 107. CameraRig Standard Like Real-Time LUT, 116. GB Blue Mahoe (+17 more)

### Community 70 - "Roadmap"
Cohesion: 0.08
Nodes (23): 0.2.x: real machines, other distributions, 0.3: trust the picture, 0.4: your channel, 0.5: Phosphor in the loop, Done, Later, Roadmap, Will not do (+15 more)

### Community 71 - "OverlayCompositor"
Cohesion: 0.21
Nodes (7): 5.7 Titles, PiP overlays, aspect presets and GPU effects, HandwritingRenderer, KineticCaptionRenderer, KineticCaptionSpec, OverlayCompositor, textureFromCGImage(), 2026-12-24 — Slice 5.1: Hardware VideoToolbox export ("Silver Screen"), planner, ffmpeg fallback, app icon and trademark cleanup

### Community 72 - "History"
Cohesion: 0.12
Nodes (7): Inner, a_new_edit_clears_redo(), DEFAULT_LIMIT, History, named(), old_steps_fall_off_at_the_limit(), undo_and_redo_round_trip()

### Community 74 - "prepare-test-media.sh"
Cohesion: 0.22
Nodes (24): adb_pull(), audio_summary(), count_files(), die(), dir_has(), first_real_4k10(), gen_clap_wav(), gen_synthetic_vlog_lut() (+16 more)

### Community 75 - "SessionStore"
Cohesion: 0.10
Nodes (14): .socketURL, .enginesDirectory, .assetPacksDirectory, .directory, .defaultURL, SessionStore, .recoveryDirectory, .recoveryProjectURL (+6 more)

### Community 76 - "build_lut_collection.py"
Cohesion: 0.15
Nodes (17): card_md(), creator_groups(), creator_link_md(), creators_doc(), _dart(), dart_data(), default_exposure(), default_mode() (+9 more)

### Community 77 - "LocalCommandServer"
Cohesion: 0.21
Nodes (4): CommandReplyBox, LocalCommandClient, LocalCommandServer, .isRunning

### Community 78 - "ScrubCache"
Cohesion: 0.23
Nodes (4): ScrubCache, Page, .pageCount, PageKey

### Community 79 - "CoreGraphics"
Cohesion: 0.27
Nodes (4): CoreGraphics, CoreText, ImageIO, UniformTypeIdentifiers

### Community 80 - "PlayerRenderView"
Cohesion: 0.05
Nodes (11): EditCommandObserverView, Coordinator, EditCommandReceivers, PlayerSurface, CleanFeedController, .externalDisplays, DisplayInfo, DisplayPolicy (+3 more)

### Community 81 - "ExportCodec"
Cohesion: 0.09
Nodes (19): ExportCodec, avi, .codec, .displayName, .fileExtension, .fileType, flac, gif (+11 more)

### Community 82 - "fx.rs"
Cohesion: 0.16
Nodes (13): envelope(), envelopes_multiply(), fade_ramps(), Layout, layout(), MAX_SPEED, MIN_SPEED, plain_clip_fills_the_canvas() (+5 more)

### Community 83 - "Travel, Street & Everyday (21 entries)"
Cohesion: 0.09
Nodes (22): 111. CameraRig Realistic Colors, 130. BONBOA, 131. Neagh, 134. Ross's Autumn, 136. Spring, 137. Summer, 56. Golden Hour, 57. Sunset Punch (+14 more)

### Community 84 - "steps"
Cohesion: 0.09
Nodes (21): jobs, scan, name, on, push, schedule, workflow_dispatch, permissions (+13 more)

### Community 85 - "LocalAISheet"
Cohesion: 0.14
Nodes (10): KineticCaptionStyleControls, .body, LocalAISheet, .assistantSection, .body, .busSection, .captionsSection, LocalAssistantController (+2 more)

### Community 86 - "runPhase12Livecheck"
Cohesion: 0.19
Nodes (11): benchCPUSeconds(), benchmarkSequentialDecode(), benchPeakRAMMB(), DecodeBenchmarkRow, decodeSingleFrame(), loadLutUpload(), makeExtendedGrade(), residentRAMMB() (+3 more)

### Community 87 - "MediaGroupDimension"
Cohesion: 0.14
Nodes (14): MediaGroupDimension, calendarDate, colorTag, genre, hourOfDay, .id, kiooRating, lensAspect (+6 more)

### Community 88 - "PhotoStudioModel"
Cohesion: 0.07
Nodes (15): CopiedPhotoLook, PhotoActionFlowLayout, PhotoStudioModel, .filteredItems, .picks, .selectedIssues, .selectedItem, .actionBar (+7 more)

### Community 89 - "In-Camera S5II Recipes (20 entries)"
Cohesion: 0.10
Nodes (21): 100. Romantic Memory, 81. Nairobi Chrome, 82. Kibera Classic Neg, 83. Watamu Portra, 84. Maasai Gold, 85. Kilifi Faded, 86. Lamu Eterna, 87. Karura Forest (+13 more)

### Community 90 - "FxOverlayTests"
Cohesion: 0.25
Nodes (6): BundleImage, FxOverlayTests, .logoURL, .officialLut, .realClip, RGB

### Community 91 - "PhotoItem"
Cohesion: 0.05
Nodes (34): .body, .hasLUTLabel, ExifAudit, ExifAuditIssue, .id, ExifMetadata, .apertureText, .aspectLabel (+26 more)

### Community 92 - "ScopesPanel"
Cohesion: 0.20
Nodes (6): ReferenceWipeOverlay, .body, WipeOverlay, .body, Phase 7 — Kioo Shoot-to-Edit Handoff & Performance Foundation, 2026-12-25 — Slice 7.3 (`Nuru`): Metal GPU reference wipe & Bonjour `_nuru._tcp` LAN receiver

### Community 93 - "Double"
Cohesion: 0.20
Nodes (4): ExportAudioMix, PitchCheck, AudioLoudness, Biquad

### Community 95 - ".compositeFrame"
Cohesion: 0.11
Nodes (12): CompositorLayerUniforms, fourCCString(), FrameFormat, FrameGeometry, GradeUniforms, .errorDescription, OverlayUniforms, ReferenceUniforms (+4 more)

### Community 96 - "build_manual.py"
Cohesion: 0.23
Nodes (9): build_html(), find_chrome(), git(), image_tag(), inline(), main(), render_markdown(), flush_para() (+1 more)

### Community 97 - "audiosync.rs"
Cohesion: 0.06
Nodes (44): ANALYSIS_RATE, ANALYSIS_SECONDS, CONFIDENT, find_offset(), finds_clap_offset(), finds_positive_offset(), HOP, loudest_onset() (+36 more)

### Community 98 - "NuruShootGenre"
Cohesion: 0.12
Nodes (13): OrganizerGalleryTile, NuruShootGenre, actionMotion, architecture, bts, candid, detailsMacro, group (+5 more)

### Community 99 - "LocalAssistant"
Cohesion: 0.17
Nodes (7): LocalAssistant, AssistantError, badModel, .errorDescription, failed, noEngine, .isLoaded

### Community 101 - "VoiceStudioPreset"
Cohesion: 0.10
Nodes (20): VoiceStudioDspRecipe, .isActive, VoiceStudioPreset, chipmunk, cinematicReverb, cleanVoiceover, concert, deep (+12 more)

### Community 102 - "VoicePreset"
Cohesion: 0.11
Nodes (17): VoicePreset, .ALL, Chipmunk, CinematicReverb, CleanVoiceover, Concert, Deep, DeepPodcast (+9 more)

### Community 103 - "steps"
Cohesion: 0.11
Nodes (16): jobs, macos, runs-on, steps, name, on, pull_request, push (+8 more)

### Community 104 - "TransitionKind"
Cohesion: 0.13
Nodes (13): TransitionKind, .ALL, CircleIris, Crossfade, DipBlack, GlitchCut, LightLeak, Push (+5 more)

### Community 105 - "LocalAI.swift"
Cohesion: 0.20
Nodes (6): AssistantAnswer, AssistantClip, AssistantContext, AssistantEditProposal, AssistantMessage, AssistantPrompt

### Community 106 - "LocalAITests"
Cohesion: 0.25
Nodes (7): CaptionAudio, AudioError, converterUnavailable, engineFailed, .errorDescription, noAudio, 2026-12-25 — Phase 6: Local AI (captions, GGUF assistant, command bus)

### Community 107 - "ShellLayoutPreferences"
Cohesion: 0.03
Nodes (62): Tab, .id, ingest, lan, .drawerMetrics, DrawerLayoutMetrics, LeftRailTab, audio (+54 more)

### Community 109 - "build_log_converters.py"
Cohesion: 0.25
Nodes (14): _apply(), conversion_matrix(), _inverse3(), logc3_encode(), main(), make_converter(), _matmul3(), rgb_to_xyz_matrix() (+6 more)

### Community 110 - "TrackRef"
Cohesion: 0.12
Nodes (7): overlays(), Track, TrackRef, Audio, Narration, Overlay, Video

### Community 111 - "NuruCornerStyle"
Cohesion: 0.05
Nodes (38): EnvironmentValues, .nuruCornerStyle, NuruCornerStyle, boxy, .id, .label, .radii, .radiusCard (+30 more)

### Community 112 - "MediaRating"
Cohesion: 0.18
Nodes (9): PhotoThumbCell, .body, MediaRating, circle, keep, ng, outtake, .title (+1 more)

### Community 113 - "make-demo-footage.py"
Cohesion: 0.17
Nodes (4): done(), glow(), new(), ridge()

### Community 114 - "Official & Technical (15 entries)"
Cohesion: 0.12
Nodes (16): 109. CameraRig DJI D-Log M → V-Log (Osmo Nano), 10. Like709 (Photo Style), 110. CameraRig DJI D-Log / D-Log2 / D-Log 3x → V-Log, 160. Dunna Did It Lumix V-LOG Expose To The Right LUTs, 164. Gerald Undone Panasonic V-Log LUT Pack, 165. Leeming LUT Pro 4 for Panasonic S, 1. Panasonic VLog to V709, 2. Panasonic VLog RAW → V-Log (+8 more)

### Community 115 - "AiMaskMode"
Cohesion: 0.14
Nodes (6): AiMaskMode, CoreMlMatting, MagicMask, MagicRemover, ObjectTrack, PersonCutout

### Community 117 - "ShapeMaskKind"
Cohesion: 0.13
Nodes (12): ShapeMask, ShapeMaskKind, .ALL, Circle, Ellipse, GradientLinear, GradientRadial, Heart (+4 more)

### Community 118 - "types.rs"
Cohesion: 0.06
Nodes (35): chroma_key_reference(), AiMaskInfo, AspectPresetInfo, AudioLayerInfo, ChromaKeyInfo, ClipSpec, frame_plan_info(), FrameRenderPlanInfo (+27 more)

### Community 119 - ".analyze"
Cohesion: 0.21
Nodes (6): histogram, FrameAnalysis, FrameAnalysisWorker, PausedKey, SendablePixelBuffer, 2026-12-25 — Slice 7.0 (`Nuru`): idle polling removed, off-`MainActor` analysis worker & `PlayerScreen.swift` split

### Community 120 - "OverlayItem"
Cohesion: 0.10
Nodes (22): HandwritingOverlaySpec, .cacheFingerprint, HandwritingPoint, HandwritingStroke, KineticCaptionStyle, .cacheKey, KineticHighlightStyle, colorOnly (+14 more)

### Community 121 - "AudioMixClip"
Cohesion: 0.09
Nodes (14): AudioMixClip, .effectiveAudioURL, .end, .meterKey, AudioEnvelopePoint, AudioSpatial3D, .point3D, VocalSeparationMode (+6 more)

### Community 124 - "TimelineError"
Cohesion: 0.22
Nodes (8): TimelineError, empty, .errorDescription, noVideoClips, noVideoTrack, RelinkError, .errorDescription, unreadable

### Community 125 - "ScopesPanel"
Cohesion: 0.16
Nodes (8): RelinkSheet, .body, ScopesPanel, .body, SnapshotsSheet, .body, ScopeData, 2026-12-26 — Phase 10: Lightweight Photo Studio, Kioo Pro monitoring pack and 249-photo gate

### Community 126 - "7 · Shortcuts & Cheat Sheets"
Cohesion: 0.18
Nodes (11): 5 selectable keyboard shortcut presets (Slice 8.4), 7 · Shortcuts & Cheat Sheets, Additional mouse and menu actions, Command bus quick sheet, Drawers and tactile scrubbers (Slice D2), Help → Keyboard Shortcuts (`?`) & Nuru Quick Guide, Licence and credits, Modes and shortcuts (+3 more)

### Community 127 - "KeymapManager"
Cohesion: 0.18
Nodes (11): KeyBinding, .displaySummary, KeyChord, KeymapManager, .activePreset, .basePreset, .customOverrides, ShellToolbarTests (+3 more)

### Community 128 - "AudioReverbPreset"
Cohesion: 0.17
Nodes (10): AudioReverbPreset, .avPreset, cathedral, .defaultWetDryMix, hall, .label, none, plate (+2 more)

### Community 129 - "ExportController"
Cohesion: 0.19
Nodes (5): ExportCancelFlag, .isCancelled, ExportController, 8. Added features — Slices 3.2 + 5.1 (2026-12-24), Slice 5.1 — Hardware export (AVAssetWriter + VideoToolbox)

### Community 131 - "ExportAudioMixTests"
Cohesion: 0.33
Nodes (4): ExportAudioMixTests, .clap, .realBackup, .video

### Community 132 - "PlayerScreen"
Cohesion: 0.05
Nodes (29): .viewerStage, Color, HandwritingCanvasSheet, KeyframeEditorView, .body, .existing, LayerTransform, LocalAssetBrowserView (+21 more)

### Community 133 - "TransitionEffectKind"
Cohesion: 0.14
Nodes (13): TransitionEffectKind, circleIris, crossfade, dipBlack, glitchCut, lightLeak, push, .shaderValue (+5 more)

### Community 134 - "Command bus (local tools and assistant proposals)"
Cohesion: 0.15
Nodes (11): Assistant proposals, Command bus (local tools and assistant proposals), Commands supported by Nuru macOS, Photo Studio commands (Phase 10), Switching it on, Talking to it, UI, theme and panel commands (used by screenshot automation), Assistant (GGUF chat model) (+3 more)

### Community 135 - "Black & White (12 entries)"
Cohesion: 0.15
Nodes (13): 127. Ash, 135. Winter, 71. Mono Contrast (Street B&W), 72. Mono Noir, 73. Mono Film, 74. Mono Red Filter, 75. Mono Green Filter, 76. Selenium Tone (+5 more)

### Community 136 - "Detailed cards by category"
Cohesion: 0.15
Nodes (13): ARRI & Alexa Looks, Black & White, Cinematic & Moody, Creator index, Creator recommendations at a glance (exposure / profile), Detailed cards by category, Film Emulation, Log & Colour Conversions (+5 more)

### Community 137 - "build_rough_cut"
Cohesion: 0.32
Nodes (12): append_take_to_project(), aspect_ratio_value(), build_director_cut(), build_rough_cut(), capture_sort_key(), emit_vo_bookmark(), format_vo_marker_label(), infer_media_type() (+4 more)

### Community 138 - "AudioSyncTests"
Cohesion: 0.11
Nodes (10): 5.6 Audio: mixer, speed, Clap Sync and polish, AudioDecoder, AudioDecoderError, .errorDescription, noAudioTrack, readerFailed, AudioSyncTests, .clipURL (+2 more)

### Community 139 - "Direction"
Cohesion: 0.18
Nodes (12): Direction, SquashHeight, StretchWidth, desqueeze_geometry(), desqueeze_max_factor(), desqueeze_min_factor(), desqueeze_preset_factors(), DesqueezeGeometry (+4 more)

### Community 140 - "KiooSession"
Cohesion: 0.22
Nodes (11): KiooGalleryItem, KiooLookRecipe, KiooPhotoCull, KiooRating, Circle, Keep, Ng, None (+3 more)

### Community 141 - "5 · Feature Reference"
Cohesion: 0.12
Nodes (17): 5.10 Local AI: captions, assistant and command bus, 5.11 Kioo → Nuru shoot-to-edit workflow, 5.12 Themes, modular shell and workspaces, 5.14 Editing core, `.pfilm` and Swift bridge, 5.15 Workspace tools, scopes, wipe and relink, 5.16 Multi-display and utility windows, 5.17 Help and About, 5.18 Limits in this build (+9 more)

### Community 142 - "Lightroom Presets & Grades (11 entries)"
Cohesion: 0.17
Nodes (12): 181. ALLRAD FILM_Pacific (Free LUT + Lightroom Preset), 182. ALLRAD 27 LUMIX Lightroom Presets, 183. PhotoEtMac Lumix S5 II / S5 II X Profiles, 184. Fede Ranghino Kroma Pro DC-S5 II DNG Profiles, 185. Visual Park LUMIX Color Palette, 186. Monsieur Camera Lumix S5 II / X Photo Presets, 187. Juan Melara FilmUnlimited PowerGrades, 188. Tom Bolles CinePrint35 PowerGrades (+4 more)

### Community 143 - "runNativeWrite"
Cohesion: 0.12
Nodes (16): .aspectTargetSummary, .exportOutputSize, averageBitRate(), ExportError, .errorDescription, noClips, noVideo, read (+8 more)

### Community 144 - "URL"
Cohesion: 0.25
Nodes (9): LocalEngines, .upstreamDirectory, SpeechEngine, fasterWhisper, .label, .modelName, whisperCpp, .upscaleModelsDirectory (+1 more)

### Community 145 - "Size"
Cohesion: 0.17
Nodes (9): even(), Size, .ALL, K4, K6, P1080, P1440, P480 (+1 more)

### Community 146 - "Building, packaging, releasing"
Cohesion: 0.18
Nodes (10): AppImage, Build and run, Building, packaging, releasing, Dependencies, Flatpak, Release checklist, RPM and AppImage, on Rocky 10, Run the AppImage (+2 more)

### Community 147 - "Silver Screen Export"
Cohesion: 0.18
Nodes (10): Encoders, in order of preference, Fitting a disc, From the terminal, Keep recorded pixels (anamorphic, 0.1.1), Letterboxing, Not yet, Safety, Silver Screen Export (+2 more)

### Community 148 - "2 · Essential Tier"
Cohesion: 0.18
Nodes (11): 2 · Essential Tier, Audio playback, Cut, trim, move and copy, Essential fast path check, Everyday edits, Grade, LUT and crop, Open, play and scrub, Save, recover and export (+3 more)

### Community 149 - "NuruCrashReporter"
Cohesion: 0.19
Nodes (5): NuruCrashReporter, nuruUncaughtHandler(), DiagnosticsSheet, .body, 2026-12-31 — Slice N4: Redesign Close-Out (Crash Log UI, Accessibility Audit, Manual)

### Community 150 - "KeymapPreset"
Cohesion: 0.18
Nodes (9): KeymapPreset, capCut, custom, davinciResolve, finalCutPro, .id, .label, premierePro (+1 more)

### Community 151 - "StabilizationStrength"
Cohesion: 0.17
Nodes (10): StabilizationStrength, .cropMargin, .cropPercent, .displayName, light, off, .smoothingTau, standard (+2 more)

### Community 152 - "XCTestCase"
Cohesion: 0.11
Nodes (10): KiooSheet, .body, .ingestTab, .lanPlaceholderTab, RatingFilter, all, circle, .id (+2 more)

### Community 153 - "CodingKeys"
Cohesion: 0.05
Nodes (37): CodingKeys, blurAmount, blurKind, doubleExposureBlend, doubleExposureFileName, doubleExposureOpacity, glow, grain (+29 more)

### Community 154 - "Codable"
Cohesion: 0.08
Nodes (28): KiooChapterWindow, KiooMediaCategoryTag, .colorTag, .groupTitle, KiooShootCatalog, .activeShoot, fileTags, KiooShootSession (+20 more)

### Community 156 - "UtilityWindowController"
Cohesion: 0.15
Nodes (6): ScopeWindowModel, DetachedScopesView, .body, UtilityWindowController, .isMediaPoolOpen, .isScopesOpen

### Community 158 - "CodingKeys"
Cohesion: 0.18
Nodes (11): CodingKeys, active, activeSubcategory, categoryLabel, createdAtMs, dayLabel, id, name (+3 more)

### Community 159 - "ARRI & Alexa Looks (9 entries)"
Cohesion: 0.20
Nodes (10): 112. CameraRig ARRI Like Real-Time LUT, 114. CameraRig ARRI Like 65-point LUT, 173. ARRI Look Library LogC3 (to Rec.709), 174. ARRI Look Library LogC3 (log-to-log), 175. ARRI Look Library LogC4 (log-to-log), 176. V-Log Alchemy ARRI Classic 709 (V-Log), 177. Phantom LUTs ARRI Look 5 Pack for Panasonic, 178. Filmkit Panasonic Lumix V-Log LUTs (+2 more)

### Community 160 - "Style"
Cohesion: 0.20
Nodes (8): Style, .ALL, BlackWhite, Cinema, Cold, None, Sepia, Vintage

### Community 161 - "NuruThemeID"
Cohesion: 0.13
Nodes (11): NuruThemeID, darkroomFilm, .id, .isLight, .label, .localizedLabel, .surfaceTextureKey, .toggled (+3 more)

### Community 164 - "Motion"
Cohesion: 0.20
Nodes (8): Motion, .ALL, None, Pulse, Shake, SlowZoomIn, SlowZoomOut, motions_stay_inside_the_clip()

### Community 165 - "Nuru — Phase 0: Porting Plan (audit and architecture)"
Cohesion: 0.09
Nodes (22): 0. Machine and toolchain audit, 1. Dependency audit (`Cargo.toml`, `src/`, 22,446 lines), 1a. Pure Rust — KEEP (move to `core-rs` as-is, small edits only), 1b. Linux-coupled — REPLACE, 1c. Important findings, 2. Reuse check against upstream docs, 3. Workspace blueprint, 4. Kioo ↔ Nuru interoperability (+14 more)

### Community 166 - "LocalAssetCategory"
Cohesion: 0.20
Nodes (10): LocalAssetCategory, .displayName, fonts, .id, luts, motionPresets, sfx, stickers (+2 more)

### Community 167 - "Nuru — Agent Guide (`AGENTS.md`)"
Cohesion: 0.22
Nodes (8): Build & Test, Clean-Room Boundary, Lightweight Workflow Rules, Living Handoff File, Multi-Agent Safe-Change & Handoff Standards, Nuru — Agent Guide (`AGENTS.md`), Reorient Before Editing, Token Efficiency, Tracking & Single-Base Rules

### Community 170 - "6 · Scenario Recipes"
Cohesion: 0.22
Nodes (9): 6 · Scenario Recipes, Recipe 1 — Fast cut, grade and export in Essential, Recipe 2 — Multi-clip social edit with effects in Creator, Recipe 3 — Anamorphic finish and review in Cinema Pro, Recipe 4 — Kioo shoot-to-edit handoff, Recipe 5 — 249-photo cull, grade and carousel delivery, Recipe 6 — Vertical Reels / Shorts / TikTok cut, Recipe 7 — Audio cleanup, voiceover and loudness (+1 more)

### Community 172 - "NuruTextResponderRouter"
Cohesion: 0.20
Nodes (6): NuruCommands, .body, NuruTextResponderRouter, Editroom Repository Analysis & Refinements (`robbietilton/Editroom`, MIT License), Phase 8 — Shared Contact-Sheet Theme, Clipchamp Modular Workspace & Keymap Presets, 2026-12-25 — Slices 8.5–8.6 live verification + follow-up fixes

### Community 173 - "String"
Cohesion: 0.20
Nodes (4): DiagnosticsLog, .fileURL, ExportPreflight, MediaRelink

### Community 174 - "LayerEffectKind"
Cohesion: 0.20
Nodes (9): LayerEffectKind, .ALL, ChromaticAberration, GaussianBlur, Glitch, Glow, Mosaic, Sharpen (+1 more)

### Community 175 - "kioo_import.rs"
Cohesion: 0.13
Nodes (19): default_blur_kind(), default_dx_blend(), default_mask_cx(), default_mask_cy(), default_mask_scope(), KiooFilmEditEffects, KiooScenePlan, KiooScenePlanItem (+11 more)

### Community 176 - "Log & Colour Conversions (7 entries)"
Cohesion: 0.25
Nodes (8): 166. Nuru V-Log → S-Log3 (S-Gamut3.Cine), 167. Nuru V-Log → ARRI LogC3 (AWG3, EI 800), 168. OFFWHITECOLOR V-Log → S-Log3 Conversion LUT, 169. ARRI LogC3 LUT Package, 170. ARRI LogC4 LUT Package, 171. LUTCalc (log conversion generator), 172. Nick Driftwood V-Log → ARRI LogC3 Transform LUTs, Log & Colour Conversions (7 entries)

### Community 177 - "1 · Quick-Start"
Cohesion: 0.25
Nodes (8): 1 · Quick-Start, Build and test today, First steps, Requirements, The manual itself (v2.2), The three experience tiers, What works today, Workspaces, themes and preview

### Community 178 - "3 · Creator Tier"
Cohesion: 0.25
Nodes (8): 3 · Creator Tier, Audio polish (Creator and Cinema Pro), Export in Creator, Media Pool organizer, Multi-track timeline reference, Performance, Start here, What Creator adds

### Community 179 - "ClipLook"
Cohesion: 0.18
Nodes (6): ClipLook, .isGraded, VisionReframer, WorkspaceSupportTests, 2026-12-25 — Slice 7.1 (`Nuru`): Kioo session parser & undoable rough-cut mapper in Rust core + UniFFI, 2026-12-26 — Follow-up fixes: neutral look badge, trimmed Reverse Clip, Essential effects keeper

### Community 180 - "8 · Troubleshooting & Glossary"
Cohesion: 0.25
Nodes (8): 8.1 Troubleshooting, 8.2 Glossary, 8.3 Known limits (honest notes), 8.4 Manual build and screenshot automation, 8.5 Licence and credits, 8 · Troubleshooting & Glossary, Rebuild the book, Recapture screenshots

### Community 181 - "Recording from a capture card"
Cohesion: 0.29
Nodes (6): Files, Limits in 0.1.1, Recording from a capture card, Steps, The live preview costs nothing, Two ways to record

### Community 182 - "ScopeMode"
Cohesion: 0.25
Nodes (8): ScopeMode, clipping, elZone, .id, parade, vectorscope, waveform, zebras

### Community 183 - "LUT creators — YouTube, Instagram and website links"
Cohesion: 0.29
Nodes (5): Categories in the catalog, Checked but not added, How this is used in Nuru and Kioo, LUT creators — YouTube, Instagram and website links, Quick creator index

### Community 184 - "UpscaleMode"
Cohesion: 0.29
Nodes (5): UpscaleMode, .ALL, CoreMlEsrgan2x, MetalFx2x, None

### Community 185 - "Third-party software in Phosphor Film"
Cohesion: 0.29
Nodes (6): 1. Libraries loaded at run time, 2. Codecs: never bundled, 3. Rust crates, Compiled into the program (124 crates), Third-party software in Phosphor Film, Used only while building, not shipped (16 crates)

### Community 186 - "Changelog"
Cohesion: 0.33
Nodes (5): 0.1.0 — 2026-12-19, 0.1.1 — 2026-12-20, 0.2.0 — 2026-12-22, 0.2.1 — 2026-12-23, Changelog

### Community 187 - "Codecs, the S5II/S5IIX, and the legal side"
Cohesion: 0.33
Nodes (5): Codecs, the S5II/S5IIX, and the legal side, Install commands Film shows, What decodes where, What the cameras record, Why Film includes no codecs

### Community 188 - "Anamorphic desqueeze"
Cohesion: 0.33
Nodes (5): Anamorphic desqueeze, My lenses, Seamless workflow (0.1.1), The maths (`desqueeze.rs`), The settings

### Community 189 - "PhotoFilter"
Cohesion: 0.29
Nodes (7): PhotoFilter, all, .id, outtake, picks, rejected, unrated

### Community 190 - "README.md"
Cohesion: 0.12
Nodes (14): 191-entry S5 II LUT, recipe, preset & grade collection, Add your own LUTs, Categories installed, LUMIX Lab Top 10 and the three shooting styles, LUT Library and sources, V-Log conversions and ARRI workflow, Build and test, Concept UI (+6 more)

### Community 191 - "CaptionItem"
Cohesion: 0.48
Nodes (3): CaptionItem, .id, SubtitleSRT

### Community 192 - "ReverbPreset"
Cohesion: 0.22
Nodes (8): ReverbPreset, .ALL, Cathedral, Hall, None, Plate, Room, Studio

### Community 193 - "Behind"
Cohesion: 0.40
Nodes (5): Background, Behind, Itself, Picture, Video

### Community 194 - "Decisions"
Cohesion: 0.40
Nodes (4): 0.1.0 (2026-12-19), 0.1.1 (2026-12-20), 0.2.0 (2026-12-22), Decisions

### Community 196 - "4 · Cinema Pro Tier"
Cohesion: 0.40
Nodes (5): 4 · Cinema Pro Tier, Performance warning, Scopes quick guide, Start here, What Cinema Pro adds

### Community 197 - "Nuru — Living User Manual (v2.2)"
Cohesion: 0.40
Nodes (5): Chapters (Kioo-matched 8-chapter format), Living-doc rule, Nuru — Living User Manual (v2.2), Regenerate screenshots and book, Tiers

### Community 198 - "S5II body cheat sheet"
Cohesion: 0.40
Nodes (5): Audio and storage notes, Photo Studio body capabilities, Power-save settings that drop Kioo, S5II body cheat sheet, Wi-Fi connection (Kioo)

### Community 199 - ".parse"
Cohesion: 0.50
Nodes (3): days_from_civil(), iso_epoch_ms(), offset_minutes()

### Community 200 - "fetch-luts.sh"
Cohesion: 0.80
Nodes (4): fetch_lumix(), gb_fetch(), install_lut(), fetch-luts.sh script

### Community 201 - "Security"
Cohesion: 0.40
Nodes (4): How this is checked, Reporting, Security, Supported versions

### Community 202 - "SwiftUI"
Cohesion: 0.20
Nodes (5): AppKit, Notification.Name, Notification.Name, NuruPlayer, SwiftUI

### Community 203 - "XCTestCase"
Cohesion: 0.11
Nodes (10): NuruApp, NuruBridgeTests, DirectorModeTests, KiooHandoffTests, .repoRoot, TimelinePlaybackTests, VoiceAndDisplayTests, 2026-12-29 — Phase 13 Gate: Creator OS End-to-End Sign-Off & Manual Rebuild (+2 more)

### Community 204 - "ClipFx"
Cohesion: 0.20
Nodes (4): AiMaskSpec, ClipFx, PanZoom, SpatialAudio3D

### Community 205 - "Trademarks"
Cohesion: 0.50
Nodes (3): Trademarks, What needs a new name, What's fine without asking

### Community 207 - "5.13 Photo Studio — field-to-delivery"
Cohesion: 0.25
Nodes (8): 5.13 Photo Studio — field-to-delivery, Delivery, Edit, EXIF Health Audit and Camera/Rig card, Kioo photo sync, Photo Studio limits, Scan and cull, Scopes and monitoring

### Community 208 - "KiooFilmEditEffects"
Cohesion: 0.08
Nodes (22): KiooDoubleExposureBlend, additive, balance, .label, lighten, screen, KiooEditMaskScope, background (+14 more)

### Community 209 - "LocalAssetSource"
Cohesion: 0.50
Nodes (4): LocalAssetSource, bundled, dropIn, lutLibrary

### Community 223 - "VisionStabilizerError"
Cohesion: 0.40
Nodes (5): VisionStabilizerError, cancelled, .errorDescription, noVideoTrack, unreadableMedia

### Community 224 - "TimelineClip"
Cohesion: 0.18
Nodes (5): timelineClipsFromProject(), TimelineClip, .end, .needsCompositor, .needsMetalCompositor

### Community 226 - "10. Phase 6 — Local AI (implemented 2026-12-25)"
Cohesion: 0.50
Nodes (4): 10. Phase 6 — Local AI (implemented 2026-12-25), Slice 6.2 — GGUF assistant (`llama.cpp`), Slice 6.3 — Command bus, Verified / gaps

### Community 229 - "2026-12-29 — Slice 13.3: All 26 Lumix S5II Languages Localization (`.xcstrings`) & RTL Support"
Cohesion: 0.18
Nodes (6): NuruOnboardingView, .body, QuickGuideView, .body, LocalizationTests, 2026-12-29 — Slice 13.3: All 26 Lumix S5II Languages Localization (`.xcstrings`) & RTL Support

### Community 234 - "9. Phase 3.3–3.5 + LUT library + side-panel plan (started 2026-12-24)"
Cohesion: 0.40
Nodes (5): 9. Phase 3.3–3.5 + LUT library + side-panel plan (started 2026-12-24), Side-panel layout plan (empty left/right space), Slice 3.3 — Complete timeline + session safety, Slice 3.4 — LUT Library, Slice 3.5 — Fast UI wins, aspect info, preview quality

### Community 238 - "5. Cross-App Speed, CPU/GPU & Battery Efficiency Blueprint"
Cohesion: 0.12
Nodes (15): 1. Shared Visual Language, 2. Industry-Standard UI Naming, 3. Nuru Keyboard Shortcut Presets (5 Selectable), 4. Kioo ↔ Nuru Clean-Room Feature Parity Matrix, 5. Cross-App Speed, CPU/GPU & Battery Efficiency Blueprint, Accessibility audit (Slice N4, 2026-12-31), Clipchamp-Inspired Modular Nuru Shell, Kioo (Flutter / Android — S22+ + S5II) (+7 more)

## Knowledge Gaps
- **934 isolated node(s):** `.body`, `.workspaceHeaderBar`, `.activeThemeShortLabel`, `.compactStatsLine`, `.fullDetailsText` (+929 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1969 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **33 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PlayerScreen` connect `PlayerScreen` to `StabilizationSettings`, `.scheduleAutosave`, `ExportAspectMode`, `NuruPalette`, `.analyze`, `QuickExportPreset`, `VoiceRecorder`, `View`, `KiooLanServer`, `.mono`, `.trackInfo`, `SuperResolutionUpscaler`, `RenderParameters`, `MediaOrganizerModel`, `VideoPlaybackEngine`, `LocalAssetItem`, `.applyWorkspace`, `.relinkGallery`, `.audioSidebarContent`, `Foundation`, `String`, `LutEntry`, `Sendable`, `SessionStore`, `CoreGraphics`, `ExportCodec`, `LocalAISheet`, `PhotoStudioModel`, `GuideOverlay`, `LocalAI.swift`, `ShellLayoutPreferences`, `.analyze`, `OverlayItem`, `AudioMixClip`, `ScopesPanel`, `KeymapManager`, `ExportController`, `PlayerScreen`, `runNativeWrite`, `URL`, `UtilityWindowController`, `NuruThemeID`, `LocalAssetCategory`, `String`, `ClipLook`, `ScopeMode`, `CaptionItem`, `SwiftUI`?**
  _High betweenness centrality (0.126) - this node is a cross-community bridge._
- **Are the 13 inferred relationships involving `PlayerScreen` (e.g. with `.body` and `LocalAssistantController`) actually correct?**
  _`PlayerScreen` has 13 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.body`, `.workspaceHeaderBar`, `.activeThemeShortLabel` to the rest of the system?**
  _934 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `PlayerScreen` be split into smaller, more focused modules?**
  _Cohesion score 0.025541795665634675 - nodes in this community are weakly interconnected._
- **Why does `ShapeMaskKind` connect `Sendable` to `RenderParameters`, `String`, `ShellLayoutPreferences`, `Codable`?**
  _High betweenness centrality (0.096) - this node is a cross-community bridge._
- **Should `NuruError` be split into smaller, more focused modules?**
  _Cohesion score 0.06626262626262626 - nodes in this community are weakly interconnected._
- **Why does `ChromaKeySettings` connect `RenderParameters` to `VideoPlaybackEngine`, `Sendable`, `MetalCompositorTests`, `Codable`, `TimelineClip`?**
  _High betweenness centrality (0.057) - this node is a cross-community bridge._
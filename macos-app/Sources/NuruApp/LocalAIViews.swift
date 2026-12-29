// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Phase 6 UI: Local AI sheet for captions, the GGUF assistant and command bus.

import AppKit
import NuruPlayer
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class LocalAssistantController: ObservableObject {
    @Published private(set) var isLoaded = false
    @Published private(set) var isBusy = false
    @Published private(set) var status = ""
    @Published private(set) var say = ""
    @Published private(set) var proposals: [AssistantEditProposal] = []
    private var service: LocalAssistant?
    private var messages: [AssistantMessage] = []

    var modelName: String { service?.modelPath.isEmpty == false ? URL(fileURLWithPath: service?.modelPath ?? "").lastPathComponent : "" }
    var engineAvailable: Bool { LocalEngines.llamaServer() != nil }

    func load(url: URL) {
        guard !isBusy else { return }
        unloadService()
        isBusy = true
        status = "Loading model… this can take a minute."
        Task.detached { [weak self] in
            let candidate = LocalAssistant()
            do {
                try candidate.load(modelURL: url)
                await MainActor.run {
                    self?.service = candidate
                    self?.isLoaded = true
                    self?.isBusy = false
                    self?.status = "Model loaded on 127.0.0.1 only."
                    DiagnosticsLog.log("Assistant model loaded: \(url.lastPathComponent)")
                }
            } catch {
                candidate.unload()
                await MainActor.run {
                    self?.isBusy = false
                    self?.status = error.localizedDescription
                    DiagnosticsLog.log("Assistant load failed: \(error.localizedDescription)")
                }
            }
        }
    }

    private func unloadService() {
        let old = service
        service = nil
        isLoaded = false
        if let old { Task.detached { old.unload() } }
    }

    func eject() {
        unloadService()
        say = ""
        proposals = []
        messages = []
        status = "Model ejected. Memory is free."
    }

    func ask(_ question: String, context: AssistantContext) {
        let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let service, isLoaded, !isBusy, !trimmed.isEmpty else { return }
        isBusy = true
        status = "Thinking locally…"
        let history = messages
        messages.append(AssistantMessage(user: true, text: trimmed))
        Task.detached { [weak self] in
            do {
                let answer = try service.ask(context: context, question: trimmed, history: history)
                await MainActor.run {
                    self?.messages.append(AssistantMessage(user: false, text: answer.say))
                    self?.say = answer.say
                    self?.proposals = answer.proposals
                    self?.isBusy = false
                    self?.status = answer.proposals.isEmpty
                        ? (answer.dropped > 0 ? "No valid edits (\(answer.dropped) dropped)." : "No edits proposed.")
                        : "Proposed \(answer.proposals.count) edit(s)" + (answer.dropped > 0 ? ", dropped \(answer.dropped)." : ". Nothing changes until you press Apply.")
                }
            } catch {
                await MainActor.run {
                    self?.isBusy = false
                    self?.status = error.localizedDescription
                }
            }
        }
    }

    func applied(_ count: Int) {
        proposals = []
        status = "Applied \(count) edit(s) as one transaction. Use Undo once to revert all."
        if !say.isEmpty { messages.append(AssistantMessage(user: false, text: "Applied \(count) edit(s).")) }
    }

    func discardProposals() {
        proposals = []
        status = "Proposals discarded."
    }
}

struct KineticCaptionStyleControls: View {
    @Binding var style: KineticCaptionStyle
    var onChange: () -> Void

    private let colors: [(String, UInt32)] = [
        ("Amber", 0xFFE6_A740),
        ("Cyan", 0xFF5A_C8FA),
        ("Coral", 0xFFFF_5A4C),
        ("Green", 0xFF34_C759),
        ("White", 0xFFFF_FFFF),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Toggle("Kinetic Word Highlight", isOn: $style.enabled)
                    .onChange(of: style.enabled) { _, _ in onChange() }
                if style.enabled {
                    Toggle("Scale Pop", isOn: $style.scalePop)
                        .onChange(of: style.scalePop) { _, _ in onChange() }
                }
            }
            if style.enabled {
                HStack(spacing: 8) {
                    Picker("Highlight", selection: $style.highlightStyle) {
                        ForEach(KineticHighlightStyle.allCases) { kind in
                            Text(kind.displayName).tag(kind)
                        }
                    }
                    .frame(maxWidth: 185)
                    .onChange(of: style.highlightStyle) { _, _ in onChange() }

                    HStack(spacing: 5) {
                        ForEach(colors, id: \.1) { name, argb in
                            Button {
                                style.highlightColorARGB = argb
                                style.activeTextColorARGB = (argb == 0xFFFF_FFFF || argb == 0xFFE6_A740 || argb == 0xFF5A_C8FA)
                                    ? 0xFF11_100F
                                    : 0xFFFF_FFFF
                                onChange()
                            } label: {
                                Circle()
                                    .fill(Color(
                                        .sRGB,
                                        red: Double((argb >> 16) & 0xFF) / 255.0,
                                        green: Double((argb >> 8) & 0xFF) / 255.0,
                                        blue: Double(argb & 0xFF) / 255.0,
                                        opacity: 1
                                    ))
                                    .frame(width: 14, height: 14)
                                    .overlay(
                                        Circle().strokeBorder(Color.white, lineWidth: style.highlightColorARGB == argb ? 1.5 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                            .help(name)
                        }
                    }
                }
            }
        }
        .controlSize(.small)
    }
}

struct LocalAISheet: View {
    @ObservedObject var assistant: LocalAssistantController
    let speechEngines: [SpeechEngine]
    @Binding var speechEngineIndex: Int
    @Binding var captionLanguage: String
    @Binding var kineticStyle: KineticCaptionStyle
    let captions: [CaptionItem]
    let captionStatus: String
    let isCaptioning: Bool
    var onGenerateCaptions: () -> Void
    var onCancelCaptions: () -> Void
    var onImportSRT: () -> Void
    var onExportSRT: () -> Void
    var onClearCaptions: () -> Void
    var onKineticStyleChanged: () -> Void
    var makeContext: () -> AssistantContext
    var onApplyProposals: ([AssistantEditProposal]) -> Void
    @Binding var commandBusEnabled: Bool
    var onClose: () -> Void
    @State private var question = ""

    private let languages: [(String, String)] = [
        ("Work it out", ""), ("English", "en"), ("Spanish", "es"), ("French", "fr"),
        ("German", "de"), ("Italian", "it"), ("Portuguese", "pt"), ("Polish", "pl"),
        ("Dutch", "nl"), ("Ukrainian", "uk"), ("Russian", "ru"), ("Arabic", "ar"),
        ("Hindi", "hi"), ("Japanese", "ja"), ("Korean", "ko"), ("Chinese", "zh"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Local AI").font(.title3.bold())
                Spacer()
                Text("Runs on this Mac. Nothing is uploaded.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    captionsSection
                    Divider()
                    assistantSection
                    Divider()
                    busSection
                }
                .padding(.trailing, 4)
            }
            HStack {
                Spacer()
                Button("Close", action: onClose).keyboardShortcut(.cancelAction)
            }
        }
        .padding(18)
        .frame(width: 760, height: 640)
    }

    private var captionsSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Captions").font(.headline)
            Text("Nuru mixes the timeline sound, writes short captions with a local speech model, and saves them in the project. Review them before you publish.")
                .font(.caption).foregroundStyle(.secondary)
            if speechEngines.isEmpty {
                Text(LocalEngines.noSpeechEngineMessage)
                    .font(.caption).foregroundStyle(.orange).textSelection(.enabled)
            } else {
                HStack(spacing: 10) {
                    Picker("Engine", selection: $speechEngineIndex) {
                        ForEach(Array(speechEngines.enumerated()), id: \.offset) { index, engine in
                            Text(engine.label).tag(index)
                        }
                    }
                    .frame(maxWidth: 330)
                    .disabled(isCaptioning)
                    Picker("Language", selection: $captionLanguage) {
                        ForEach(languages, id: \.1) { item in
                            Text(item.0).tag(item.1)
                        }
                    }
                    .frame(width: 170)
                    .disabled(isCaptioning)
                }
            }
            HStack(spacing: 8) {
                if isCaptioning {
                    Button("Stop Listening", action: onCancelCaptions)
                    ProgressView().controlSize(.small)
                } else {
                    Button("Write Captions", action: onGenerateCaptions)
                        .disabled(speechEngines.isEmpty)
                }
                Button("Import SRT…", action: onImportSRT).disabled(isCaptioning)
                Button("Export SRT…", action: onExportSRT).disabled(captions.isEmpty)
                Button("Clear Captions", action: onClearCaptions).disabled(captions.isEmpty || isCaptioning)
            }
            .controlSize(.small)
            if !captionStatus.isEmpty {
                Text(captionStatus).font(.caption).foregroundStyle(.secondary)
            }
            KineticCaptionStyleControls(style: $kineticStyle, onChange: onKineticStyleChanged)
            if !captions.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(captions) { caption in
                            HStack(alignment: .top, spacing: 8) {
                                Text(String(format: "%6.2f–%6.2f", caption.start, caption.end))
                                    .font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
                                Text(caption.text.replacingOccurrences(of: "\n", with: " "))
                                    .font(.caption)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 80)
                .padding(6)
                .background(Color.black.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
        }
    }

    private var assistantSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Assistant (GGUF chat model)").font(.headline)
            Text("It knows your clip list, durations and captions. It cannot see or hear the footage. It only proposes edits, and Apply uses one Undo step for the whole batch.")
                .font(.caption).foregroundStyle(.secondary)
            if !assistant.engineAvailable {
                Text("llama-server was not found. Put llama.cpp in ~/Library/Application Support/Nuru/engines/llama.cpp, or run: brew install llama.cpp")
                    .font(.caption).foregroundStyle(.orange).textSelection(.enabled)
            }
            HStack(spacing: 8) {
                if assistant.isLoaded {
                    Text(assistant.modelName).font(.caption).lineLimit(1)
                    Button("Eject") { assistant.eject() }.disabled(assistant.isBusy)
                } else {
                    Button("Choose GGUF Model…") { chooseModel() }.disabled(assistant.isBusy || !assistant.engineAvailable)
                }
                if assistant.isBusy { ProgressView().controlSize(.small) }
                if !assistant.status.isEmpty {
                    Text(assistant.status).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            if assistant.isLoaded {
                HStack(spacing: 8) {
                    TextField("Ask for an edit, e.g. rename clip 3 to Intro", text: $question)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { sendQuestion() }
                        .disabled(assistant.isBusy)
                    Button("Ask", action: sendQuestion).disabled(assistant.isBusy || question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if !assistant.say.isEmpty {
                    Text(assistant.say).font(.caption).textSelection(.enabled)
                        .padding(6).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.black.opacity(0.05)).clipShape(RoundedRectangle(cornerRadius: 5))
                }
                if !assistant.proposals.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(assistant.proposals) { proposal in
                            Text("• " + proposal.summary)
                                .font(.system(.caption, design: .monospaced))
                        }
                        HStack(spacing: 8) {
                            Button("Apply \(assistant.proposals.count) Edit(s)") {
                                onApplyProposals(assistant.proposals)
                            }
                            .buttonStyle(.borderedProminent)
                            Button("Discard") { assistant.discardProposals() }
                        }
                        .controlSize(.small)
                    }
                    .padding(6)
                    .background(Color.orange.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                }
            }
        }
    }

    private var busSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Command bus").font(.headline)
            Toggle("Let local tools control Nuru (off by default)", isOn: $commandBusEnabled)
            Text("A Unix socket at ~/Library/Application Support/Nuru/nuru.sock, permissions 0600, local only. No TCP port. Try in Terminal: Nuru --cmd '{\"cmd\":\"status\"}'")
                .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
        }
    }

    private func chooseModel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "gguf") ?? .data]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = "Load Model"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        assistant.load(url: url)
    }

    private func sendQuestion() {
        let text = question
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        question = ""
        assistant.ask(text, context: makeContext())
    }
}

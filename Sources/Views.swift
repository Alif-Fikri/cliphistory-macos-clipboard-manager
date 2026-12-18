import AppKit
import Carbon
import SwiftUI
import ServiceManagement

// MARK: - Popup

struct PopupView: View {
    @ObservedObject var store = ClipStore.shared
    var onChoose: (ClipItem) -> Void
    var onClose: () -> Void
    var onSettings: () -> Void = {}

    @State private var query = ""
    @State private var selection: UUID?
    @FocusState private var searchFocused: Bool

    private var filtered: [ClipItem] {
        let base = store.items.sorted { ($0.pinned ? 1 : 0, $0.date) > ($1.pinned ? 1 : 0, $1.date) }
        guard !query.isEmpty else { return base }
        return base.filter { $0.text?.localizedCaseInsensitiveContains(query) == true }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search clipboard history…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($searchFocused)
                    .onKeyPress(.downArrow) { move(1); return .handled }
                    .onKeyPress(.upArrow) { move(-1); return .handled }
                    .onKeyPress(.return) { chooseSelected(); return .handled }
                    .onKeyPress(.escape) { onClose(); return .handled }
                    .onKeyPress(characters: CharacterSet(charactersIn: ","), phases: .down) { press in
                        guard press.modifiers.contains(.command) else { return .ignored }
                        onSettings(); return .handled
                    }
            }
            .padding(12)
            Divider()

            if filtered.isEmpty {
                Spacer()
                Text(store.items.isEmpty ? "Nothing copied yet" : "No results")
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(filtered) { item in
                                Row(item: item, selected: item.id == selection)
                                    .id(item.id)
                                    .contentShape(Rectangle())
                                    .onTapGesture { onChoose(item) }
                                    .contextMenu {
                                        Button(item.pinned ? "Unpin" : "Pin") { store.togglePin(item) }
                                        Button("Delete", role: .destructive) { store.delete(item) }
                                    }
                            }
                        }
                        .padding(6)
                    }
                    .onChange(of: selection) { _, id in
                        if let id { proxy.scrollTo(id) }
                    }
                }
            }

            Divider()
            HStack(spacing: 14) {
                Text("↑↓ select").font(.caption).foregroundStyle(.secondary)
                Text("↩ paste").font(.caption).foregroundStyle(.secondary)
                Text("esc close").font(.caption).foregroundStyle(.secondary)
                Text("⌘, settings").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text("\(store.items.count) items").font(.caption).foregroundStyle(.secondary)
                Button(action: onSettings) {
                    Image(systemName: "gearshape").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Settings (⌘,)")
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
        }
        .frame(width: 480, height: 540)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.separator))
        .onAppear {
            selection = filtered.first?.id
            searchFocused = true
        }
        .onChange(of: query) { _, _ in selection = filtered.first?.id }
    }

    private func move(_ delta: Int) {
        let list = filtered
        guard !list.isEmpty else { return }
        let cur = list.firstIndex { $0.id == selection } ?? 0
        let next = min(max(cur + delta, 0), list.count - 1)
        selection = list[next].id
    }

    private func chooseSelected() {
        if let item = filtered.first(where: { $0.id == selection }) { onChoose(item) }
    }

    struct Row: View {
        static let relative: RelativeDateTimeFormatter = {
            let f = RelativeDateTimeFormatter()
            f.locale = Locale(identifier: "en_US")
            return f
        }()
        let item: ClipItem
        let selected: Bool

        var body: some View {
            HStack(alignment: .top, spacing: 10) {
                if item.kind == .image, let img = ClipStore.shared.image(for: item) {
                    Image(nsImage: img)
                        .resizable().scaledToFill()
                        .frame(width: 56, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                } else {
                    Image(systemName: "text.alignleft")
                        .foregroundStyle(.secondary).frame(width: 20)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.kind == .image ? "Image" : (item.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines))
                        .lineLimit(2)
                        .font(.system(size: 13))
                    Text([item.sourceApp, Row.relative.localizedString(for: item.date, relativeTo: Date())]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if item.pinned { Image(systemName: "pin.fill").font(.caption).foregroundStyle(.orange) }
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Color.accentColor.opacity(0.25) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}

// MARK: - Settings

struct SettingsView: View {
    @ObservedObject var prefs = Prefs.shared
    var onRecordingChanged: (Bool) -> Void

    @State private var recording = false
    @State private var monitor: Any?
    @State private var maxItems = ClipStore.shared.maxItems
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var trusted = AXIsProcessTrusted()
    @State private var confirmClear = false

    var body: some View {
        Form {
            Section("Shortcut") {
                HStack {
                    Text("Open clipboard history")
                    Spacer()
                    Button(recording ? "Press new shortcut… (esc to cancel)" : prefs.display) { toggleRecording() }
                        .frame(minWidth: 180)
                }
                Text("Must include at least one of ⌘, ⌃ or ⌥.").font(.caption).foregroundStyle(.secondary)
            }

            Section("History") {
                Stepper("Keep up to \(maxItems) items", value: $maxItems, in: 20...2000, step: 20)
                    .onChange(of: maxItems) { _, v in UserDefaults.standard.set(v, forKey: "maxItems") }
                Button("Clear all history (keeps pinned)…", role: .destructive) { confirmClear = true }
                    .confirmationDialog("Clear all history?", isPresented: $confirmClear) {
                        Button("Clear", role: .destructive) { ClipStore.shared.clearAll() }
                    }
            }

            Section("System") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                        catch { launchAtLogin = SMAppService.mainApp.status == .enabled }
                    }
                HStack {
                    Image(systemName: trusted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(trusted ? .green : .orange)
                    Text(trusted ? "Auto-paste enabled" : "Auto-paste needs Accessibility permission")
                    Spacer()
                    if !trusted {
                        Button("Grant access") {
                            let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
                            _ = AXIsProcessTrustedWithOptions(opts)
                        }
                    }
                }
                if !trusted {
                    Text("Without it, the item is still copied to your clipboard — just press ⌘V yourself.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 430)
        .onAppear { trusted = AXIsProcessTrusted() }
        .onReceive(Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()) { _ in
            trusted = AXIsProcessTrusted()
        }
    }

    private func toggleRecording() {
        recording ? stopRecording() : startRecording()
    }

    private func startRecording() {
        recording = true
        onRecordingChanged(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { stopRecording(); return nil }   // esc
            let mods = Prefs.carbonModifiers(from: event.modifierFlags)
            let needed = UInt32(cmdKey | controlKey | optionKey)
            guard mods & needed != 0 else { NSSound.beep(); return nil }
            prefs.set(keyCode: UInt32(event.keyCode), modifiers: mods, label: Prefs.label(for: event))
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
        recording = false
        onRecordingChanged(false)
    }
}

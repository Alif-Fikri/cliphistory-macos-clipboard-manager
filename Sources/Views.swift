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

struct KeyCap: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 15, weight: .medium, design: .rounded))
            .frame(minWidth: 30, minHeight: 30)
            .padding(.horizontal, text.count > 1 ? 8 : 0)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color(nsColor: .controlColor)))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.primary.opacity(0.12)))
            .shadow(color: .black.opacity(0.18), radius: 0, x: 0, y: 1)
    }
}

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 6)
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.05)))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
        }
    }
}

struct SettingsView: View {
    @ObservedObject var prefs = Prefs.shared
    var onRecordingChanged: (Bool) -> Void

    @State private var recording = false
    @State private var monitor: Any?
    @State private var hint: String?
    @State private var maxItems = ClipStore.shared.maxItems
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var confirmClear = false
    @FocusState private var limitFocused: Bool

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        VStack(spacing: 20) {
            header

            Card(title: "Shortcut") {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Open clipboard history").font(.system(size: 13, weight: .medium))
                        Text(hint ?? "Click the keys, then press a new combination.")
                            .font(.caption)
                            .foregroundStyle(hint == nil ? Color.secondary : Color.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Button(action: toggleRecording) {
                        if recording {
                            Text("Press keys…")
                                .font(.system(size: 13, weight: .medium))
                                .padding(.horizontal, 12).frame(height: 30)
                                .background(RoundedRectangle(cornerRadius: 7).fill(Color.accentColor.opacity(0.15)))
                                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accentColor, lineWidth: 1.5))
                        } else {
                            HStack(spacing: 4) {
                                ForEach(Array(prefs.parts.enumerated()), id: \.offset) { _, p in KeyCap(text: p) }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .help("Click to change the shortcut")
                }
            }

            Card(title: "History") {
                HStack {
                    Text("Keep up to").font(.system(size: 13, weight: .medium))
                    Spacer()
                    TextField("", value: $maxItems, format: .number.grouping(.never))
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .frame(width: 64)
                        .focused($limitFocused)
                        .onSubmit { maxItems = min(max(maxItems, 20), 2000); limitFocused = false }
                    Text("items").foregroundStyle(.secondary)
                    Stepper("", value: $maxItems, in: 20...2000, step: 20)
                        .labelsHidden()
                        .onChange(of: maxItems) { _, v in
                            let c = min(max(v, 20), 2000)
                            if c != v { maxItems = c } else { UserDefaults.standard.set(c, forKey: "maxItems") }
                        }
                }
                Divider().padding(.vertical, 11)
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Clear history").font(.system(size: 13, weight: .medium))
                        Text("Pinned items are kept.").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Clear…", role: .destructive) { confirmClear = true }
                        .confirmationDialog("Clear all history?", isPresented: $confirmClear) {
                            Button("Clear", role: .destructive) { ClipStore.shared.clearAll() }
                        } message: { Text("Pinned items will stay.") }
                }
            }

            Card(title: "General") {
                Toggle(isOn: $launchAtLogin) {
                    Text("Launch at login").font(.system(size: 13, weight: .medium))
                }
                .toggleStyle(.switch)
                .onChange(of: launchAtLogin) { _, on in
                    do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                    catch { launchAtLogin = SMAppService.mainApp.status == .enabled }
                }
            }

            HStack {
                Link("GitHub", destination: URL(string: "https://github.com/Alif-Fikri/cliphistory-macos-clipboard-manager")!)
                Spacer()
                Text("Open source · MIT License")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
        }
        .padding(22)
        .frame(width: 480)
        .contentShape(Rectangle())
        .onTapGesture { limitFocused = false }
        .onAppear { DispatchQueue.main.async { limitFocused = false } }
    }

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "doc.on.clipboard")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(.white)
            }
            .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text("ClipHistory").font(.title2.weight(.semibold))
                Text("Version \(version) · Clipboard manager for macOS")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private func toggleRecording() {
        recording ? stopRecording() : startRecording()
    }

    private func startRecording() {
        recording = true
        hint = nil
        onRecordingChanged(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { stopRecording(); return nil }   // esc
            let mods = Prefs.carbonModifiers(from: event.modifierFlags)
            let code = UInt32(event.keyCode)
            guard Prefs.isValid(keyCode: code, modifiers: mods) else {
                NSSound.beep()
                hint = "Use ⌘⇧, ⌥ or ⌃ with a key (plain ⌘ shortcuts like ⌘V are reserved)."
                return nil
            }
            prefs.set(keyCode: code, modifiers: mods, label: Prefs.label(for: event))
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

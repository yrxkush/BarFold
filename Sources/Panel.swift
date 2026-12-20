import SwiftUI
import AppKit

@MainActor
final class Control: ObservableObject {
    @Published var expanded = false
    @Published var previewHidden = true
    @Published var hasUndo = false
    @Published var pending = false
    @Published var detail: String?
    @Published var issue: String?
    @Published var retryOnWake = false
    private var selected: URL?
    var canRetry: Bool { selected != nil }
    private let history = SavedFile()
    init(preview: Bool = false) {
        guard !preview else { return }
        loadUndo()
    }
    func loadUndo() {
        do { hasUndo = try history.load() != nil }
        catch { issue = error.localizedDescription }
    }

    func run(restore: Bool = false, onWake: Bool = false) {
        guard !pending else { return }
        if onWake && (!hasUndo || !retryOnWake || selected == nil) { return }
        if restore { retryOnWake = false }
        pending = true
        defer { pending = false }
        if selected == nil {
            let panel = NSOpenPanel()
            panel.title = "Control Center preferences"
            panel.message = "Choose this Preferences folder for Control Center. BarFold needs its menu bar list to \(restore ? "restore" : "hide") the white icon."
            panel.prompt = restore ? "Allow and Restore" : "Allow and Hide"
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.canCreateDirectories = false
            panel.allowsMultipleSelection = false
            panel.directoryURL = Item.folder
            panel.showsHiddenFiles = true
            guard panel.runModal() == .OK, let url = panel.url else { return }
            guard MacSettings.isExpectedFolder(url) else {
                issue = "Select the Preferences folder under group.com.apple.controlcenter. The selected folder was left untouched."
                return
            }
            selected = url
        }
        guard let folder = selected else { return }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        issue = nil
        detail = nil
        do {
            let tool = Visibility(io: try MacSettings(selected: folder), undo: history)
            if restore {
                try tool.restore()
                detail = "Original visibility settings restored. macOS decides when to show the icon."
            } else {
                try tool.hide(refresh: hasUndo)
                detail = "Settings saved. Check the menu bar. If the icon returns, choose Reapply."
            }
        } catch {
            selected = nil
            retryOnWake = false
            issue = error.localizedDescription
        }
        loadUndo()
    }
}

struct BarSample: View {
    var hidden: Bool
    var body: some View {
        ZStack(alignment: .topTrailing) {
            LinearGradient(colors: [Color(red: 0.13, green: 0.18, blue: 0.48), Color(red: 0.15, green: 0.36, blue: 0.86), Color(red: 0.44, green: 0.68, blue: 1.0)], startPoint: .topTrailing, endPoint: .bottomLeading)
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                Path { p in
                    p.move(to: CGPoint(x: 0, y: h))
                    p.addCurve(to: CGPoint(x: w, y: h * 0.34), control1: CGPoint(x: w * 0.32, y: h * 0.12), control2: CGPoint(x: w * 0.62, y: h * 1.48))
                    p.addLine(to: CGPoint(x: w, y: h))
                    p.closeSubpath()
                }.fill(LinearGradient(colors: [.white.opacity(0.22), .indigo.opacity(0.45)], startPoint: .leading, endPoint: .trailing))
            }
            HStack(spacing: 15) {
                Spacer()
                if !hidden {
                    ZStack {
                        Image(systemName: "square.3.layers.3d")
                        Image(systemName: "cursorarrow").font(.system(size: 10, weight: .bold)).shadow(color: .blue, radius: 1).offset(x: 4, y: 4)
                    }
                }
                Image(systemName: "moon.fill")
                Image(systemName: "wifi")
                Image(systemName: "battery.75percent")
                Image(systemName: "switch.2")
                Text("9:08").font(.system(size: 13, weight: .semibold)).monospacedDigit()
            }.font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
             .padding(.horizontal, 17).frame(height: 35).background(.black.opacity(0.14))
             .overlay(alignment: .bottom) { Divider().background(.white.opacity(0.2)) }
            HStack {
                Text("Preview").font(.system(size: 11, weight: .medium))
                Spacer()
                Text(hidden ? "Icon hidden" : "Icon visible").font(.system(size: 11, weight: .medium))
            }
            .padding(.horizontal, 15).padding(.bottom, 12).foregroundStyle(.white.opacity(0.95))
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: 86)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hidden ? "Preview with icon hidden" : "Preview with icon visible")
    }
}

struct Panel: View {
    @ObservedObject var control: Control
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Menu bar visibility").font(.system(size: 23, weight: .bold))
                Text("Hide the white System & App Protection Override icon. Raycast and Wispr Flow keep their permissions.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
            }
            VStack(spacing: 10) {
                BarSample(hidden: control.previewHidden)
                Picker("Preview", selection: $control.previewHidden) {
                    Text("With icon").tag(false)
                    Text("Without icon").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width: 222)
            }.frame(maxWidth: .infinity)
            Divider()
            VStack(alignment: .leading, spacing: 9) {
                Label("One shared icon", systemImage: "info.circle")
                    .font(.system(size: 13, weight: .semibold))
                Text("This hides the white indicator for all apps that share it. Other Live Activities and app permissions stay unchanged.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
                if control.hasUndo {
                    Toggle("Reapply after wake while BarFold is open", isOn: $control.retryOnWake)
                        .disabled(!control.hasUndo || control.pending || !control.canRetry)
                }
                DisclosureGroup("Access and undo", isExpanded: $control.expanded) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Choose the Control Center Preferences folder when prompted. Press ⇧⌘G in the picker and paste the path below if needed.")
                        Text("~/Library/Group Containers/group.com.apple.controlcenter/Library/Preferences")
                            .font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                        Text("BarFold saves your original visibility settings on this Mac. Reopen BarFold and choose Restore before deleting it. Keep Live Activity off for the two apps in System Settings.")
                    }.foregroundStyle(.secondary).font(.callout).fixedSize(horizontal: false, vertical: true).padding(.top, 5)
                }
            }
            if let issue = control.issue {
                Label(issue, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            } else if let detail = control.detail {
                Label(detail, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                Text(control.hasUndo ? "Original settings saved on this Mac." : "You’ll choose the Control Center preferences folder.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                Button("Restore") { control.run(restore: true); if !control.hasUndo { control.previewHidden = false } }
                    .disabled(!control.hasUndo)
                Spacer()
                Button(control.hasUndo ? "Reapply" : "Hide icon") {
                    control.run()
                    if control.hasUndo { control.previewHidden = true }
                }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }.controlSize(.large).disabled(control.pending)
        }.padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 22).frame(width: 448)
         .fixedSize(horizontal: false, vertical: true)
    }
}

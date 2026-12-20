import AppKit
import SwiftUI

final class Delegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct BarFoldApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    @StateObject private var control = Control()
    var body: some Scene {
        Window("BarFold", id: "main") {
            Panel(control: control)
                .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)) { _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { control.run(onWake: true) }
                }
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        .commands { CommandGroup(replacing: .newItem) { EmptyView() } }
    }
}

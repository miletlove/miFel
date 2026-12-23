import AppKit
import SwiftUI

final class MiFelAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct MiFelApp: App {
    @NSApplicationDelegateAdaptor(MiFelAppDelegate.self) private var appDelegate
    @State private var appState = AppState()

    var body: some Scene {
        Window("miFel", id: "main") {
            MainSplitView()
                .environment(appState)
                .frame(minWidth: 900, minHeight: 580)
                .tint(MiFelTheme.brandInk)
        }
        .defaultSize(width: 1120, height: 720)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新建随记") {
                    appState.openNewEntryEditor()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("开始 / 停止录音") {
                    appState.triggerQuickRecord()
                }
                .keyboardShortcut("r", modifiers: .command)

                Divider()

                Button("回到今天") {
                    appState.goToToday()
                }
                .keyboardShortcut("t", modifiers: .command)

                Button("全库搜索") {
                    appState.focusSearchTick += 1
                }
                .keyboardShortcut("f", modifiers: .command)
            }

            CommandGroup(after: .sidebar) {
                Button("切换日程与计划栏") {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        appState.showInspector.toggle()
                    }
                }
                .keyboardShortcut("\\", modifiers: .command)
            }
        }

        Settings {
            SettingsView()
                .environment(appState)
        }
    }
}

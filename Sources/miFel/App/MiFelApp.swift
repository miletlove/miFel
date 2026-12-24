import AppKit
import SwiftUI

final class MiFelAppDelegate: NSObject, NSApplicationDelegate {
    weak var mainWindow: NSWindow?
    var openMainWindowAction: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            Task { @MainActor in
                self.showMainWindow()
            }
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        let hasAnyVisibleWindow = NSApp.windows.contains { $0.isVisible && $0.canBecomeKey }
        if !hasAnyVisibleWindow {
            Task { @MainActor in
                self.showMainWindow()
            }
        }
    }

    @MainActor
    func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)

        if let window = mainWindow, window.isMiniaturized {
            window.deminiaturize(nil)
            window.makeKeyAndOrderFront(nil)
            return
        }

        openMainWindowAction?()

        DispatchQueue.main.async { [weak self] in
            NSApp.activate(ignoringOtherApps: true)
            if let window = self?.mainWindow ?? NSApp.windows.first(where: { $0.canBecomeMain }) {
                if window.isMiniaturized {
                    window.deminiaturize(nil)
                }
                window.makeKeyAndOrderFront(nil)
            }
        }
    }
}

private struct MainWindowAccessor: NSViewRepresentable {
    let onResolve: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                onResolve(window)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                onResolve(window)
            }
        }
    }
}

@main
struct MiFelApp: App {
    @NSApplicationDelegateAdaptor(MiFelAppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow
    @State private var appState = AppState()

    var body: some Scene {
        Window("miFel", id: "main") {
            MainSplitView()
                .environment(appState)
                .frame(minWidth: 900, minHeight: 580)
                .tint(MiFelTheme.brandInk)
                .background(
                    MainWindowAccessor { window in
                        appDelegate.mainWindow = window
                        appDelegate.openMainWindowAction = { [openWindow] in
                            openWindow(id: "main")
                        }
                    }
                )
        }
        .defaultSize(width: 1120, height: 720)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新建随记") {
                    appDelegate.showMainWindow()
                    appState.openNewEntryEditor()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("开始 / 停止录音") {
                    appDelegate.showMainWindow()
                    appState.triggerQuickRecord()
                }
                .keyboardShortcut("r", modifiers: .command)

                Divider()

                Button("回到今天") {
                    appDelegate.showMainWindow()
                    appState.goToToday()
                }
                .keyboardShortcut("t", modifiers: .command)

                Button("前一天") {
                    appDelegate.showMainWindow()
                    appState.shiftSelectedDay(by: -1)
                }
                .keyboardShortcut("[", modifiers: .command)

                Button("后一天") {
                    appDelegate.showMainWindow()
                    appState.shiftSelectedDay(by: 1)
                }
                .keyboardShortcut("]", modifiers: .command)

                Divider()

                Button("全库搜索") {
                    appDelegate.showMainWindow()
                    appState.focusSearchTick += 1
                }
                .keyboardShortcut("f", modifiers: .command)

                Button("导出为 Markdown...") {
                    appDelegate.showMainWindow()
                    appState.exportCurrentViewAsMarkdown()
                }
                .keyboardShortcut("e", modifiers: .command)
            }

            CommandGroup(after: .sidebar) {
                Button("切换日程与计划栏") {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
                        appState.showInspector.toggle()
                    }
                }
                .keyboardShortcut("\\", modifiers: .command)
            }

            CommandGroup(before: .windowList) {
                Button("打开主窗口") {
                    appDelegate.showMainWindow()
                }
                .keyboardShortcut("0", modifiers: .command)
                Divider()
            }
        }

        MenuBarExtra("miFel", systemImage: "book.pages") {
            MenuBarQuickCaptureView {
                appDelegate.showMainWindow()
            }
            .environment(appState)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(appState)
        }
    }
}

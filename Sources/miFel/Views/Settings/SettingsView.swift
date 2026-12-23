import AppKit
import AVFoundation
import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Form {
            Section("本地数据目录（Vault）") {
                VStack(alignment: .leading, spacing: 8) {
                    Text(appState.vaultURL.path)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)

                    HStack(spacing: 10) {
                        Button("更改文件夹...") {
                            chooseVaultFolder()
                        }
                        Button("在 Finder 中打开") {
                            try? appState.store.ensureVaultRootExists()
                            NSWorkspace.shared.open(appState.vaultURL)
                        }
                    }

                    Text("切换目录为安全纯切换：若目标文件夹已有数据将直接载入，原目录文件不会被删除或覆盖。")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 2)
            }

            Section("系统日历") {
                HStack {
                    Text("权限状态")
                    Spacer()
                    Text(calendarStatusLabel)
                        .foregroundStyle(appState.calendarService.authorizationState == .authorized ? .green : .secondary)
                }

                if appState.calendarService.authorizationState == .authorized {
                    Picker("新建日程默认写入", selection: Binding(
                        get: { appState.defaultCalendarID },
                        set: { appState.defaultCalendarID = $0 }
                    )) {
                        Text("系统默认日历").tag("")
                        ForEach(appState.calendarService.writableCalendars) { cal in
                            Text(cal.title).tag(cal.id)
                        }
                    }
                } else {
                    Button("请求日历权限") {
                        Task { await appState.requestCalendarAccess() }
                    }
                }
            }

            Section("麦克风录音") {
                HStack {
                    Text("权限状态")
                    Spacer()
                    Text(micStatusLabel)
                        .foregroundStyle(AVCaptureDevice.authorizationStatus(for: .audio) == .authorized ? .green : .secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 340)
    }

    private var calendarStatusLabel: String {
        switch appState.calendarService.authorizationState {
        case .authorized: return "已授权"
        case .notDetermined: return "未请求"
        case .denied: return "已拒绝"
        }
    }

    private var micStatusLabel: String {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return "已授权"
        case .notDetermined: return "首次录音时请求"
        case .denied, .restricted: return "已拒绝"
        @unknown default: return "未知"
        }
    }

    private func chooseVaultFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "选择数据目录"
        panel.directoryURL = appState.vaultURL.deletingLastPathComponent()
        if panel.runModal() == .OK, let url = panel.url {
            appState.switchVault(to: url)
        }
    }
}

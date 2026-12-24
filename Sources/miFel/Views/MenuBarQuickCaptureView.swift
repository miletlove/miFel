import SwiftUI

struct MenuBarQuickCaptureView: View {
    @Environment(AppState.self) private var appState
    let onOpenMainWindow: () -> Void

    @State private var mode: CaptureMode = .note
    @State private var text: String = ""
    @State private var feedback: String?

    enum CaptureMode: String, CaseIterable {
        case note = "速记"
        case plan = "今日待办"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(MiFelTheme.accent)
                        .frame(width: 7, height: 7)
                    Text("miFel 速记")
                        .font(.system(size: 13, weight: .semibold))
                }
                Spacer()
                Picker("", selection: $mode) {
                    ForEach(CaptureMode.allCases, id: \.self) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 132)
                .controlSize(.small)
            }

            if mode == .note {
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("随时记下一句想法（支持 #标签）…")
                            .font(.system(size: 13))
                            .foregroundStyle(.tertiary)
                            .padding(.top, 6)
                            .padding(.leading, 6)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $text)
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)
                        .frame(height: 88)
                        .padding(4)
                }
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(MiFelTheme.elevatedSurface)
                )
            } else {
                TextField("输入今日待办，回车保存…", text: $text)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(MiFelTheme.elevatedSurface)
                    )
                    .onSubmit(submit)
            }

            HStack {
                Button("打开主窗口") {
                    onOpenMainWindow()
                }
                .font(.system(size: 12))
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)

                Spacer()

                if let feedback {
                    Text(feedback)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(MiFelTheme.accent)
                }

                Button(action: submit) {
                    Text("保存")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(MiFelTheme.brandInkForeground)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                      ? MiFelTheme.brandInk.opacity(0.28)
                                      : MiFelTheme.brandInk)
                        )
                }
                .buttonStyle(.plain)
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.return, modifiers: .command)
            }
        }
        .padding(14)
        .frame(width: 310)
    }

    private func submit() {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        if mode == .note {
            appState.addQuickNoteFromMenuBar(cleaned)
            feedback = "已记入今日"
        } else {
            appState.addQuickPlanFromMenuBar(cleaned)
            feedback = "已加入待办"
        }
        text = ""
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            feedback = nil
        }
    }
}

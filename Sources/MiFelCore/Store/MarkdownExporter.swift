import Foundation

public enum MarkdownExporter {
    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    public static func export(title: String, entries: [Entry], plans: [PlanItem] = []) -> String {
        var lines: [String] = []
        lines.append("# \(title)")
        lines.append("")

        if !plans.isEmpty {
            lines.append("## 计划与待办")
            lines.append("")
            for plan in plans {
                let box = plan.isCompleted ? "x" : " "
                let scopeLabel = plan.scope == .weekly ? " *(周计划)*" : ""
                lines.append("- [\(box)] \(plan.title)\(scopeLabel)")
            }
            lines.append("")
        }

        if !entries.isEmpty {
            lines.append("## 随记时间线")
            lines.append("")
            let grouped = Dictionary(grouping: entries, by: \.dayKey)
            let dayKeys = grouped.keys.sorted(by: >)
            let showDaySubheadings = dayKeys.count > 1

            for dayKey in dayKeys {
                if showDaySubheadings {
                    lines.append("### \(dayKey)")
                    lines.append("")
                }
                let dayEntries = (grouped[dayKey] ?? []).sorted(by: VaultStore.entrySort)
                for entry in dayEntries {
                    var meta: [String] = [timeFormatter.string(from: entry.createdAt)]
                    if entry.isPinned { meta.append("★ 收藏") }
                    if let mood = entry.mood, !mood.isEmpty { meta.append("状态：\(mood)") }
                    lines.append("#### \(meta.joined(separator: " · "))")
                    lines.append("")

                    if !entry.text.isEmpty {
                        lines.append(entry.text)
                        lines.append("")
                    }
                    if let audio = entry.audio {
                        let secs = Int(audio.duration.rounded())
                        lines.append("- 语音附件：`\(audio.relativePath)`（\(secs)s）")
                    }
                    for img in entry.images {
                        lines.append("- 图片附件：`\(img.relativePath)`（\(img.width)×\(img.height)）")
                    }
                    if !entry.allTags.isEmpty {
                        let tags = entry.allTags.map { "#\($0)" }.joined(separator: " ")
                        lines.append("")
                        lines.append("标签：\(tags)")
                    }
                    lines.append("")
                    lines.append("---")
                    lines.append("")
                }
            }
        }

        return lines.joined(separator: "\n")
    }
}

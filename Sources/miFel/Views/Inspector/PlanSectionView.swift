import MiFelCore
import SwiftUI

struct PlanSectionView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedScope: PlanScope = .daily
    @State private var newPlanTitle: String = ""

    private var displayedPlans: [PlanItem] {
        selectedScope == .daily ? appState.activeDailyPlans : appState.activeWeeklyPlans
    }

    private var isTodayContext: Bool {
        appState.activeContextDayKey == appState.todayKey
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("计划与待办", systemImage: "checklist")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 2) {
                    scopePill(title: isTodayContext ? "今日" : "当日", scope: .daily)
                    scopePill(title: isTodayContext ? "本周" : "当周", scope: .weekly)
                }
                .padding(2)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(MiFelTheme.elevatedSurface))
            }

            if selectedScope == .daily && isTodayContext && appState.overdueDailyPlanCount > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.uturn.forward.circle")
                        .font(.system(size: 12))
                        .foregroundStyle(MiFelTheme.accent)
                    Text("\(appState.overdueDailyPlanCount) 项过往未完成")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("顺延") {
                        appState.rolloverOverduePlans()
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .buttonStyle(.plain)
                    .foregroundStyle(MiFelTheme.accent)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(MiFelTheme.accentSoft)
                )
            }

            HStack(spacing: 6) {
                TextField(selectedScope == .daily ? "添加当日计划，回车保存..." : "添加本周计划，回车保存...", text: $newPlanTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .onSubmit(submitNewPlan)

                if !newPlanTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button(action: submitNewPlan) {
                        Image(systemName: "return")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7.5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(MiFelTheme.canvas)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(MiFelTheme.subtleBorder, lineWidth: 0.75)
            )

            if displayedPlans.isEmpty {
                Text(selectedScope == .daily ? "暂无当日待办" : "暂无当周计划")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 4) {
                    ForEach(displayedPlans) { plan in
                        PlanRowView(plan: plan)
                    }
                }
            }
        }
    }

    private func scopePill(title: String, scope: PlanScope) -> some View {
        let active = selectedScope == scope
        return Button {
            withAnimation(.easeInOut(duration: 0.14)) {
                selectedScope = scope
            }
        } label: {
            Text(title)
                .font(.system(size: 11, weight: active ? .semibold : .regular))
                .foregroundStyle(active ? MiFelTheme.brandInkForeground : .secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .fill(active ? MiFelTheme.brandInk : .clear)
                )
        }
        .buttonStyle(.plain)
    }

    private func submitNewPlan() {
        appState.addPlan(title: newPlanTitle, scope: selectedScope)
        newPlanTitle = ""
    }
}

private struct PlanRowView: View {
    @Environment(AppState.self) private var appState
    let plan: PlanItem
    @State private var isHovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    appState.togglePlan(plan)
                }
            } label: {
                Image(systemName: plan.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14.5))
                    .foregroundStyle(plan.isCompleted ? MiFelTheme.brandInk : .secondary)
                    .padding(.top, 0.5)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2.5) {
                Text(plan.title)
                    .font(.system(size: 12.5))
                    .strikethrough(plan.isCompleted, color: .secondary)
                    .foregroundStyle(plan.isCompleted ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let entryID = plan.sourceEntryId, let dayKey = plan.sourceEntryDayKey {
                    Button {
                        appState.jumpToEntry(dayKey: dayKey, entryID: entryID)
                    } label: {
                        Label("来自随记", systemImage: "arrow.up.left")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(MiFelTheme.accent)
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 4)

            if isHovering {
                Button {
                    appState.deletePlan(plan)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("删除计划")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovering ? MiFelTheme.hoverSurface : .clear)
        )
        .onHover { isHovering = $0 }
    }
}

import SwiftUI

struct InspectorView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text(appState.activeContextDayKey == appState.todayKey ? "今日安排" : appState.activeContextDayKey)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                }

                CalendarSectionView()

                Divider().overlay(MiFelTheme.subtleBorder)

                PlanSectionView()
            }
            .padding(16)
        }
        .frame(minWidth: 256, idealWidth: 282, maxWidth: 330)
        .background(MiFelTheme.inspectorSurface)
    }
}

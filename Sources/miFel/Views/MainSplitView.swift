import SwiftUI

struct MainSplitView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        ZStack(alignment: .bottom) {
            NavigationSplitView {
                SidebarView()
            } detail: {
                HSplitView {
                    TimelineView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if appState.showInspector {
                        InspectorView()
                            .frame(minWidth: 256, idealWidth: 282, maxWidth: 330, maxHeight: .infinity)
                    }
                }
            }
            .navigationSplitViewStyle(.balanced)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        appState.goToToday()
                    } label: {
                        Label("今天", systemImage: "calendar")
                    }
                    .help("回到今天 (⌘T)")

                    Button {
                        appState.openNewEntryEditor()
                    } label: {
                        Label("写一条", systemImage: "square.and.pencil")
                    }
                    .help("新建随记 (⌘N)")

                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            appState.showInspector.toggle()
                        }
                    } label: {
                        Label("日程与计划", systemImage: "sidebar.right")
                    }
                    .help("显示或隐藏右侧日程计划栏 (⌘\\)")
                }
            }
            .sheet(item: $state.calendarEventDraft) { draft in
                NewCalendarEventSheet(draft: draft, defaultCalendarID: appState.defaultCalendarID)
                    .environment(appState)
            }

            if let notice = appState.statusNotice {
                Text(notice)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(MiFelTheme.brandInkForeground)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(MiFelTheme.brandInk)
                            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
                    )
                    .padding(.bottom, 18)
                    .allowsHitTesting(false)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if let imageURL = appState.lightboxImageURL {
                ImageLightboxView(imageURL: imageURL) {
                    appState.lightboxImageURL = nil
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: appState.statusNotice)
        .animation(.easeInOut(duration: 0.16), value: appState.lightboxImageURL != nil)
    }
}

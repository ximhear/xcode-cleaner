import SwiftUI

struct ContentView: View {
    @Environment(CleanerViewModel.self) private var model
    @AppStorage(SettingsKey.autoScan) private var autoScan = true

    var body: some View {
        @Bindable var model = model

        NavigationSplitView {
            SidebarView(selection: $model.sidebarSelection)
                .navigationSplitViewColumnWidth(min: 230, ideal: 260)
        } detail: {
            // 상단 디스크 막대와 하단 선택 바는 고정하고, 가운데만 남은 높이를 쓴다.
            // 가운데 내용이 창보다 커지면 분할 뷰 전체가 위아래로 밀려 잘리므로 최소 높이를 0으로 둔다.
            VStack(spacing: 0) {
                DiskUsageBar()
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                Divider()
                detail
                    .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
                    .layoutPriority(-1)
                Divider()
                SelectionBar()
            }
        }
        .toolbar {
            ToolbarItem {
                Button {
                    Task { await model.scanAll() }
                } label: {
                    Label("다시 스캔", systemImage: "arrow.clockwise")
                }
                .help("모든 항목을 다시 스캔해요")
                .disabled(model.isScanningAny)
            }
        }
        .sheet(isPresented: Binding(
            get: { model.isSheetPresented },
            set: { if !$0 { model.dismissSheet() } }
        )) {
            CleanupSheet()
        }
        .task {
            if autoScan && !model.hasScanned {
                await model.scanAll()
            } else {
                model.refreshDisk()
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch model.sidebarSelection {
        case .category(let category):
            CategoryDetailView(category: category)
                .id(category)
        case .overview, nil:
            OverviewView()
        }
    }
}

#Preview {
    ContentView()
        .environment(CleanerViewModel.preview)
        .frame(width: 1000, height: 640)
}

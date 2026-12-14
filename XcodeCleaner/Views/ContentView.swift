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
            detail
                .safeAreaInset(edge: .top, spacing: 0) {
                    DiskUsageBar()
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(.bar)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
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

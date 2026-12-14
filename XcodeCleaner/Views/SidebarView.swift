import SwiftUI

struct SidebarView: View {
    @Environment(CleanerViewModel.self) private var model
    @Binding var selection: SidebarItem?

    var body: some View {
        List(selection: $selection) {
            Label("전체 요약", systemImage: "chart.bar.xaxis")
                .tag(SidebarItem.overview)

            Section("정리 대상") {
                ForEach(CleanupCategory.allCases) { category in
                    row(for: category)
                        .tag(SidebarItem.category(category))
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func row(for category: CleanupCategory) -> some View {
        HStack(spacing: 6) {
            Label(category.title, systemImage: category.systemImage)
                .lineLimit(1)
            Spacer(minLength: 4)
            trailing(for: category)
        }
    }

    @ViewBuilder
    private func trailing(for category: CleanupCategory) -> some View {
        switch model.state(for: category) {
        case .scanning:
            ProgressView()
                .controlSize(.small)
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .accessibilityLabel("스캔 실패")
        case .loaded(let result):
            VStack(alignment: .trailing, spacing: 0) {
                Text(result.totalBytes.byteString)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                let count = model.selectedCount(in: category)
                if count > 0 {
                    Text("\(count)개 선택")
                        .font(.caption2)
                        .foregroundStyle(.tint)
                }
            }
        case .idle:
            EmptyView()
        }
    }
}

#Preview {
    SidebarView(selection: .constant(.overview))
        .environment(CleanerViewModel.preview)
        .frame(width: 260, height: 500)
}

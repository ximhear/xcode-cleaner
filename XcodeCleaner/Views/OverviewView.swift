import SwiftUI

/// 카테고리별 크기를 한눈에 보여주는 첫 화면.
struct OverviewView: View {
    @Environment(CleanerViewModel.self) private var model

    var body: some View {
        let categories = CleanupCategory.allCases.sorted {
            model.totalBytes(in: $0) > model.totalBytes(in: $1)
        }
        let largest = max(1, categories.first.map { model.totalBytes(in: $0) } ?? 1)

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                    ForEach(categories) { category in
                        row(category, largest: largest)
                    }
                }
            }
            .padding(20)
        }
        .navigationTitle("전체 요약")
    }

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Xcode 관련 항목")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Text(model.totalXcodeBytes.byteString)
                    .font(.system(size: 34, weight: .bold))
                    .monospacedDigit()
            }
            Spacer()
            Button("선택 모두 해제") { model.deselectEverything() }
            Button("추천 항목 모두 선택") { model.selectRecommendedEverywhere() }
                .buttonStyle(.borderedProminent)
        }
        .disabled(model.isScanningAny)
    }

    private func row(_ category: CleanupCategory, largest: Int64) -> some View {
        let bytes = model.totalBytes(in: category)
        return GridRow {
            Button {
                model.sidebarSelection = .category(category)
            } label: {
                Label(category.title, systemImage: category.systemImage)
                    .frame(minWidth: 170, alignment: .leading)
            }
            .buttonStyle(.plain)

            Group {
                if model.state(for: category).isScanning {
                    ProgressView()
                        .controlSize(.small)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ProgressView(value: Double(bytes), total: Double(largest))
                        .tint(category.risk.color)
                        .accessibilityLabel(category.title)
                }
            }
            .gridColumnAlignment(.leading)

            Text(bytes.byteString)
                .monospacedDigit()
                .frame(minWidth: 80, alignment: .trailing)

            RiskBadge(risk: category.risk)
        }
    }
}

#Preview {
    OverviewView()
        .environment(CleanerViewModel.preview)
        .frame(width: 720, height: 520)
}

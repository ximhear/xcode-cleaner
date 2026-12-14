import SwiftUI

struct CategoryDetailView: View {
    @Environment(CleanerViewModel.self) private var model
    let category: CleanupCategory

    @State private var searchText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CategoryHeader(category: category)
                .padding(20)
            Divider()
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .searchable(text: $searchText, placement: .toolbar, prompt: "이름 검색")
        .navigationTitle(category.title)
    }

    @ViewBuilder
    private var content: some View {
        switch model.state(for: category) {
        case .idle, .scanning:
            ProgressView("스캔 중…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ContentUnavailableView(
                "스캔하지 못했어요",
                systemImage: "exclamationmark.triangle",
                description: Text(message)
            )
        case .loaded(let result):
            VStack(spacing: 0) {
                if !result.errors.isEmpty {
                    ScanWarning(errors: result.errors)
                }
                if result.items.isEmpty {
                    ContentUnavailableView(
                        "정리할 항목이 없어요",
                        systemImage: "checkmark.circle"
                    )
                } else {
                    CleanupItemTable(items: filtered(result.items))
                        .frame(minHeight: 0, maxHeight: .infinity)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private func filtered(_ items: [CleanupItem]) -> [CleanupItem] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return items }
        return items.filter {
            $0.name.localizedCaseInsensitiveContains(query)
                || ($0.detail?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }
}

private struct CategoryHeader: View {
    @Environment(CleanerViewModel.self) private var model
    let category: CleanupCategory

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Label(category.title, systemImage: category.systemImage)
                    .font(.title2.bold())
                RiskBadge(risk: category.risk)
                Spacer()
                Text(model.totalBytes(in: category).byteString)
                    .font(.title2)
                    .monospacedDigit()
            }
            Text(category.summary)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("추천 항목 선택") { model.selectRecommended(in: category) }
                Button("모두 선택") { model.selectAll(in: category) }
                Button("선택 해제") { model.deselectAll(in: category) }
            }
            .controlSize(.small)
            .disabled(model.items(in: category).isEmpty)
        }
    }
}

private struct ScanWarning: View {
    let errors: [String]

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("일부 폴더를 읽지 못했어요. 시스템 설정 > 개인정보 보호 및 보안 > 전체 디스크 접근 권한에서 이 앱을 허용하면 해결될 수 있어요.")
                ForEach(errors.prefix(3), id: \.self) { error in
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.yellow.opacity(0.12))
    }
}

/// 체크박스, 이름, 크기, 마지막 사용일 표.
struct CleanupItemTable: View {
    @Environment(CleanerViewModel.self) private var model
    let items: [CleanupItem]

    @State private var sortOrder = [KeyPathComparator(\CleanupItem.sizeBytes, order: .reverse)]
    @State private var highlighted = Set<CleanupItem.ID>()

    var body: some View {
        Table(items.sorted(using: sortOrder), selection: $highlighted, sortOrder: $sortOrder) {
            TableColumn("") { item in
                Toggle("선택", isOn: Binding(
                    get: { model.isSelected(item) },
                    set: { model.setSelected(item, $0) }
                ))
                .labelsHidden()
                .toggleStyle(.checkbox)
                .disabled(!item.isSelectable)
                .help(item.disabledReason ?? "")
            }
            .width(24)

            TableColumn("이름", value: \.name) { item in
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.name)
                        .lineLimit(1)
                    if let detail = item.detail {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .opacity(item.isSelectable ? 1 : 0.5)
            }

            TableColumn("크기", value: \.sizeBytes) { item in
                Text(item.sizeBytes.byteString)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 80, ideal: 90, max: 120)

            TableColumn("마지막 사용", value: \.sortDate) { item in
                if let date = item.lastModified {
                    Text(date, format: .relative(presentation: .named))
                        .foregroundStyle(.secondary)
                } else {
                    Text(verbatim: "—")
                        .foregroundStyle(.secondary)
                }
            }
            .width(min: 90, ideal: 110, max: 150)
        }
        .contextMenu(forSelectionType: CleanupItem.ID.self) { ids in
            let picked = items.filter { ids.contains($0.id) }
            Button("선택") { picked.forEach { model.setSelected($0, true) } }
            Button("선택 해제") { picked.forEach { model.setSelected($0, false) } }
            if picked.contains(where: { $0.url != nil }) {
                Divider()
                Button("Finder에서 보기") { model.revealInFinder(picked) }
            }
        } primaryAction: { ids in
            model.revealInFinder(items.filter { ids.contains($0.id) })
        }
    }
}

struct RiskBadge: View {
    let risk: RiskLevel

    var body: some View {
        Text("위험도 \(risk.title)")
            .font(.caption.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(risk.color)
            .background(risk.color.opacity(0.15), in: Capsule())
    }
}

extension RiskLevel {
    var color: Color {
        switch self {
        case .low: .green
        case .medium: .orange
        case .high: .red
        }
    }
}

#Preview {
    CategoryDetailView(category: .derivedData)
        .environment(CleanerViewModel.preview)
        .frame(width: 720, height: 480)
}

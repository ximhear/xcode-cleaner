import SwiftUI

/// 확인 → 진행 → 결과 시트.
struct CleanupSheet: View {
    @Environment(CleanerViewModel.self) private var model

    var body: some View {
        Group {
            switch model.phase {
            case .idle:
                EmptyView()
            case .confirming(let runningApps):
                ConfirmCleanupView(runningApps: runningApps)
            case .running(let done, let total, let current):
                CleanupProgressView(done: done, total: total, current: current)
            case .finished(let report):
                CleanupResultView(report: report)
            }
        }
        .padding(20)
        .frame(width: 540)
        .interactiveDismissDisabled(isRunning)
    }

    private var isRunning: Bool {
        if case .running = model.phase { true } else { false }
    }
}

private struct ConfirmCleanupView: View {
    @Environment(CleanerViewModel.self) private var model
    @AppStorage(SettingsKey.deleteMode) private var defaultMode: DeleteMode = .trash
    @State private var mode: DeleteMode = .trash
    let runningApps: [String]

    var body: some View {
        let items = model.selectedItems.sorted { $0.sizeBytes > $1.sizeBytes }
        let total = model.selectedBytes

        VStack(alignment: .leading, spacing: 14) {
            Text("\(items.count)개 항목, \(total.byteString)를 정리할까요?")
                .font(.title3.bold())

            if !runningApps.isEmpty {
                Label {
                    Text("\(runningApps.joined(separator: ", ")) 실행 중이에요. 종료한 뒤 정리하는 게 안전해요.")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.yellow)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            }

            List(items) { item in
                HStack {
                    Text(item.category.title)
                        .foregroundStyle(.secondary)
                    Text(item.name)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Text(item.sizeBytes.byteString)
                        .monospacedDigit()
                }
            }
            .frame(minHeight: 180, maxHeight: 280)

            Picker("삭제 방식", selection: $mode) {
                ForEach(DeleteMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.radioGroup)

            if items.contains(where: { $0.removal.usesSimctl }) {
                Text("시뮬레이터 기기와 런타임은 휴지통을 거치지 않고 바로 삭제돼요.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Spacer()
                Button("취소", role: .cancel) { model.dismissSheet() }
                    .keyboardShortcut(.cancelAction)
                Button("정리하기", role: .destructive) { model.startCleanup(mode: mode) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(items.isEmpty)
            }
        }
        .onAppear { mode = defaultMode }
    }
}

private struct CleanupProgressView: View {
    @Environment(CleanerViewModel.self) private var model
    let done: Int
    let total: Int
    let current: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("정리하는 중…")
                .font(.title3.bold())
            ProgressView(value: Double(done), total: Double(max(total, 1))) {
                Text(current)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } currentValueLabel: {
                Text("\(done) / \(total)")
                    .monospacedDigit()
            }
            HStack {
                Spacer()
                Button("중지") { model.stopCleanup() }
            }
        }
    }
}

private struct CleanupResultView: View {
    @Environment(CleanerViewModel.self) private var model
    let report: CleanupReport

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label {
                Text("\(report.freedBytes.byteString) 확보")
            } icon: {
                Image(systemName: report.failures.isEmpty ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(report.failures.isEmpty ? .green : .orange)
            }
            .font(.title.bold())

            Text("\(report.removedCount)개 항목을 정리했어요.")
                .foregroundStyle(.secondary)

            if report.wasStopped {
                Text("중지해서 나머지 항목은 건너뛰었어요.")
                    .foregroundStyle(.secondary)
            }

            if !report.failures.isEmpty {
                Text("정리하지 못한 항목")
                    .font(.headline)
                List(report.failures) { failure in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(failure.name)
                        Text(failure.reason)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(minHeight: 120, maxHeight: 220)
            }

            HStack {
                Spacer()
                Button("닫기") { model.dismissSheet() }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}

#Preview("확인") {
    let model = CleanerViewModel.preview
    model.phase = .confirming(runningApps: ["Xcode"])
    return CleanupSheet().environment(model)
}

#Preview("결과") {
    let model = CleanerViewModel.preview
    model.phase = .finished(CleanupReport(
        freedBytes: 52_300_000_000,
        removedCount: 13,
        failures: [.init(name: "iOS 18.2", reason: "권한이 없어요.")]
    ))
    return CleanupSheet().environment(model)
}

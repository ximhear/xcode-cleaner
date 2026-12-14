import SwiftUI

/// 시동 디스크 전체, 사용, 남은 용량과 그중 Xcode 항목이 차지하는 양.
struct DiskUsageBar: View {
    @Environment(CleanerViewModel.self) private var model

    var body: some View {
        if let disk = model.disk {
            content(disk)
        } else if let error = model.diskError {
            Label(error, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.secondary)
        } else {
            ProgressView()
                .controlSize(.small)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func content(_ disk: DiskUsage) -> some View {
        let xcode = min(model.totalXcodeBytes, disk.usedBytes)
        let otherUsed = disk.usedBytes - xcode

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Label(disk.volumeName, systemImage: "internaldrive")
                    .font(.headline)
                Spacer()
                Text("사용 \(disk.usedBytes.byteString) / 전체 \(disk.totalBytes.byteString)")
                    .monospacedDigit()
                Text("남음 \(disk.availableBytes.byteString)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            StackedBar(segments: [
                .init(value: otherUsed, color: .accentColor.opacity(0.75)),
                .init(value: xcode, color: .orange),
                .init(value: disk.availableBytes, color: .secondary.opacity(0.2)),
            ])
            .frame(height: 14)
            .accessibilityElement()
            .accessibilityLabel("디스크 사용량")
            .accessibilityValue("전체 \(disk.totalBytes.byteString) 중 \(disk.usedBytes.byteString) 사용, Xcode 항목 \(xcode.byteString)")

            HStack(spacing: 16) {
                legend(color: .accentColor.opacity(0.75), title: "기타 사용", value: otherUsed)
                legend(color: .orange, title: "Xcode 항목", value: xcode)
                legend(color: .secondary.opacity(0.2), title: "남은 공간", value: disk.availableBytes)
            }
            .font(.caption)
        }
    }

    private func legend(color: Color, title: LocalizedStringKey, value: Int64) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(title)
            Text(value.byteString)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}

struct StackedBar: View {
    struct Segment {
        let value: Int64
        let color: Color
    }

    let segments: [Segment]

    var body: some View {
        GeometryReader { proxy in
            let total = max(1, segments.reduce(0) { $0 + max(0, $1.value) })
            HStack(spacing: 0) {
                ForEach(segments.indices, id: \.self) { index in
                    let segment = segments[index]
                    Rectangle()
                        .fill(segment.color)
                        .frame(width: proxy.size.width * CGFloat(max(0, segment.value)) / CGFloat(total))
                }
            }
            .clipShape(Capsule())
        }
    }
}

#Preview {
    DiskUsageBar()
        .environment(CleanerViewModel.preview)
        .padding()
        .frame(width: 700)
}

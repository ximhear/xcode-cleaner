import SwiftUI

/// 하단 바: 선택 합계와 정리 버튼.
struct SelectionBar: View {
    @Environment(CleanerViewModel.self) private var model

    var body: some View {
        let count = model.selectedItems.count
        HStack {
            Text("선택 \(count)개 · \(model.selectedBytes.byteString)")
                .font(.headline)
                .monospacedDigit()
            Spacer()
            Button("정리…") { model.requestCleanup() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(count == 0 || model.isScanningAny)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }
}

#Preview {
    SelectionBar()
        .environment(CleanerViewModel.preview)
        .frame(width: 700)
}

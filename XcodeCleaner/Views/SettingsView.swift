import SwiftUI

struct SettingsView: View {
    @AppStorage(SettingsKey.deleteMode) private var deleteMode: DeleteMode = .trash
    @AppStorage(SettingsKey.staleDays) private var staleDays = SettingsKey.defaultStaleDays
    @AppStorage(SettingsKey.autoScan) private var autoScan = true

    var body: some View {
        Form {
            Picker("기본 삭제 방식", selection: $deleteMode) {
                ForEach(DeleteMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }

            Stepper(value: $staleDays, in: 1...365) {
                Text("오래된 항목 기준: \(staleDays)일")
            }
            Text("DerivedData와 기기 지원 파일 중 이 기간 동안 쓰지 않은 것을 추천 항목으로 골라요.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Toggle("실행할 때 자동으로 스캔", isOn: $autoScan)
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview {
    SettingsView()
}

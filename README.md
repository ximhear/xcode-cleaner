# Xcode Cleaner

Xcode를 쓰면서 쌓이는 DerivedData, 캐시, 오래된 시뮬레이터 런타임과 기기를 크기순으로 보여주고, 고른 항목만 지워 저장공간을 확보하는 macOS 앱입니다. 화면 상단에 시동 디스크의 전체 용량, 사용량, 남은 공간과 그중 Xcode 항목이 차지하는 양을 함께 보여줍니다.

기획서: [docs/PLANNING.md](docs/PLANNING.md)

## 요구 사항

- Xcode 27.2 (Swift 6.4), macOS Tahoe 26.6 이상에서 빌드
- 실행: macOS 26.0 이상
- App Sandbox를 쓰지 않습니다. `~/Library/Developer` 아래를 읽고 `xcrun simctl`을 실행해야 하기 때문입니다. App Store 배포 대상이 아닙니다.

## 실행

```sh
open XcodeCleaner.xcodeproj   # Xcode에서 ⌘R
```

명령줄 빌드와 테스트:

```sh
xcodebuild -project XcodeCleaner.xcodeproj -scheme XcodeCleaner -destination 'platform=macOS' build test
```

서명은 "Sign to Run Locally"(`CODE_SIGN_IDENTITY = -`)로 되어 있어 개인 Mac에서 바로 실행됩니다.

## 정리 대상

| 카테고리 | 위치 | 지우는 방법 | 위험도 |
| --- | --- | --- | --- |
| DerivedData | `~/Library/Developer/Xcode/DerivedData` | 휴지통/영구 | 낮음 |
| 시뮬레이터 런타임 | `xcrun simctl runtime list` | `simctl runtime delete` | 중간 |
| 사용 불가 시뮬레이터 | `xcrun simctl list devices` | `simctl delete` | 낮음 |
| 시뮬레이터 기기 | `~/Library/Developer/CoreSimulator/Devices` | `simctl delete` | 높음 |
| 시뮬레이터 캐시 | `~/Library/Developer/CoreSimulator/Caches` | 휴지통/영구 | 낮음 |
| 기기 지원 파일 | `~/Library/Developer/Xcode/* DeviceSupport` | 휴지통/영구 | 중간 |
| 아카이브 | `~/Library/Developer/Xcode/Archives` | 휴지통/영구 | 높음 |
| SwiftUI 프리뷰 | `~/Library/Developer/Xcode/UserData/Previews` | 휴지통/영구 | 낮음 |
| Xcode 캐시 | `~/Library/Caches/com.apple.dt.Xcode` | 휴지통/영구 | 낮음 |
| SwiftPM 캐시 | `~/Library/Caches/org.swift.swiftpm` | 휴지통/영구 | 낮음 |
| 기기 로그 | `~/Library/Developer/Xcode/iOS Device Logs` | 휴지통/영구 | 낮음 |
| 문서 캐시 | `~/Library/Developer/Xcode/DocumentationCache` | 휴지통/영구 | 낮음 |

## 권한

일부 폴더를 읽지 못하면 해당 카테고리에 경고가 뜹니다. 시스템 설정 > 개인정보 보호 및 보안 > 전체 디스크 접근 권한에서 앱을 허용하세요.

## 안전장치

- 기본 삭제 방식은 휴지통 이동입니다. 영구 삭제는 확인 시트에서 고릅니다.
- 파일 삭제는 위 표의 폴더 아래만 허용하고, 심볼릭 링크를 따라가 밖을 가리키면 거부합니다.
- 실행 중인 시뮬레이터와 시스템이 관리하는 런타임은 선택할 수 없습니다.
- 아카이브와 시뮬레이터 기기는 기본 선택하지 않습니다.

## 구조

```
XcodeCleaner/
  App/          @main
  Models/       CleanupCategory, CleanupItem, DiskUsage
  Services/     스캐너, 크기 계산, simctl, 삭제, 기본 선택 규칙
  ViewModels/   CleanerViewModel (@Observable, @MainActor)
  Views/        SwiftUI 화면
  Resources/    Assets, Localizable.xcstrings (한국어, 영어)
XcodeCleanerTests/  Swift Testing
```

프로젝트 파일은 폴더 동기화 그룹을 쓰므로 소스 파일을 추가해도 프로젝트 파일을 고칠 필요가 없습니다. Xcode 27.2의 JSON 프로젝트 형식(`.xcproj`)으로 바꾸려면 프로젝트의 File inspector에서 Project Format을 JSON으로 고르세요.

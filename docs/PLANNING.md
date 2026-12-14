# Xcode Cleaner 기획서

작성일: 2026-12-14 · 대상: Xcode 27.2 (Swift 6.4) · 실행 환경: macOS 26.0 이상

## 1. 개요

Xcode Cleaner는 Xcode를 쓰면서 쌓이는 빌드 산출물, 캐시, 오래된 시뮬레이터를 찾아 크기순으로 보여주는 macOS 앱이다. 사용자는 지울 항목을 골라 저장공간을 확보한다. 화면 상단에는 디스크 전체 용량과 사용량을 항상 보여준다.

## 2. 목표와 비목표

### 목표

- 앱 실행 후 10초 이내(일반적인 개발 Mac, DerivedData 50 GB 기준)에 모든 카테고리 스캔 결과를 보여준다.
- 정리 대상 12개 카테고리를 항목 단위로 나열하고 크기, 마지막 수정일, 위험도를 표시한다.
- 체크한 항목만 지우고, 지운 뒤 확보된 용량과 디스크 사용량을 갱신한다.
- 기본 삭제는 휴지통 이동이라 실수해도 되돌릴 수 있다.
- 디스크 전체 용량, 사용량, 남은 공간, Xcode 관련 항목 합계를 막대 하나로 보여준다.

### 비목표 (1차 버전)

- Xcode 외 개발 도구 캐시(Homebrew, CocoaPods, node_modules, Gradle)
- 예약 정리, 메뉴바 상주, 알림
- 여러 Xcode 버전 동시 설치 환경의 버전별 분리 표시
- App Store 배포(샌드박스 불가)

## 3. 사용자 흐름

1. 앱을 실행하면 디스크 요약이 바로 보이고, 모든 카테고리 스캔이 자동으로 시작된다.
2. 카테고리별로 스캔이 끝나는 대로 사이드바에 합계 크기가 채워진다.
3. 사용자가 사이드바에서 카테고리를 고르면 오른쪽에 항목 목록이 크기순으로 보인다.
4. 사용자는 항목 체크박스를 켜고 끈다. 기본 선택 규칙(5장)에 따라 일부는 미리 체크되어 있다.
5. 하단 바에 "선택 N개 · X GB"가 실시간으로 표시된다.
6. "정리" 버튼을 누르면 확인 시트가 열려 지울 항목 목록, 합계, 삭제 방식(휴지통/영구)을 보여준다.
7. 사용자가 확인하면 항목을 하나씩 처리하며 진행률을 보여준다.
8. 끝나면 결과 시트에 확보 용량, 실패 항목과 이유를 보여주고 해당 카테고리를 다시 스캔한다.

분기:

- 6에서 "취소" → 아무것도 바꾸지 않고 목록으로 돌아간다.
- 7 진행 중 "중지" → 남은 항목을 건너뛰고 8로 간다.
- Xcode나 Simulator가 실행 중이면 6의 시트 상단에 경고를 띄우고, 영향을 받는 항목(DerivedData, 부팅된 시뮬레이터)을 표시한다. 부팅된 시뮬레이터 기기는 선택할 수 없다.
- 권한 오류로 읽지 못한 폴더는 카테고리에 "일부 읽기 실패" 배지를 달고, 설명에 전체 디스크 접근 권한 안내를 넣는다.

## 4. 화면 명세

### 4.1 메인 창

```
┌──────────────────────────────────────────────────────────────────┐
│ Macintosh HD   [■■■■■■■■■■■■▓▓▓▓░░░░░░░]   사용 412 / 994 GB      │
│                 사용 중  Xcode 항목  남음       남음 582 GB  ⟳ 다시 스캔 │
├────────────────────┬─────────────────────────────────────────────┤
│ 카테고리            │ DerivedData                     38.2 GB    │
│ ▸ DerivedData 38 GB│ 앱을 빌드할 때 생기는 중간 산출물. 지워도 다음 빌드 │
│ ▸ 런타임     21 GB │ 때 다시 만들어진다.          위험도: 낮음         │
│ ▸ 기기 지원  12 GB │ ┌─┬──────────────────┬─────────┬──────────┐ │
│ ▸ 시뮬레이터  9 GB │ │☑│ MyApp-abcd…      │ 12.1 GB │ 3일 전    │ │
│   …                │ │☑│ Other-efgh…      │  8.4 GB │ 2개월 전  │ │
│                    │ └─┴──────────────────┴─────────┴──────────┘ │
│                    │ [모두 선택] [선택 해제]       ⌕ 검색          │
├────────────────────┴─────────────────────────────────────────────┤
│ 선택 14개 · 52.3 GB                         [Finder에서 보기] [정리] │
└──────────────────────────────────────────────────────────────────┘
```

| 요소 | 내용 | 동작 |
| --- | --- | --- |
| 디스크 요약 막대 | 시동 디스크 이름, 전체, 사용, 남음. 사용 중 구간 안에 Xcode 항목 합계를 다른 색으로 | "다시 스캔"은 전체 재스캔 |
| 사이드바 | 카테고리 이름, 아이콘, 합계 크기, 스캔 중이면 작은 스피너 | 선택하면 오른쪽 목록 전환. 사이드바 맨 위 "전체 요약" 항목 |
| 카테고리 머리말 | 이름, 합계, 설명 한두 문장, 위험도 배지 | 없음 |
| 항목 표 | 체크박스, 이름, 부가 정보(예: 런타임 버전, 기기 OS), 크기, 마지막 수정일 | 열 머리글로 정렬, 행 더블클릭은 Finder에서 보기 |
| 하단 바 | 전체 선택 수와 합계 크기 | "정리"는 선택 0개면 비활성 |

상태:

- 로딩: 사이드바 크기 자리에 스피너, 항목 표에 `ProgressView("스캔 중…")`
- 빈 상태: "정리할 항목이 없어요" 문구와 체크 아이콘
- 오류: 카테고리 머리말 아래 노란 경고 상자에 오류 문장

### 4.2 전체 요약 (사이드바 첫 항목)

카테고리별 크기를 가로 막대 목록으로 보여주고, 각 막대 옆에 "기본 선택만 선택" 버튼을 둔다. 맨 위에 "추천 항목 모두 선택" 버튼.

### 4.3 정리 확인 시트

```
┌───────────────────────────────────────┐
│ 14개 항목, 52.3 GB를 정리할까요?          │
│ ⚠ Xcode가 실행 중이에요. DerivedData는     │
│   Xcode를 종료한 뒤 지우는 게 안전해요.     │
│ ┌───────────────────────────────────┐ │
│ │ DerivedData · MyApp-abcd  12.1 GB  │ │
│ │ 런타임 · iOS 18.2         7.9 GB   │ │
│ │ …                                  │ │
│ └───────────────────────────────────┘ │
│ 삭제 방식: (●) 휴지통으로 이동 ( ) 영구 삭제 │
│ 시뮬레이터 기기와 런타임은 휴지통을 거치지 않고  │
│ 바로 삭제돼요.                            │
│                       [취소] [정리하기]    │
└───────────────────────────────────────┘
```

### 4.4 진행 및 결과 시트

진행 중에는 `ProgressView(value:)`와 현재 항목 이름, "중지" 버튼. 끝나면 "52.3 GB 확보" 큰 글씨, 실패 목록(항목, 이유), "닫기".

### 4.5 설정 (⌘,)

| 설정 | 기본값 |
| --- | --- |
| 기본 삭제 방식 | 휴지통으로 이동 |
| "오래된" 기준 (DerivedData, 기기 지원) | 30일 |
| 실행 시 자동 스캔 | 켬 |

## 5. 정리 대상 명세

경로의 `~`는 사용자 홈. 위험도는 지웠을 때의 비용이다.

| ID | 이름 | 위치 | 항목 단위 | 지우는 방법 | 위험도 | 기본 선택 |
| --- | --- | --- | --- | --- | --- | --- |
| derivedData | DerivedData | `~/Library/Developer/Xcode/DerivedData` | 하위 폴더 하나(ModuleCache.noindex 포함) | 휴지통/영구 | 낮음 | 30일 넘게 수정 안 된 것 |
| simulatorRuntimes | 시뮬레이터 런타임 | `xcrun simctl runtime list -j` | 런타임 하나 | `xcrun simctl runtime delete <identifier>` | 중간 | 플랫폼별 최신 버전이 아닌 것 |
| unavailableSimulators | 사용 불가 시뮬레이터 | `xcrun simctl list devices -j` 중 `isAvailable == false` | 기기 하나 | `xcrun simctl delete <UDID>` | 낮음 | 전부 |
| simulatorDevices | 시뮬레이터 기기 | `~/Library/Developer/CoreSimulator/Devices/<UDID>` | 사용 가능한 기기 하나 | `xcrun simctl delete <UDID>` | 높음 | 없음 |
| simulatorCaches | 시뮬레이터 캐시 | `~/Library/Developer/CoreSimulator/Caches` | 하위 폴더 하나 | 휴지통/영구 | 낮음 | 전부 |
| deviceSupport | 기기 지원 파일 | `~/Library/Developer/Xcode/{iOS,watchOS,tvOS,visionOS,macOS} DeviceSupport` | 버전 폴더 하나 | 휴지통/영구 | 중간 | 30일 넘게 수정 안 된 것 |
| archives | 아카이브 | `~/Library/Developer/Xcode/Archives/*/*.xcarchive` | 아카이브 하나 | 휴지통/영구 | 높음 | 없음 |
| previews | SwiftUI 프리뷰 | `~/Library/Developer/Xcode/UserData/Previews` | 하위 폴더 하나 | 휴지통/영구 | 낮음 | 전부 |
| xcodeCaches | Xcode 캐시 | `~/Library/Caches/com.apple.dt.Xcode` | 폴더 전체 하나 | 휴지통/영구 | 낮음 | 전부 |
| swiftPMCaches | SwiftPM 캐시 | `~/Library/Caches/org.swift.swiftpm` | 폴더 전체 하나 | 휴지통/영구 | 낮음 | 전부 |
| deviceLogs | 기기 로그 | `~/Library/Developer/Xcode/iOS Device Logs` | 폴더 전체 하나 | 휴지통/영구 | 낮음 | 전부 |
| documentationCache | 문서 캐시 | `~/Library/Developer/Xcode/DocumentationCache` | 폴더 전체 하나 | 휴지통/영구 | 낮음 | 전부 |

세부 규칙:

- 시뮬레이터 기기 크기는 `Devices/<UDID>` 폴더 크기로 계산한다. 런타임 크기는 `simctl runtime list -j`의 `sizeBytes`를 쓴다.
- 부팅된(`state == "Booted"`) 시뮬레이터는 목록에 보이지만 선택할 수 없다.
- 런타임 중 `deletable == false`인 것은 선택할 수 없다.
- 존재하지 않는 폴더는 카테고리 크기 0, 빈 상태로 보인다.
- 런타임은 휴지통을 거치지 않는다. 시뮬레이터 기기 삭제도 simctl을 통해서만 한다.

## 6. 데이터 모델

| 타입 | 필드 | 설명 |
| --- | --- | --- |
| `CleanupCategory` (enum, String) | 5장의 ID들 | `title`, `summary`, `risk`, `systemImage` 계산 속성 |
| `RiskLevel` (enum) | `low`, `medium`, `high` | 배지 색: 초록, 주황, 빨강 |
| `CleanupItem` (struct, Identifiable, Sendable) | `id: String`, `category`, `name`, `detail: String?`, `url: URL?`, `sizeBytes: Int64`, `lastModified: Date?`, `removal: Removal`, `isSelectable: Bool`, `disabledReason: String?` | 목록 한 줄 |
| `Removal` (enum) | `file(URL)`, `simulatorDevice(udid)`, `simulatorRuntime(identifier)` | 지우는 방법 |
| `CategoryScanResult` | `category`, `items`, `errors: [String]` | 카테고리 스캔 결과 |
| `DiskUsage` | `volumeName`, `totalBytes`, `availableBytes`, `usedBytes` | 디스크 요약 |
| `CleanupReport` | `freedBytes`, `failures: [(CleanupItem, String)]` | 정리 결과 |

카테고리 상태: `idle → scanning → loaded(result) | failed(error)`. 정리 후 해당 카테고리는 다시 `scanning`.

## 7. 안전 규칙

- 경로 삭제는 위 표의 루트 경로 아래에 있는 항목만 허용한다. 실행 직전에 경로가 루트의 하위인지 다시 확인한다(심볼릭 링크 해석 후).
- 기본 삭제 방식은 휴지통. 영구 삭제는 확인 시트에서 매번 고른다.
- 높음 위험도 항목은 기본 선택하지 않는다.
- 외부 명령은 `/usr/bin/xcrun`을 인자 배열로 실행한다. 셸을 거치지 않는다.
- 앱은 관리자 권한을 요청하지 않는다. 런타임 삭제가 권한 문제로 실패하면 실패 목록에 이유를 보여준다.

## 8. 비기능 요구

- 성능: 카테고리는 병렬로 스캔하고, 결과는 카테고리 단위로 바로 보여준다.
- 동시성: Swift 6 엄격한 동시성, UI 상태는 메인 액터.
- 현지화: 한국어 기본, 영어 제공(String Catalog).
- 접근성: 모든 아이콘 버튼에 레이블, 위험도는 색과 글자를 함께 표시.
- 권한: 샌드박스 없음. 일부 폴더는 전체 디스크 접근 권한 없이도 읽힌다. 실패 시 안내만 한다.

## 9. 수용 기준

- [ ] 앱 실행 시 디스크 막대에 전체, 사용, 남음 용량이 Finder 정보 창과 1 GB 이내 차이로 표시된다.
- [ ] 12개 카테고리가 사이드바에 모두 보이고 각 합계가 표시된다.
- [ ] DerivedData 항목 크기가 `du -sk` 결과와 5% 이내로 맞는다.
- [ ] 시뮬레이터 런타임 목록이 `xcrun simctl runtime list`와 일치한다.
- [ ] 부팅된 시뮬레이터는 체크할 수 없다.
- [ ] 아무것도 선택하지 않으면 "정리" 버튼이 비활성이다.
- [ ] 휴지통 방식으로 정리하면 항목이 휴지통에 있고, 다시 스캔하면 목록에서 사라진다.
- [ ] 정리 후 결과 시트의 확보 용량이 선택 합계와 같거나 실패 항목만큼 적다.
- [ ] 단위 테스트가 모두 통과한다(스캐너, 크기 계산, simctl JSON 파싱, 경로 안전 검사).

## 10. 구현 순서

1. 프로젝트 뼈대: 앱 타깃, 테스트 타깃, 빈 창.
2. 모델과 디스크 요약 서비스, 상단 막대.
3. 파일 기반 카테고리 스캐너와 크기 계산, 테스트.
4. simctl 서비스(기기, 런타임) JSON 파싱, 테스트.
5. 사이드바, 항목 표, 선택 상태, 하단 바.
6. 정리 서비스(휴지통, 영구, simctl), 경로 안전 검사, 테스트.
7. 확인, 진행, 결과 시트와 설정.
8. 현지화, 접근성, README.

## 11. 가정과 열린 질문

- 가정: 개인용 로컬 빌드로 쓴다. 서명은 "Sign to Run Locally". Developer ID 배포가 필요하면 별도 작업.
- 가정: 위 경로는 Xcode 26 기준으로 알려진 위치이고 27.2에서도 같다. 실제 Mac 스캔으로 확인한다.
- 열린 질문: `simctl runtime delete`가 관리자 암호 없이 동작하는지 실제 Mac에서 확인.

## 12. 출처

- [Xcode 27.2 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes.md)
- [Updating your Xcode project configuration file format](https://developer.apple.com/documentation/xcode/updating-your-xcode-project-configuration-file-format.md)
- [FYI: Xcode and Disk Space (Apple Developer Forums)](https://developer.apple.com/forums/thread/773153)

# Loft

> 한 번에 하나씩, 잘 만든 개발자 도구를 모은 macOS 툴박스.

![Platform](https://img.shields.io/badge/platform-macOS%2014%2B-blue)
![Swift](https://img.shields.io/badge/Swift-5.9-orange)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](CONTRIBUTING.md)

[English →](README.md)

Loft는 개발자가 자주 마주치는 작업들을 한 윈도우에 모듈로 모으는 네이티브 macOS 앱입니다. 각 모듈은 한 가지 워크플로우에 집중하고, 사이드바에 슬롯으로 들어가며, 독립적으로 출시됩니다.

첫 번째 모듈은 **Storage Explainer** (디스크 사용량 분석/정리)입니다. 앞으로 프로세스 관리, Load Average, 네트워크 인스펙터 등 개발자 친화적 도구들로 확장하는 게 목표입니다.

## 현재 상태

Pre-1.0. Storage Explainer는 동작하고 테스트도 통과합니다. 아직 notarize된 배포본은 없고 로컬 빌드만 가능합니다. 셸/디자인 시스템/네비게이션은 두 번째 모듈을 받을 준비가 되어 있습니다.

오픈소스로 공개되어 누구나 기여할 수 있습니다. [CONTRIBUTING.md](CONTRIBUTING.md)부터 보세요.

## 현재 모듈 — Storage Explainer

내 디스크에 뭐가 있는지(애플이 "시스템 데이터"로 뭉뚱그려둔 영역까지 포함해서) 명확히 보여주고, 안전하게 정리할 수 있게 해줍니다.

- **용량 한눈에** — 전체 / 사용량 / 카테고리별 막대 (macOS 설정의 저장 공간과 같은 수치)
- **13개 카테고리** — Applications, Developer, Documents, Downloads, Desktop, Photos, Music & Movies, Mail, iCloud Drive, Trash, Time Machine, System Data + 투명한 "Other"
- **시스템 데이터 정체 공개** — `~/Library/Caches`, `~/Library/Containers`, `~/Library/Application Support`, `/Library/*`, `/private/var/*` 등 실제로 어디에 뭐가 있는지 드릴인
- **재귀적 폴더 드릴다운** — 어떤 디렉토리든 클릭하면 그 안의 항목을 사이즈 순으로 lazy 로드
- **삭제 안전성 표시 + 안전한 정리** — 안전하게 정리 가능한 항목엔 배지; 선택한 항목은 macOS Trash로 (복구 가능). 모든 작업은 `~/Library/Logs/Loft/operations.log`에 기록
- **Finder에서 열기** — 모든 행에 한 번 클릭으로 Finder 위치 열기 (Loft 밖에서 처리할 수 있게)
- **AI에게 물어보기** — 항목/카테고리/폴더에 대한 컨텍스트 풍부한 프롬프트를 생성해서 ChatGPT나 Claude에서 바로 열거나 복사
- **Full Disk Access 온보딩** — 첫 실행에 한 번만 안내; 권한 허용 후엔 폴더별 권한 팝업 안 뜸

V1에서 의도적으로 하지 않는 것:

- 영구 삭제 (Trash로만)
- 앱 자동 제거 (.app 위치를 Finder에서 열어주는 데까지)
- Photos / Mail / iCloud 내부 데이터 직접 관리 (해당 카테고리는 read-only)

## 로드맵

Storage Explainer는 시작에 불과합니다. 개발자가 자주 마주치는 영역마다 잘 다듬어진 네이티브 모듈을 하나씩 — 흩어져 있는 메뉴바 유틸리티와 CLI 한 줄짜리들을 대체하는 게 목표예요.

- [x] **Storage Explainer** — 디스크 분석, 드릴다운, 안전 삭제, Ask AI
- [ ] **Process Manager** — 무거운 프로세스 시각화 + 강제종료 (개발자용 Activity Monitor)
- [ ] **Load Average** — CPU / 메모리 / 시스템 부하 히스토리
- [ ] **Network Inspector** — 활성 연결, 리스닝 포트, 프로세스별 대역폭
- [ ] **Git Lens** — 워크스페이스 전체 멀티 레포 상태
- [ ] **Dev Server Manager** — 로컬 서비스 start / stop / log
- [ ] _당신의 아이디어_ — [모듈 제안 이슈](.github/ISSUE_TEMPLATE/new_module.md) 열기

모듈 철학과 추가 방법은 [docs/MODULES.md](docs/MODULES.md) 참고.

## 빠른 시작

요구사항: macOS 14+, Xcode 26+, Homebrew (`xcodegen` 설치)

```bash
brew install xcodegen
git clone https://github.com/<your-username>/loft.git
cd loft
xcodegen generate
xcodebuild -project Loft.xcodeproj -scheme Loft -configuration Release build
open ~/Library/Developer/Xcode/DerivedData/Loft-*/Build/Products/Release/Loft.app
```

Debug 빌드(`-configuration Debug`)는 SwiftUI 특성상 많이 느려요. UX 평가는 Release로.

처음 실행하면 Full Disk Access를 요청합니다. 한 번 허용하면 폴더별 권한 팝업이 사라집니다.

> **코드 사이닝 안내.** `project.yml`에 작성자의 Apple Development 팀 ID가 박혀 있습니다. fork 후엔 본인 `DEVELOPMENT_TEAM`으로 바꾸거나, ad-hoc 사이닝을 위해 비워두세요 (로컬 빌드는 잘 됨, 빌드마다 권한 재요청). 자세한 건 [CONTRIBUTING.md#signing](CONTRIBUTING.md#signing).

## 기여

Loft는 모든 종류의 기여를 환영합니다:

- 새 모듈 (process, network, git, 개발자 관련 무엇이든)
- Storage Explainer 내 새 스캐너 / 카테고리
- 디자인 / UX 개선
- 버그 수정, 리팩토링, 테스트 추가
- 문서, 번역

[CONTRIBUTING.md](CONTRIBUTING.md) 먼저 보고 [열린 이슈](https://github.com/<your-username>/loft/issues) 확인해주세요.

## 문서

- [Architecture](docs/ARCHITECTURE.md) — 현재 빌드의 end-to-end 구조
- [Modules](docs/MODULES.md) — 모듈 철학과 추가 방법
- [Changelog](docs/CHANGELOG.md) — Loft가 여기까지 온 narrative
- [Contributing](CONTRIBUTING.md) — 개발 환경, 컨벤션, PR 프로세스
- [Code of Conduct](CODE_OF_CONDUCT.md)
- [Security](SECURITY.md) — 보안 취약점 신고

## 라이선스

[MIT](LICENSE) © 2026 Alden Kang and Loft contributors.

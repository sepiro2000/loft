# Loft

Loft is a multi-module SwiftUI **macOS developer toolbox** (xcodegen build). Canonical conventions live in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) and [`docs/MODULES.md`](docs/MODULES.md) — read them before engineering work.

## 하네스: Loft Dev Team

**목표:** Loft 모듈을 컨벤션에 맞게(모듈 구조·actor I/O·Theme 토큰·Trash-first 안전·테스트·문서) 설계→구현→검증→리뷰→문서화하는 5인 에이전트 팀으로 신규 모듈 개발과 기존 코드 유지보수를 모두 수행한다.

**트리거:** Loft 코드 변경 작업(새 모듈 추가, 기능 구현, 버그 수정, 리팩터, 설정 추가) 및 후속 요청(재실행/수정/부분 재실행) 시 `loft-dev` 스킬을 사용하라. 단순 코드 질문("X는 어디서 처리되나?")은 팀 없이 직접 응답 가능.

**구성:** 에이전트 팀 모드. 파이프라인 + 생성-검증 루프. 에이전트는 `.claude/agents/`, 스킬은 `.claude/skills/`에서 관리한다 (오케스트레이터: `loft-dev`).

**변경 이력:**
| 날짜 | 변경 내용 | 대상 | 사유 |
|------|----------|------|------|
| 2026-06-14 | 초기 구성 (5인 팀: architect/implementer/qa/reviewer/docs + 오케스트레이터 + 5개 지원 스킬) | 전체 | 신규 구축 — Full Loft dev team |

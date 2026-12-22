# 함께 쓰는 할 일 목록 — 웹 공동작업판

설계3그룹의 Claude 아티팩트 「함께 쓰는 할 일 목록」을 누구나 웹 링크로 열어 실시간으로 함께 쓸 수 있게 옮긴 버전입니다.

- **웹 주소**: https://dandanhwang.github.io/design3-todo/
- **저장소**: https://github.com/DanDanHwang/design3-todo
- **원본**: Claude 아티팩트 `함께 쓰는 할 일 목록` (프로젝트: 설계3그룹) → 작업 폴더 `work/claude-pm-tool/artifact-export.html`
- **구성**: 단일 파일 `index.html` (HTML + CSS + 바닐라 JS) + Supabase 무료 실시간 DB, GitHub Pages로 배포.

## 팀원 사용법

1. 링크를 연 뒤 **본인 이름을 선택**합니다. 한 번 선택하면 그 브라우저에 기억됩니다(다른 기기에서 다시 선택하려면 관리자에게 연결 해제 요청).
2. 목록에 본인 이름이 없으면 "새로 등록하고 시작"으로 이름·이메일을 추가합니다.
3. 링크를 연 팀원 모두가 같은 목록을 실시간으로 보고 편집합니다.
4. 🔒 **개인 일정**은 본인 이름으로 들어왔을 때만 "📋 내 일정" 탭에 표시됩니다.

## 수정·업데이트 방법

### UI만 바꾸고 싶을 때 (Claude에서 수정한 뒤 덮어쓰기)

1. Claude에서 아티팩트 UI를 고친 뒤 **내보내기 → HTML**로 사본을 받습니다.
2. 사본(원본은 `claude.use('db')` / `claude.use('user')` 사용)를 웹판으로 바꾸려면 다음 중 하나를 합니다.
   - **자동(작업 PC)**: `python3 build_web.py <새 사본.html>` — Pickle 작업 폴더(`work/claude-pm-tool/web/build_web.py`)의 변환 스크립트가 `index.html`을 다시 만들어 줍니다.
   - **수동**: 새 사본에서 아래 부분만 이 `index.html`과 똑같이 맞춥니다.
     - `<head>`의 Supabase CDN 한 줄: `<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2"></script>`
     - `<script>` 맨 위의 **🔧 1) Supabase 연결 설정** + **🔌 2) Supabase 어댑터** 주석 블록
     - 상태 변수 줄(`loaded`, `ME_ID` 추가), `const P=...`, `APP_URL`, `resolveMe()`(+`ensurePersonalSub`), 초기화 IIFE, 할 일 등록의 `tk`(scope/owner_member_id), 안내 문구
3. GitHub 저장소에서 `index.html` → **Add file → Upload files** → Commit. 1~2분 안에 Pages 주소에 반영됩니다.

### Claude 계정 없이도 동작하도록 바뀐 점

- `claude.use('db')` → Supabase 테이블(`members`, `projects`, `tasks`) + Realtime(`postgres_changes`) 구독
- `claude.use('user')` → 브라우저 기기 ID(`localStorage.todo-uid`)로 이름 선택을 기억, 관리자는 `members.is_admin`
- 개인 일정: `tasks` 테이블의 `scope='personal'` + `owner_member_id`
- 담당자별 개인 완료(2026-12-21 v2): `tasks.done_by` jsonb 맵 `{이름:'YYYY-MM-DD'}` — 어댑터가 기존 맵에 합쳐 저장(다른 사람의 완료를 덮어쓰지 않음)
- 하위 임무(2026-12-22 v5): `tasks.subs` jsonb 맵 `{sid:{text,who,done,doneBy,doneAt,key,ts,del?}}` — 어댑터가 `subs` 안의 항목을 필드 단위로 합쳐 저장(체크·수정·추가가 다른 하위 임무나 다른 필드를 덮어쓰지 않음). 하위 임무에 시작일(`start`)·끝일(`end`)을 선택 입력하며, 날짜는 같은 `subs` 항목 안에 저장됩니다(v6에서 추가된 UI).
- 후속 업무(2026-12-22 v6): `tasks.fups` jsonb 맵 `{fid:{cond,text,who,days,exp,st,at,by,ts,del?}}` — `cond`(조건)가 생기면 `text`(할 일)를 일반 할 일로 등록(`st:'wait'` → `'fired'`, 또는 `'na'`). 어댑터가 `fups`도 항목·필드 단위로 합쳐 저장. '발생'으로 새 할 일을 만들 때 원본은 `fu-<sid>`라는 정해진 id를 쓰는데, 웹판은 `tasks.id`가 uuid라 그 문자열을 **결정적으로 같은 UUID**로 바꿔 저장하고(`detUuid`), 원본 참조는 `tasks.from_task` jsonb `{id,text,cond}`에 둡니다. 개인 일정의 후속이면 `scope='personal'`·`owner_member_id`로 저장.
- 로그아웃·이름 전환(2026-12-22 v7): 한 기기에서 여러 이름을 오갈 수 있게 `localStorage`의 `todo-out`(로그아웃 여부)·`todo-as`(지금 고른 멤버 id)로 로그인 상태를 기억합니다. 이름과 기기의 연결(`members.uid`)은 로그아웃해도 그대로 남습니다. 관리자는 이미 다른 기기가 쓰는 이름을 두 번 눌러 연결을 끊고 들어갈 수 있고, 그러면 `members.uid`가 이 기기의 uid로 바뀝니다. 새 이름 등록(`addMember`)은 웹 어댑터의 `collection().add()`가 `{id}`를 돌려줘야 바로 로그인됩니다. 이름을 바꿔 들어갈 때를 대비해 개인 일정(`scope='personal'`) 구독은 이름마다 하나만 유지하고 로그아웃 시 해지합니다.
- 후속 대기 표시(2026-12-22 v7): 화면 아래 한 상자(`#fubox`) 대신 **프로젝트 묶음마다 접히는 `⏳ 후속 대기 (n)` 상자**(`details.ful`)로 보여 주고, 프로젝트 관리 카드(`#pview`)에도 표시합니다. 하위 임무 접기(`id`)와 후속 업무 접기(`id#f`)는 따로 동작합니다. DB 컬럼 변경 없음.
- "권한" 안내 문구는 공개 링크용 문구로 정리

### 업데이트 기록
- 2026-12-21 v2: 담당자별 개인 완료(`tasks.done_by` jsonb 맵) 추가.
- 2026-12-22 v3: 레이아웃 2분할(왼쪽 사이드 패널 + 오른쪽 할 일 목록, 960px 이상)로 변경. JS 로직·DB 필드 변경 없음. 이전 빌드는 `index-v2.html`에 보관.
- 2026-12-22 v4: 할 일 목록 `#groups ul`을 한 줄 1열(`grid-template-columns:1fr`)로 변경하고, 할 일 등록 직후 자동으로 열리던 메일 작성(mailto) 창 호출을 제거(항목별 ✉ 버튼은 유지). DB 필드·어댑터 변경 없음. 이전 빌드는 `index-v3.html`에 보관.
- 2026-12-22 v5(19:49): **하위 임무(서브태스크)** 추가 — 할 일 아래 하위 임무를 등록·담당자 지정·완료 체크·수정·삭제, 모두 끝나면 할 일이 '완료 가능(ready)' 상태(초록 테두리·글자, 완료 버튼 강조)로 바뀜. 완료 버튼이 체크박스 라벨(`완료`/`최종 완료`/`내 완료`)로 바뀌고, 담당자 판정에 하위 임무 담당자 포함, 코멘트/하위 임무 입력의 한글 IME Enter 처리·입력 포커스 유지 보강. DB: `tasks.subs` jsonb 컬럼 추가(`alter table public.tasks add column if not exists subs jsonb not null default '{}'::jsonb`), 어댑터 `TASK_COLS`/`fromRow`/`update` 병합 반영. 이전 빌드는 `index-v4.html`에 보관.
- 2026-12-22 v6(22:03): **후속 업무(조건 발생 시 할 일)** 추가 + 하위 임무 시작일·끝일 + 로그인 간소화 + 수정 이력 접기/메일 알림 인라인. DB: `tasks.fups` jsonb(`default '{}'`), `tasks.from_task` jsonb 컬럼 추가(`alter table ... add column if not exists`), 어댑터에 `fups` 병합·`from_task` 매핑·결정적 UUID(`detUuid`)·개인 후속의 scope/owner 반영. 이전 빌드는 `index-v5.html`에 보관.
- 2026-12-22 v7(22:48): **로그아웃·다시 들어가기·관리자 연결 끊기** 로그인 보강, **후속 대기를 프로젝트별 접힘 상자**로 이동, 하위 임무·후속 업무 접기 분리, 프로젝트 관리 카드에 후속 대기 표시. DB 컬럼 변경 없음. 웹 어댑터: `collection().add()`가 `{id}` 반환(v7 `addMember`), 이름 전환 시 이전 개인 일정 구독 해지. 이전 빌드는 `index-v6.html`에 보관.

## Supabase 연결 정보

| 항목 | 값 |
|---|---|
| Project URL | `https://gcuyevtxqvoqvhbyxxgk.supabase.co` |
| 클라이언트 키(공개) | `sb_publishable_MBjccTPeMLVbZTPEIRVULw_rub1YHZh` (index.html의 `SUPABASE_ANON_KEY`, 구 anon 키의 후속) |
| 리전 / 플랜 | Northeast Asia (Seoul) `ap-northeast-2` / Free |
| 테이블 | `members`, `projects`, `tasks` |
| 스키마 | [`supabase/schema.sql`](supabase/schema.sql) (기존 DB에는 `done_by`(v2), `subs`(v5), `fups`·`from_task`(v6) 컬럼을 `alter table ... add column if not exists`로 추가 적용) |

## 주의 (공개 링크)

- 링크를 아는 사람은 누구나 읽고 쓸 수 있는 공개 협업 도구입니다. 민감한 개인정보는 올리지 마세요.
- 개인 일정(`scope='personal'`)은 **화면에서** 본인에게만 보이도록 거른 것이며, DB 수준에서는 공개 링크 사용자가 읽을 수 있습니다.
- `service_role` 키와 DB 비밀번호는 절대 이 저장소나 `index.html`에 넣지 마세요.

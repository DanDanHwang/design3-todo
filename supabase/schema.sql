-- =====================================================================
-- 「함께 쓰는 할 일 목록」 Supabase 스키마 (design3-todo)
-- Supabase Dashboard > SQL Editor 에서 이 파일 전체를 실행하면 됩니다.
-- 테이블: members / projects / tasks (+ RLS, Realtime, 초기 데이터 시드)
-- =====================================================================

-- 0) 처음부터 다시 만들 때를 위한 정리
drop table if exists tasks cascade;
drop table if exists projects cascade;
drop table if exists members cascade;

-- 1) 멤버
create table members (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  email text not null default '',
  uid text default '',                     -- 이름을 선택한 브라우저(기기) ID. 비어 있으면 '미연결'
  is_admin boolean not null default false, -- 관리자(연결 해제·삭제·남의 이력 삭제 가능)
  ts bigint not null default (extract(epoch from now())*1000)::bigint,
  created_at timestamptz not null default now()
);

-- 2) 프로젝트 (code가 기본키)
create table projects (
  code text primary key,
  name text not null,
  manager text default '',
  start_date text default '',              -- 'YYYY-MM-DD' 또는 ''
  end_date text default '',
  status text not null,                    -- 준비중/진행중/보류/완료 (앱이 항상 값을 보냄)
  note text default '',
  prev jsonb not null default '[]'::jsonb, -- 코드 변경 전 이전 코드 목록
  ts bigint not null default (extract(epoch from now())*1000)::bigint,
  created_at timestamptz not null default now()
);

-- 3) 할 일 (공유 임무 + 개인 일정을 scope로 구분)
create table tasks (
  id uuid primary key default gen_random_uuid(),
  scope text not null default 'shared' check (scope in ('shared','personal')),
  owner_member_id uuid references members(id) on delete set null, -- personal일 때 주인 멤버
  project_code text default '',
  content text not null,
  who_name text not null default '',       -- 대표 담당자
  team jsonb not null default '[]'::jsonb, -- 담당자 이름 배열
  by_name text not null default '',        -- 부여한 사람
  repeat_kind text not null default 'none' check (repeat_kind in ('none','daily','weekly')),
  due text default '',                     -- 'YYYY-MM-DD' 또는 ''
  done boolean not null default false,
  done_at text default '',                 -- 'YYYY-MM-DD' 또는 ''
  done_by jsonb not null default '{}'::jsonb, -- 담당자별 개인 완료 맵 {이름:'YYYY-MM-DD'} (여러 담당자·비반복 할 일)
  subs jsonb not null default '{}'::jsonb,     -- 하위 임무 맵 {sid:{text,who,done,doneBy,doneAt,key,ts,del?}} (v5, 2026-12-22 추가)
  fups jsonb not null default '{}'::jsonb,     -- 후속 업무 맵 {fid:{cond,text,who,days,exp,st:'wait'|'fired'|'na',at,by,ts,del?}} (v6, 2026-12-22 추가)
  from_task jsonb,                             -- 후속 업무 '발생'으로 만들어진 할 일의 원본 참조 {id,text,cond} (v6, 2026-12-22 추가)
  log jsonb not null default '[]'::jsonb,  -- 반복 완료 날짜 목록
  imp boolean not null default false,
  comments jsonb not null default '[]'::jsonb, -- [{by,text,ts,done}]
  edits jsonb not null default '[]'::jsonb,    -- [{by,ts,text}]
  modified_at bigint,
  deleted boolean not null default false,
  deleted_at bigint not null default 0,
  deleted_by text not null default '',
  ts bigint not null default 0,            -- 생성 시각(ms), 최신순 정렬용
  created_at timestamptz not null default now()
);

create index tasks_scope_ts_idx on tasks (scope, ts desc);
create index tasks_owner_idx on tasks (owner_member_id) where scope = 'personal';

-- 4) API 권한 (anon public key로 접속하는 웹 팀원용)
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on all tables in schema public to anon, authenticated;

-- 5) RLS: 링크를 아는 팀원 누구나 읽고 쓸 수 있도록 허용
--    * 개인 일정(scope='personal')은 화면에서 본인 멤버로만 걸러 보여줍니다(DB 수준 비밀 아님).
alter table members enable row level security;
alter table projects enable row level security;
alter table tasks enable row level security;

create policy "team_all_members"  on members  for all to anon, authenticated using (true) with check (true);
create policy "team_all_projects" on projects for all to anon, authenticated using (true) with check (true);
create policy "team_all_tasks"    on tasks    for all to anon, authenticated using (true) with check (true);

-- 6) 실시간(Realtime) — postgres_changes로 변경을 구독
alter publication supabase_realtime add table members;
alter publication supabase_realtime add table projects;
alter publication supabase_realtime add table tasks;

-- 7) 초기 데이터 — 기존 Claude 아티팩트(2026-12-21 확인)에서 그대로 이전한 값.
--    (실제 프로젝트에는 Dashboard > Table Editor 의 'Import data from CSV / Paste text'로 넣었고,
--     tasks.ts 는 CSV에 넣지 못해 UPDATE로 채웠습니다. 아래 INSERT로 새로 시작해도 동일한 상태가 됩니다.)
insert into members (name, email, uid, is_admin, ts) values
  ('황병문', 'bm.hwang@sejongt.co.kr', '', true,  1797123600000),
  ('홍재기', 'jk.hong@sejongt.co.kr', '', false, 1797123660000),
  ('김도연', 'dy.kim@sejongt.co.kr', '', false, 1797123720000),
  ('임태경', 'tk.lim@sejongt.co.kr', '', false, 1797123780000),
  ('오세현', 'sh.oh@sejongt.co.kr', '', false, 1797123840000);

insert into projects (code, name, manager, start_date, end_date, status, note, prev, ts) values
  ('S250120', 'LG 오창 파일럿', '황병문', '', '', '진행중', '', '[]', 0),
  ('S250220', 'AGRATAS 인도 1라인', '', '', '', '진행중', '', '[]', 0),
  ('S250221', 'AGRATAS 인도 2라인', '', '', '', '진행중', '', '[]', 0),
  ('S250810', 'AGRATAS 영국1라인', '', '', '', '진행중', '', '[]', 0),
  ('S250811', 'AGRATAS 영국2라인', '', '', '', '진행중', '', '[]', 0),
  ('S251730', '절연시트 진공패드 발주 건', '', '', '', '진행중', '', '[]', 0),
  ('S261480', 'LG 오창 파일럿 바텀롤링 진공패드 변경 건', '', '', '', '완료', '', '[]', 0);

insert into tasks (scope, project_code, content, who_name, team, by_name, repeat_kind, due, done, done_at, log, imp, comments, edits, modified_at, deleted, ts) values
  ('shared', 'S251730', 'PO 나오면 해당 제품 발주 필요함.', '황병문', '["황병문","김도연"]', '황병문', 'none', '2026-12-18', false, '', '[]', false, '[]', '[]', 1797419580000, false, 1797410000000),
  ('shared', 'S261480', '진공 패드 설계 불량 진행 필요', '황병문', '["황병문","김도연"]', '황병문', 'none', '', true, '2026-12-16', '[]', false, '[{"by":"황병문","text":"입고완료","ts":1797422520000,"done":true}]', '[]', 1797227820000, false, 1797220000000),
  ('shared', '', '유닛 출도 예정일', '황병문', '["황병문","홍재기","김도연","임태경","오세현"]', '황병문', 'none', '2027-01-08', false, '', '[]', true, '[]', '[]', null, false, 1797638400000);

-- 8) 기존 DB에 나중에 추가된 컬럼 (새로 만들 때는 위 create table에 이미 포함)
--    v2(2026-12-21): 담당자별 개인 완료 맵
alter table public.tasks add column if not exists done_by jsonb not null default '{}'::jsonb;
--    v5(2026-12-22): 하위 임무 맵
alter table public.tasks add column if not exists subs jsonb not null default '{}'::jsonb;
--    v6(2026-12-22): 후속 업무 맵 + 발생 시 만들어진 할 일의 원본 참조
alter table public.tasks add column if not exists fups jsonb not null default '{}'::jsonb;
alter table public.tasks add column if not exists from_task jsonb;

-- 9) PostgREST 스키마 캐시 갱신
notify pgrst, 'reload schema';

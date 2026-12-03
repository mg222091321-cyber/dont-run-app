-- 복도에선 뛰지 마 — Supabase 설정 (전체, 4단계까지 반영)
-- Supabase 대시보드 → SQL Editor → New query 에 전부 붙여 넣고 Run.
-- 여러 번 실행해도 괜찮게 만들었음 (이미 있는 테이블·데이터는 그대로 둠).
-- 3단계 때 이미 실행했다면 supabase_step4.sql 만 실행해도 됨 (이 파일을 다시 실행해도 됨).

-- 1) 지나간 기록: 속도만 저장 (N-2: 카메라·이름 없음)
create table if not exists public.passes (
  id          bigint generated always as identity primary key,
  created_at  timestamptz not null default now(),
  speed_mps   real    not null check (speed_mps >= 0 and speed_mps <= 20),
  running     boolean not null,
  prob        real    not null check (prob >= 0 and prob <= 1)
);

-- 2) 캐릭터: 딱 1줄 (id = 1)
create table if not exists public."character" (
  id       int primary key default 1 check (id = 1),
  hp       int not null default 100 check (hp between 0 and 100),
  stage    int not null default 1,
  born_at  timestamptz not null default now(),
  falls    int not null default 0          -- 쓰러졌다가 새 알로 다시 태어난 횟수
);
alter table public."character" add column if not exists fell_at timestamptz;   -- HP 0 이 된 시각

-- 3) 캐릭터 첫 줄 (HP 100)
insert into public."character" (id, hp) values (1, 100)
on conflict (id) do nothing;

-- 4) 접근 규칙 (RLS)
--    anon 키는 브라우저에 그대로 보이므로, 아무나 표를 고치지 못하게 한다.
--    - 읽기: 누구나 (character.html 에서 HP·오늘 달리기 횟수를 보여 줘야 함)
--    - 쓰기: 직접은 불가. 아래 함수로만 가능
alter table public.passes      enable row level security;
alter table public."character" enable row level security;

drop policy if exists "passes: 누구나 읽기"    on public.passes;
drop policy if exists "character: 누구나 읽기" on public."character";
create policy "passes: 누구나 읽기"    on public.passes      for select to anon, authenticated using (true);
create policy "character: 누구나 읽기" on public."character" for select to anon, authenticated using (true);

grant  select                 on public.passes, public."character" to anon, authenticated;
revoke insert, update, delete on public.passes, public."character" from anon, authenticated;

-- 5) 다시 태어나기: HP 0 으로 쓰러진 '다음 날 아침 7시(한국 시간)'가 지났을 때만 동작
--    → 새 알(hp 100, 단계 처음, 태어난 날 = 지금), falls +1
--    누구나 부를 수 있지만, 조건이 안 맞으면 아무것도 안 바뀜 (아무나 살려 낼 수 없음)
create or replace function public.revive_if_due()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public."character" c
     set hp      = 100,
         stage   = 1,
         born_at = now(),
         falls   = c.falls + 1,
         fell_at = null
   where c.id = 1
     and c.hp = 0
     and c.fell_at is not null
     and now() >= (((c.fell_at at time zone 'Asia/Seoul')::date + 1) + time '07:00') at time zone 'Asia/Seoul';
end;
$$;

revoke all     on function public.revive_if_due() from public;
grant  execute on function public.revive_if_due() to anon, authenticated;

-- 6) 판정 1번 = 함수 1번 호출
--    (아침이 지났으면 먼저 새 알로) → passes 에 1줄 저장 → 달리기면 HP -5
--    HP 는 0 아래로 안 내려감, 0 이 되는 순간 fell_at 기록. 바뀐 HP 를 돌려줌
create or replace function public.record_pass(p_speed real, p_running boolean, p_prob real)
returns int
language plpgsql
security definer
set search_path = public
as $$
declare
  new_hp int;
begin
  if p_speed is null or p_speed < 0 or p_speed > 20 then
    raise exception '속도 값이 이상함: %', p_speed;
  end if;

  perform public.revive_if_due();

  insert into public.passes (speed_mps, running, prob)
  values (p_speed, p_running, p_prob);

  if p_running then
    update public."character" c
       set hp      = greatest(c.hp - 5, 0),
           fell_at = case when c.hp > 0 and c.hp - 5 <= 0 then now() else c.fell_at end
     where c.id = 1
    returning c.hp into new_hp;
  else
    select c.hp into new_hp from public."character" c where c.id = 1;
  end if;

  return new_hp;
end;
$$;

revoke all     on function public.record_pass(real, boolean, real) from public;
grant  execute on function public.record_pass(real, boolean, real) to anon, authenticated;

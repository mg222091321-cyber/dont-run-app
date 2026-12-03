-- 4단계에서 바뀐 부분만 (3단계 supabase.sql 을 이미 실행한 프로젝트용)
-- Supabase → SQL Editor → New query 에 붙여 넣고 Run. 여러 번 실행해도 괜찮음.
-- (처음 만드는 프로젝트라면 이 파일 대신 supabase.sql 하나만 실행하면 됨 — 이미 다 들어 있음)

-- 1) 쓰러진 시각 기록용 칸 추가
alter table public."character" add column if not exists fell_at timestamptz;

-- 3단계 시험 중 이미 HP 0 이 된 캐릭터가 있으면, 지금 쓰러진 것으로 침
update public."character" set fell_at = now() where hp = 0 and fell_at is null;

-- 2) 다시 태어나기: HP 0 으로 쓰러진 '다음 날 아침 7시(한국 시간)'가 지났을 때만 동작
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

-- 3) record_pass 바뀐 점
--    - falls 는 이제 '다시 태어날 때' 올림 (쓰러질 때 올리던 것 뺌 — 두 번 세지 않게)
--    - HP 가 0 이 되는 순간 fell_at 기록
--    - 맨 처음에 revive_if_due() 를 불러서, 아침이 지났으면 새 알로 바꾼 뒤 판정 반영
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

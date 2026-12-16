-- 压个注 激活码系统 Supabase 初始化脚本
-- 使用方法：在 Supabase 控制台 -> SQL Editor 中执行一次

-- 1. 激活码表
create table if not exists public.activation_codes (
  code        text primary key,
  points      integer not null check (points > 0),
  used        boolean not null default false,
  used_at     timestamptz,
  created_at  timestamptz not null default now()
);

-- 2. 开启行级安全：客户端不能直接读写该表，只能通过下面的函数兑换
alter table public.activation_codes enable row level security;

-- 3. 兑换函数：原子校验并核销，防止并发重复使用
create or replace function public.redeem_activation_code(p_code text)
returns table (success boolean, points integer, message text)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_points integer;
begin
  update public.activation_codes
     set used = true, used_at = now()
   where code = upper(btrim(p_code))
     and used = false
  returning activation_codes.points into v_points;

  if v_points is not null then
    return query select true, v_points, '兑换成功'::text;
  else
    if exists (
      select 1 from public.activation_codes
      where code = upper(btrim(p_code))
    ) then
      return query select false, 0, '激活码已被使用'::text;
    else
      return query select false, 0, '激活码无效'::text;
    end if;
  end if;
end;
$$;

-- 4. 允许匿名客户端（anon key）调用该函数
revoke all on function public.redeem_activation_code(text) from public;
grant execute on function public.redeem_activation_code(text) to anon, authenticated;

-- 5. 让 PostgREST 立即识别新函数
notify pgrst, 'reload schema';

-- 6. 示例数据（按需修改后执行，激活码必须大写）
-- insert into public.activation_codes (code, points) values ('YAGEZHU-100', 100);
-- insert into public.activation_codes (code, points) values ('YAGEZHU-500', 500);

-- ============================================================
-- 排行榜
-- ============================================================

-- 7. 排行榜表：每个设备一条记录，保存玩家最高积分
create table if not exists public.leaderboard (
  device_id   text primary key,
  nickname    text not null default '玩家',
  score       integer not null default 0,
  updated_at  timestamptz not null default now()
);

-- 8. 开启行级安全：客户端通过下面的函数读写
alter table public.leaderboard enable row level security;

-- 9. 提交成绩（同一设备只保留最高分，同时更新昵称）
create or replace function public.submit_score(p_device_id text, p_nickname text, p_score integer)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_name text;
begin
  if p_device_id is null or btrim(p_device_id) = '' then
    return;
  end if;
  v_name := left(coalesce(nullif(btrim(p_nickname), ''), '玩家'), 12);
  insert into public.leaderboard(device_id, nickname, score, updated_at)
  values (btrim(p_device_id), v_name, greatest(coalesce(p_score, 0), 0), now())
  on conflict (device_id) do update
    set nickname = excluded.nickname,
        score = greatest(public.leaderboard.score, excluded.score),
        updated_at = now();
end;
$$;

-- 10. 获取排行榜 Top N
create or replace function public.get_leaderboard(p_limit integer default 50)
returns table (nickname text, score integer, updated_at timestamptz)
language sql
security definer
set search_path = public
as $$
  select nickname, score, updated_at
  from public.leaderboard
  order by score desc, updated_at asc
  limit greatest(1, least(coalesce(p_limit, 50), 100));
$$;

-- 11. 授权
revoke all on function public.submit_score(text, text, integer) from public;
grant execute on function public.submit_score(text, text, integer) to anon, authenticated;
revoke all on function public.get_leaderboard(integer) from public;
grant execute on function public.get_leaderboard(integer) to anon, authenticated;

notify pgrst, 'reload schema';

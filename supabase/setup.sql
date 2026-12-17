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

-- ============================================================
-- 恒擎云账号积分（网页辅助激活 + 手表共用）
-- ============================================================

-- 12. 账号积分表：以恒擎云 uid 为主键，默认 500 积分
create table if not exists public.watch_accounts (
  account_id  text primary key,
  points      integer not null default 500,
  nickname    text not null default '',
  updated_at  timestamptz not null default now()
);

alter table public.watch_accounts enable row level security;

-- 13. 获取账号积分（不存在则自动创建，初始 500）
create or replace function public.get_watch_account(p_account_id text)
returns table (account_id text, points integer, nickname text)
language plpgsql
security definer
set search_path = public
as $$
#variable_conflict use_column
declare
  v_id text := btrim(coalesce(p_account_id, ''));
begin
  if v_id = '' then
    return;
  end if;
  insert into public.watch_accounts(account_id, points)
  values (v_id, 500)
  on conflict (account_id) do nothing;
  return query
    select a.account_id, a.points, a.nickname
    from public.watch_accounts a
    where a.account_id = v_id;
end;
$$;

-- 14. 更新账号积分为指定值（下注后调用）
create or replace function public.update_watch_account_points(p_account_id text, p_points integer)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id text := btrim(coalesce(p_account_id, ''));
  v_score integer := greatest(coalesce(p_points, 0), 0);
begin
  if v_id = '' then
    return null;
  end if;
  insert into public.watch_accounts(account_id, points, updated_at)
  values (v_id, v_score, now())
  on conflict (account_id) do update
    set points = excluded.points, updated_at = now();
  return v_score;
end;
$$;

-- 15. 网页/手表用激活码为账号兑换积分（原子核销）
create or replace function public.redeem_activation_code_account(p_code text, p_account_id text)
returns table (success boolean, points integer, total integer, message text)
language plpgsql
security definer
set search_path = public
as $$
#variable_conflict use_column
declare
  v_points integer;
  v_total integer;
  v_acc text := btrim(coalesce(p_account_id, ''));
begin
  if v_acc = '' then
    return query select false, 0, 0, '账号不能为空'::text;
    return;
  end if;

  update public.activation_codes
     set used = true, used_at = now()
   where code = upper(btrim(p_code))
     and used = false
  returning activation_codes.points into v_points;

  if v_points is null then
    insert into public.watch_accounts(account_id, points)
    values (v_acc, 500)
    on conflict (account_id) do nothing;
    if exists (
      select 1 from public.activation_codes c
      where c.code = upper(btrim(p_code))
    ) then
      return query select false, 0,
        (select a.points from public.watch_accounts a where a.account_id = v_acc),
        '激活码已被使用'::text;
    else
      return query select false, 0,
        (select a.points from public.watch_accounts a where a.account_id = v_acc),
        '激活码无效'::text;
    end if;
    return;
  end if;

  insert into public.watch_accounts(account_id, points, updated_at)
  values (v_acc, 500 + v_points, now())
  on conflict (account_id) do update
    set points = public.watch_accounts.points + v_points,
        updated_at = now()
  returning public.watch_accounts.points into v_total;

  return query select true, v_points, v_total, '兑换成功'::text;
end;
$$;

revoke all on function public.get_watch_account(text) from public;
grant execute on function public.get_watch_account(text) to anon, authenticated;
revoke all on function public.update_watch_account_points(text, integer) from public;
grant execute on function public.update_watch_account_points(text, integer) to anon, authenticated;
revoke all on function public.redeem_activation_code_account(text, text) from public;
grant execute on function public.redeem_activation_code_account(text, text) to anon, authenticated;

notify pgrst, 'reload schema';
-- ============================================================
-- 恒擎云超管生成激活码
-- ============================================================

-- 超级管理员 UID 白名单（与恒擎云 profiles.level = '超级管理员' 对应）
create table if not exists public.yz_admin_uids (
  uid        text primary key,
  name       text,
  created_at timestamptz not null default now()
);
alter table public.yz_admin_uids enable row level security;

insert into public.yz_admin_uids (uid, name) values
  ('100000000', '张岳'),
  ('100000001', '徐文桐')
on conflict (uid) do nothing;

-- 激活码类型（体验码/标准码/进阶码/豪华码/至尊码/自定义码）
alter table public.activation_codes
  add column if not exists kind text not null default '积分';

-- 生成激活码：仅白名单内的恒擎云超级管理员可调用
create or replace function public.admin_generate_codes(
  p_admin_uid text,
  p_points integer,
  p_count integer,
  p_kind text default '积分'
)
returns table (out_code text, out_points integer, out_kind text)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_code text;
  v_i integer := 0;
  v_try integer;
  v_kind text;
begin
  if not exists (
    select 1 from public.yz_admin_uids a
    where a.uid = btrim(coalesce(p_admin_uid, ''))
  ) then
    raise exception '无权限：仅恒擎云超级管理员可生成激活码';
  end if;

  if p_points is null or p_points <= 0 or p_points > 1000000 then
    raise exception '积分数量无效';
  end if;

  if p_count is null or p_count < 1 or p_count > 100 then
    raise exception '单次生成数量需在 1-100 之间';
  end if;

  v_kind := coalesce(nullif(btrim(coalesce(p_kind, '')), ''), '积分');

  while v_i < p_count loop
    v_try := 0;
    loop
      v_try := v_try + 1;
      if v_try > 50 then
        raise exception '生成失败，请重试';
      end if;
      v_code := 'YZ-'
        || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1)
        || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1)
        || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1)
        || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1)
        || '-'
        || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1)
        || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1)
        || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1)
        || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1);
      exit when not exists (
        select 1 from public.activation_codes c where c.code = v_code
      );
    end loop;

    insert into public.activation_codes (code, points, kind)
    values (v_code, p_points, v_kind);

    v_i := v_i + 1;
    out_code := v_code;
    out_points := p_points;
    out_kind := v_kind;
    return next;
  end loop;
end;
$$;

revoke all on function public.admin_generate_codes(text, integer, integer, text) from public;
grant execute on function public.admin_generate_codes(text, integer, integer, text) to anon, authenticated;

notify pgrst, 'reload schema';

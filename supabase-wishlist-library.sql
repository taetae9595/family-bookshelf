-- ============================================================================
--  우리 가족 책장 · 위시리스트 + 주변 도서관 대출 조회 (범어도서관 / 수성도서관)
-- ----------------------------------------------------------------------------
--  이 파일 하나로 두 가지가 생깁니다.
--   1) public.wishlist 표 + 위시리스트 RPC
--      (family_load_wishlist / family_save_wishlist / family_delete_wishlist)
--   2) 도서관 자료검색을 서버(pg_net)가 대신 조회하는 RPC
--      (family_library_check_start / family_library_check_result)
--
--  왜 서버가 대신 하나요?
--   · library.daegu.go.kr 은 다른 사이트에서 부를 수 있게 해 주는
--     CORS 허용 헤더를 주지 않아서, 브라우저(깃허브 페이지)에서 직접 열 수 없습니다.
--   · 그래서 이미 알라딘 표지 검색에 쓰고 있는 pg_net 으로 서버에서 받아
--     제목·청구기호·자료실·대출상태만 뽑아 돌려줍니다. (가족 비밀번호 필요)
--
--  실행 방법
--    Supabase 대시보드 > SQL Editor 에 이 파일 전체를 붙여넣고 RUN.
--    (family-calendar 의 supabase-setup.sql, family-bookshelf 의
--     supabase-book-search.sql 이 이미 적용된 프로젝트에서 실행해 주세요)
--
--  동작 방식 (pg_net 은 응답을 '다음 트랜잭션'에서 읽을 수 있습니다)
--   1) family_library_check_start : 책 제목 목록 + 도서관(beomeo|suseong)을 받아
--                                   검색 요청을 걸고 request_id 들을 돌려줍니다.
--   2) family_library_check_result: 응답이 도착했는지 확인해 파싱한 결과를 돌려줍니다.
--      앱이 0.8초 간격으로 몇 번 부릅니다.
-- ============================================================================

-- 0) 선행 조건 확인 ----------------------------------------------------------
do $$
begin
  if to_regprocedure('private.check_passcode(text,text)') is null then
    raise exception '먼저 family-calendar 의 supabase-setup.sql 을 실행해 주세요. (가족 비밀번호 구조를 함께 씁니다)';
  end if;
end $$;

create extension if not exists pg_net with schema extensions;

-- ============================================================================
--  1. 위시리스트 표
-- ============================================================================
create table if not exists public.wishlist (
  id         uuid primary key default gen_random_uuid(),
  family_id  text not null default 'family',
  title      text not null check (char_length(btrim(title)) between 1 and 200),
  author     text check (author is null or char_length(author) <= 200),
  -- 인터넷 표지 주소 또는 기본표지(data:image/...)
  cover      text check (cover is null or char_length(cover) <= 700000),
  memo       text check (memo is null or char_length(memo) <= 500),
  source     text check (source is null or char_length(source) <= 40),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists wishlist_family_created_idx
  on public.wishlist (family_id, created_at desc);

-- anon 키로 직접 읽고 쓰지 못하게 (책 표와 같은 방식)
alter table public.wishlist enable row level security;
revoke all on table public.wishlist from public, anon, authenticated;

-- 1-1) 위시리스트 전체 읽기 ---------------------------------------------------
create or replace function public.family_load_wishlist(
  p_passcode  text,
  p_family_id text default 'family'
)
returns jsonb
language plpgsql
security definer
set search_path = private, public, extensions, pg_catalog
as $$
declare
  v_items jsonb;
begin
  if not private.check_passcode(p_family_id, p_passcode) then
    raise exception '가족 비밀번호가 달라요.' using errcode = '28000';
  end if;

  select coalesce(jsonb_agg(to_jsonb(t) order by t.created_at desc), '[]'::jsonb)
    into v_items
    from public.wishlist t
   where t.family_id = p_family_id;

  return jsonb_build_object('items', v_items);
end;
$$;

-- 1-2) 위시리스트 담기 / 수정 -------------------------------------------------
create or replace function public.family_save_wishlist(
  p_passcode  text,
  p_id        uuid,
  p_title     text,
  p_author    text default null,
  p_cover     text default null,
  p_memo      text default null,
  p_source    text default null,
  p_family_id text default 'family'
)
returns jsonb
language plpgsql
security definer
set search_path = private, public, extensions, pg_catalog
as $$
declare
  v_row public.wishlist;
begin
  if not private.check_passcode(p_family_id, p_passcode) then
    raise exception '가족 비밀번호가 달라요.' using errcode = '28000';
  end if;

  if p_title is null or char_length(btrim(p_title)) = 0 then
    raise exception '책 제목을 입력해 주세요.' using errcode = '22023';
  end if;

  if p_id is null then
    insert into public.wishlist (family_id, title, author, cover, memo, source)
    values (p_family_id, btrim(p_title),
            nullif(btrim(coalesce(p_author, '')), ''),
            nullif(btrim(coalesce(p_cover, '')), ''),
            nullif(btrim(coalesce(p_memo, '')), ''),
            nullif(btrim(coalesce(p_source, '')), ''))
    returning * into v_row;
  else
    update public.wishlist w
       set title      = btrim(p_title),
           author     = nullif(btrim(coalesce(p_author, '')), ''),
           cover      = nullif(btrim(coalesce(p_cover, '')), ''),
           memo       = nullif(btrim(coalesce(p_memo, '')), ''),
           source     = nullif(btrim(coalesce(p_source, '')), ''),
           updated_at = now()
     where w.id = p_id
       and w.family_id = p_family_id
    returning * into v_row;

    if not found then
      insert into public.wishlist (id, family_id, title, author, cover, memo, source)
      values (p_id, p_family_id, btrim(p_title),
              nullif(btrim(coalesce(p_author, '')), ''),
              nullif(btrim(coalesce(p_cover, '')), ''),
              nullif(btrim(coalesce(p_memo, '')), ''),
              nullif(btrim(coalesce(p_source, '')), ''))
      returning * into v_row;
    end if;
  end if;

  return to_jsonb(v_row);
end;
$$;

-- 1-3) 위시리스트에서 빼기 ----------------------------------------------------
create or replace function public.family_delete_wishlist(
  p_passcode  text,
  p_id        uuid,
  p_family_id text default 'family'
)
returns jsonb
language plpgsql
security definer
set search_path = private, public, extensions, pg_catalog
as $$
declare
  v_deleted boolean := false;
begin
  if not private.check_passcode(p_family_id, p_passcode) then
    raise exception '가족 비밀번호가 달라요.' using errcode = '28000';
  end if;

  delete from public.wishlist w
   where w.id = p_id
     and w.family_id = p_family_id;

  v_deleted := found;

  return jsonb_build_object('deleted', v_deleted);
end;
$$;

-- ============================================================================
--  2. 도서관 자료검색 (범어도서관 = beomeo, 수성도서관 = suseong)
-- ============================================================================

-- 검색어 정리 (book-search SQL 의 private.clean_query 와 같은 역할) -----------
create or replace function private.lib_clean_query(p_q text)
returns text
language sql
immutable
as $$
  select left(regexp_replace(btrim(coalesce(p_q, '')), '\s+', ' ', 'g'), 80);
$$;
revoke all on function private.lib_clean_query(text) from public, anon, authenticated;

-- 같은 책을 3시간 안에 다시 찾으면 서버에 또 묻지 않고 저장해 둔 결과를 씀 -----
create table if not exists private.library_cache (
  lib        text not null,
  query      text not null,
  items      jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  primary key (lib, query)
);
revoke all on table private.library_cache from public, anon, authenticated;

-- 제목을 주소에 넣을 수 있게 %XX 로 바꿈 (pg_net 의 params 인코딩에 기대지 않음) --
create or replace function private.lib_urlencode(p_text text)
returns text
language plpgsql
immutable
as $$
declare
  b   bytea;
  out text := '';
  i   int;
  c   int;
begin
  b := convert_to(coalesce(p_text, ''), 'UTF8');
  for i in 0 .. length(b) - 1 loop
    c := get_byte(b, i);
    if (c between 48 and 57) or (c between 65 and 90) or (c between 97 and 122)
       or c in (45, 46, 95, 126) then
      out := out || chr(c);
    elsif c = 32 then
      out := out || '%20';
    else
      out := out || '%' || upper(lpad(to_hex(c), 2, '0'));
    end if;
  end loop;
  return out;
end;
$$;
revoke all on function private.lib_urlencode(text) from public, anon, authenticated;

-- 요청 id ↔ (도서관, 검색어) --------------------------------------------------
create table if not exists private.library_requests (
  request_id bigint primary key,
  lib        text not null,
  query      text not null,
  created_at timestamptz not null default now()
);
revoke all on table private.library_requests from public, anon, authenticated;

-- 도서관 검색결과 HTML → 소장본 배열 -----------------------------------------
--  결과 한 칸(소장본 1권)마다 이렇게 생겼습니다.
--    <div class="row" ...>
--      <input name="print_param" ... value="불편한 편의점. 2///BOOK///BD///CLP000269952///일 813.7-김95부-2///9"/>
--      ... <font>자료실</font> : <span>[범어]종합자료실(3층)</span>
--      ... <font>청구기호</font> : 일 813.7-김95부-2
--      ... <font>대출가능여부</font> : <!-- 주석 --> 대출가능
--    </div>
create or replace function private.library_parse_html(p_html text, p_query text)
returns jsonb
language plpgsql
immutable
as $$
declare
  v_parts  text[];
  v_block  text;
  v_val    text;
  v_f      text[];
  v_title  text;
  v_call   text;
  v_regno  text;
  v_loc    text;
  v_status text;
  v_ntitle text;
  v_nquery text;
  v_seen   text[] := array[]::text[];
  v_avail  jsonb := '[]'::jsonb;
  v_rest   jsonb := '[]'::jsonb;
  i        int;
  n        int;
begin
  if p_html is null or length(p_html) = 0 then
    return '[]'::jsonb;
  end if;
  -- 검색결과 페이지가 아니면(차단·오류 페이지) 빈 결과
  if position('검색결과' in p_html) = 0 then
    return '[]'::jsonb;
  end if;

  v_nquery := regexp_replace(lower(coalesce(p_query, '')), '[^0-9a-z가-힣]', '', 'g');

  v_parts := string_to_array(p_html, '검색결과 루프 시작');
  n := coalesce(array_length(v_parts, 1), 0);

  for i in 2 .. n loop
    v_block := v_parts[i];

    -- 소장본 정보 한 줄: 제목///자료형태///도서관코드///등록번호///청구기호///메뉴
    v_val := substring(v_block from 'value="([^"]*///[A-Z]*BOOK///[^"]*)"');
    if v_val is null then
      continue;
    end if;
    v_f := string_to_array(v_val, '///');
    if coalesce(array_length(v_f, 1), 0) < 4 then
      continue;
    end if;
    if coalesce(v_f[2], '') like '%NONBOOK%' then
      continue;
    end if;

    v_title := btrim(coalesce(v_f[1], ''));
    v_title := replace(replace(v_title, ';;;', ', '), '&amp;', '&');
    v_title := btrim(regexp_replace(v_title, '\s+', ' ', 'g'));
    v_call  := btrim(coalesce(v_f[5], ''));
    v_regno := btrim(coalesce(v_f[4], ''));
    if length(v_title) = 0 then
      continue;
    end if;

    -- 같은 소장본이 두 번 나오는 화면(모바일 목록형)은 한 번만
    if length(v_regno) > 0 then
      if v_regno = any (v_seen) then
        continue;
      end if;
      v_seen := v_seen || v_regno;
    end if;

    v_ntitle := regexp_replace(lower(v_title), '[^0-9a-z가-힣]', '', 'g');

    -- 검색어와 제목이 서로를 포함할 때만 (다른 책 걸러내기)
    if length(v_nquery) > 0
       and position(v_nquery in v_ntitle) = 0
       and position(v_ntitle in v_nquery) = 0 then
      continue;
    end if;

    -- 청구기호가 value 안에 없으면 본문에서 (모바일 목록형 화면 대비)
    if length(v_call) < 3 then
      v_call := '';
      v_call := substring(v_block from '청구기호[^<]*</font>[^<]*:([^<]*)');
      v_call := btrim(regexp_replace(coalesce(v_call, ''), '\s+', ' ', 'g'));
    end if;

    -- 자료실
    v_loc := substring(v_block from '자료실</font>[^<]*:(.*?)</p>');
    v_loc := replace(coalesce(v_loc, ''), '&nbsp;', ' ');
    v_loc := regexp_replace(v_loc, '<[^>]*>', ' ', 'g');
    v_loc := regexp_replace(v_loc, '\s+', ' ', 'g');
    v_loc := btrim(regexp_replace(v_loc, '^\s*:\s*', ''));
    -- 목록형 화면에서는 자료실 칸에 다른 정보까지 붙으므로 첫 구간만
    v_loc := btrim(split_part(v_loc, '|', 1));

    -- 대출상태
    v_status := substring(v_block from '대출가능여부</font>(.*?)</p>');
    v_status := regexp_replace(coalesce(v_status, ''), '<!--.*?-->', ' ', 'g');
    v_status := regexp_replace(v_status, '<[^>]*>', ' ', 'g');
    v_status := regexp_replace(v_status, '\s+', ' ', 'g');
    v_status := btrim(regexp_replace(v_status, '^\s*:\s*', ''));

    if v_status = '대출가능' then
      v_avail := v_avail || jsonb_build_array(jsonb_build_object(
        'title',     v_title,
        'call_no',   v_call,
        'location',  v_loc,
        'reg_no',    v_regno,
        'status',    v_status,
        'available', true
      ));
    else
      v_rest := v_rest || jsonb_build_array(jsonb_build_object(
        'title',     v_title,
        'call_no',   v_call,
        'location',  v_loc,
        'reg_no',    v_regno,
        'status',    case when length(v_status) = 0 then '대출중' else v_status end,
        'available', false
      ));
    end if;

    if jsonb_array_length(v_avail) >= 40 then
      exit;
    end if;
  end loop;

  return v_avail || v_rest;
end;
$$;
revoke all on function private.library_parse_html(text, text) from public, anon, authenticated;

-- 2-1) 조회 시작 --------------------------------------------------------------
create or replace function public.family_library_check_start(
  p_passcode  text,
  p_queries   jsonb,
  p_library   text,
  p_family_id text default 'family'
)
returns jsonb
language plpgsql
security definer
set search_path = private, public, extensions, pg_catalog, net
as $$
declare
  v_item   jsonb;
  v_key    text;
  v_q      text;
  v_id     bigint;
  v_lib    text;
  v_url    text;
  v_items  jsonb;
  v_req    jsonb := '[]'::jsonb;
  v_cached jsonb := '[]'::jsonb;
begin
  if not private.check_passcode(p_family_id, p_passcode) then
    raise exception '가족 비밀번호가 달라요.' using errcode = '28000';
  end if;

  v_lib := lower(btrim(coalesce(p_library, '')));
  if v_lib not in ('beomeo', 'suseong') then
    raise exception '알 수 없는 도서관이에요.' using errcode = '22023';
  end if;

  if p_queries is null or jsonb_typeof(p_queries) <> 'array' then
    return jsonb_build_object('done', true, 'requests', '[]'::jsonb, 'cached', '[]'::jsonb);
  end if;
  if jsonb_array_length(p_queries) > 15 then
    raise exception '한 번에 15권까지 찾을 수 있어요.' using errcode = '22023';
  end if;

  -- 오래된 기록 정리
  delete from private.library_cache where created_at < now() - interval '14 days';

  for v_item in select * from jsonb_array_elements(p_queries) loop
    v_key := coalesce(v_item->>'key', '');
    v_q   := private.lib_clean_query(v_item->>'title');
    if length(v_q) = 0 then
      continue;
    end if;

    select c.items into v_items
      from private.library_cache c
     where c.lib = v_lib
       and c.query = lower(v_q)
       and c.created_at > now() - interval '3 hours';

    if v_items is not null then
      v_cached := v_cached || jsonb_build_array(jsonb_build_object(
        'key', v_key, 'lib', v_lib, 'copies', v_items, 'cached', true));
      continue;
    end if;

    v_url := 'https://library.daegu.go.kr/' || v_lib || '/intro/search/index.do'
             || '?menu_idx=9&viewPage=1&booktype=BOOK&title=' || private.lib_urlencode(v_q);
    if v_lib = 'beomeo' then
      -- 수성구립 도서관 묶음 중 범어도서관(BD)만
      v_url := v_url || '&libraryCodes=BD';
    end if;

    begin
      v_id := net.http_get(
        v_url,
        '{}'::jsonb,
        jsonb_build_object(
          'User-Agent', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          'Accept-Language', 'ko-KR,ko;q=0.9',
          'Accept-Encoding', 'identity'
        ),
        20000
      );
    exception when others then
      v_cached := v_cached || jsonb_build_array(jsonb_build_object(
        'key', v_key, 'lib', v_lib, 'copies', '[]'::jsonb, 'error', SQLERRM));
      continue;
    end;

    insert into private.library_requests (request_id, lib, query)
    values (v_id, v_lib, lower(v_q))
    on conflict (request_id) do nothing;

    v_req := v_req || jsonb_build_array(jsonb_build_object(
      'key', v_key, 'lib', v_lib, 'id', v_id));
  end loop;

  return jsonb_build_object(
    'done',     jsonb_array_length(v_req) = 0,
    'requests', v_req,
    'cached',   v_cached
  );
end;
$$;

-- 2-2) 결과 확인 --------------------------------------------------------------
create or replace function public.family_library_check_result(
  p_passcode  text,
  p_ids       jsonb,
  p_family_id text default 'family'
)
returns jsonb
language plpgsql
security definer
set search_path = private, public, extensions, pg_catalog, net
as $$
declare
  v_elem   jsonb;
  v_id     bigint;
  v_key    text;
  v_lib    text;
  v_body   text;
  v_status_code int;
  v_ok     boolean;
  v_q      text;
  v_copies jsonb;
  v_done   jsonb := '[]'::jsonb;
  v_wait   jsonb := '[]'::jsonb;
begin
  if not private.check_passcode(p_family_id, p_passcode) then
    raise exception '가족 비밀번호가 달라요.' using errcode = '28000';
  end if;

  if p_ids is null or jsonb_typeof(p_ids) <> 'array' then
    return jsonb_build_object('done', true, 'results', '[]'::jsonb, 'pending', '[]'::jsonb);
  end if;

  for v_elem in select * from jsonb_array_elements(p_ids) loop
    begin
      v_id := (v_elem->>'id')::bigint;
    exception when others then
      continue;
    end;
    v_key := coalesce(v_elem->>'key', '');
    v_lib := coalesce(v_elem->>'lib', '');

    v_body := null;
    v_status_code := null;
    select r.status_code, r.content into v_status_code, v_body
      from net._http_response r where r.id = v_id;

    if v_body is null then
      -- 응답이 아직 없음: 60초가 지났으면 포기하고 정리
      if exists (select 1 from private.library_requests q
                  where q.request_id = v_id
                    and q.created_at < now() - interval '60 seconds') then
        v_done := v_done || jsonb_build_array(jsonb_build_object(
          'key', v_key, 'lib', v_lib, 'copies', '[]'::jsonb, 'error', 'timeout'));
        delete from private.library_requests where request_id = v_id;
      else
        v_wait := v_wait || jsonb_build_array(jsonb_build_object(
          'key', v_key, 'lib', v_lib, 'id', v_id));
      end if;
      continue;
    end if;

    select q.query into v_q from private.library_requests q where q.request_id = v_id;
    v_q := coalesce(v_q, '');

    v_copies := private.library_parse_html(v_body, v_q);

    -- 도서관 검색결과 화면을 제대로 받았을 때만 저장합니다
    v_ok := coalesce(v_status_code, 0) = 200 and position('검색결과' in v_body) > 0;

    if v_ok and length(v_q) > 0 then
      insert into private.library_cache (lib, query, items, created_at)
      values (v_lib, v_q, v_copies, now())
      on conflict (lib, query) do update
        set items = excluded.items, created_at = now();
    end if;

    delete from net._http_response where id = v_id;
    delete from private.library_requests where request_id = v_id;

    v_done := v_done || jsonb_build_array(jsonb_build_object(
      'key', v_key, 'lib', v_lib, 'copies', v_copies,
      'error', case when v_ok then null else 'bad_page' end));
  end loop;

  return jsonb_build_object(
    'done',    jsonb_array_length(v_wait) = 0,
    'results', v_done,
    'pending', v_wait
  );
end;
$$;

-- ============================================================================
--  3. 앱(anon 키)에 함수 실행 권한만 부여
-- ============================================================================
revoke all on function public.family_load_wishlist(text, text) from public;
revoke all on function public.family_save_wishlist(text, uuid, text, text, text, text, text, text) from public;
revoke all on function public.family_delete_wishlist(text, uuid, text) from public;
revoke all on function public.family_library_check_start(text, jsonb, text, text) from public;
revoke all on function public.family_library_check_result(text, jsonb, text) from public;

grant execute on function public.family_load_wishlist(text, text) to anon, authenticated;
grant execute on function public.family_save_wishlist(text, uuid, text, text, text, text, text, text) to anon, authenticated;
grant execute on function public.family_delete_wishlist(text, uuid, text) to anon, authenticated;
grant execute on function public.family_library_check_start(text, jsonb, text, text) to anon, authenticated;
grant execute on function public.family_library_check_result(text, jsonb, text) to anon, authenticated;

notify pgrst, 'reload schema';

-- ----------------------------------------------------------------------------
-- 확인용 (선택): 가족 비밀번호를 넣고 실행해 보세요.
--   select public.family_load_wishlist('가족비밀번호');                       -- {"items": []} 면 정상
--   select public.family_library_check_start('가족비밀번호',
--            '[{"key":"a","title":"불편한 편의점"}]'::jsonb, 'beomeo');       -- requests: [...] 면 정상
-- ----------------------------------------------------------------------------

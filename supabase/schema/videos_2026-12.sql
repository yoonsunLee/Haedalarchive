-- 작품 · 전시 영상 파일 — 2026-12
--
-- 작품 소개 영상(주로 릴스 9:16), 전시 홍보 영상(주로 9:16), 가로 영상(16:9)을 어드민에서 파일로 올린다.
-- 어드민 「작품 관리」·「전시 관리」 편집 창의 「영상 파일」 칸이 이 표를 읽고 쓴다.
-- 원본은 artwork-masters 버킷 videos/… 에 두고, 「홈페이지에 반영」 때 발행 스크립트(shinhaedal scripts/publish_sb.py)가
-- 홈페이지용 1080p mp4 + 첫 장면 그림을 만들어 assets/videos/<id>/ 에 굽고, 작품·전시 자료에 붙인다.
-- 유튜브·인스타 링크(work_media_links)와는 따로다.
--
-- 다시 돌려도 안전하다(있으면 두고 없으면 만든다). 기존 표·자료를 지우지 않는다.
-- Supabase 콘솔 → SQL Editor 에 통째로 붙여넣고 Run.

-- ---------- 1) 표 ----------
create table if not exists site_videos (
  id uuid primary key default gen_random_uuid()
);
alter table site_videos add column if not exists work_id        uuid;                          -- 작품 영상이면 작품
alter table site_videos add column if not exists exhibition_id  uuid;                          -- 전시 영상이면 전시
alter table site_videos add column if not exists video_file     text;                          -- 'sb:videos/…mp4' (artwork-masters 버킷)
alter table site_videos add column if not exists title          text;                          -- 관리용 이름(비워도 됨)
alter table site_videos add column if not exists width          int;                           -- 올릴 때 브라우저가 읽은 원본 크기(px)
alter table site_videos add column if not exists height         int;
alter table site_videos add column if not exists duration       numeric;                       -- 길이(초)
alter table site_videos add column if not exists is_public      boolean not null default true;
alter table site_videos add column if not exists sort_order     int     not null default 0;
alter table site_videos add column if not exists deleted_at     timestamptz;
alter table site_videos add column if not exists created_at     timestamptz not null default now();

-- ---------- 2) 제약 ----------
alter table site_videos drop constraint if exists site_videos_work_id_fkey;
alter table site_videos add  constraint site_videos_work_id_fkey
  foreign key (work_id) references works(id) on delete cascade;
alter table site_videos drop constraint if exists site_videos_exhibition_id_fkey;
alter table site_videos add  constraint site_videos_exhibition_id_fkey
  foreign key (exhibition_id) references exhibitions(id) on delete cascade;
-- 작품이나 전시 하나에만 붙는다
alter table site_videos drop constraint if exists site_videos_owner_check;
alter table site_videos add  constraint site_videos_owner_check
  check ((work_id is not null) <> (exhibition_id is not null));

create index if not exists site_videos_work_idx       on site_videos (work_id);
create index if not exists site_videos_exhibition_idx on site_videos (exhibition_id);

-- ---------- 3) 권한 ----------
alter table site_videos enable row level security;
grant select, insert, update, delete on site_videos to authenticated;
-- 발행(GitHub Actions의 publish_sb.py)은 service_role 키로 읽는다. RLS는 건너뛰지만 표 권한은 따로 필요하다
-- (2026-12-03 이 줄이 빠져 「홈페이지에 반영」이 403으로 멈췄다)
grant select on site_videos to service_role;
drop policy if exists "authenticated full access on site_videos" on site_videos;
create policy "authenticated full access on site_videos"
  on site_videos for all to authenticated using (true) with check (true);
do $$ begin
  if exists (select 1 from pg_proc where proname = 'has_2fa') then
    execute 'drop policy if exists require_2fa on public.site_videos';
    execute 'create policy require_2fa on public.site_videos as restrictive to authenticated using (public.has_2fa()) with check (public.has_2fa())';
  end if;
end $$;

notify pgrst, 'reload schema';

-- ---------- 확인 ----------
select column_name, data_type from information_schema.columns
 where table_name = 'site_videos' order by ordinal_position;

# 📚 우리 가족 책장

가족이 함께 보는 **전면 책장(front-facing bookshelf)** 입니다.
읽은 책을 표지가 보이게 꽂고, 표지를 누르면 읽은 날짜 · 별점 · 한줄 감상을 남길 수 있어요.

- 주소: <https://taetae9595.github.io/family-bookshelf/>
- 가족 비밀번호를 한 번 넣으면 그 폰에서는 다시 묻지 않습니다. (같은 비밀번호를 쓰는 가족 달력과 이어져 있어요)
- 화면 코드는 이 저장소에, **책 기록은 Supabase에** 따로 저장됩니다.
  비밀번호는 화면 코드에 없고 Supabase에만(암호화된 해시로) 있습니다.

## 쓰는 방법

1. **+ 책 추가** → 제목이나 저자를 검색하면 인터넷(Google Books · Open Library)에서
   실제 표지를 찾아 보여 줍니다.
2. 마음에 드는 책을 고르면 **오늘 날짜**가 자동으로 들어가고, 그대로 **책장에 꽂기**를 누르면 진열됩니다.
3. 별점(0.5점 단위)과 한줄 감상은 이때 바로 써도 되고, 나중에 표지를 눌러 남겨도 됩니다.
4. 표지를 누르면 **책 기록** 창이 열립니다. 읽은 날짜 · 별점 · 한줄 감상을 고치거나 책을 뺄 수 있어요.
5. 위쪽 검색창에서 책장 안의 책을 찾고, **최신순 / 별점순**으로 정렬합니다.

검색에 없는 책은 **직접 추가하기**로 넣을 수 있습니다.

- **표지 주소(URL)** 를 붙여넣기
- **사진 선택** — 책 표지를 찍은 사진을 넣으면 자동으로 줄여서 저장합니다
- **기본 표지 만들기** — 제목과 저자로 깔끔한 표지를 만들어 줍니다

## 위시리스트 · 주변 도서관 조회

화면 위쪽 **위시리스트** 탭은 '읽고 싶은 책'을 꽂아 두는 책장입니다.

1. **+ 담기** → 읽고 싶은 책 표지나 목록을 **캡처해 올리면** 글자를 읽어(OCR) 제목 줄을 뽑아 줍니다.
   틀린 줄은 지우거나 고치고, **표지 찾기**로 알라딘 표지 후보 중에서 고르면 됩니다.
   - 표지 위에 **흰 글씨**로 쓴 제목은 상단 영역을 한 번 더 확대해 읽습니다(2차 패스).
   - 표지 아래 **홍보 문구**("…신작", "게임이 끝나고 진짜 이야기가 시작된다!")는 점수를 낮춰 뒤로 밀립니다.
2. 캡처가 없으면 **직접 입력**으로 제목만 넣어도 됩니다. 표지가 없어도 나중에 찾아 채웁니다.
3. 책을 고르지 않고 **범어도서관 / 수성도서관** 버튼을 누르면 담아 둔 책 전체를,
   책을 골라 두면(표지 왼쪽 동그라미) **고른 책만** 찾아봅니다.
   정렬 줄 오른쪽의 **전체 선택**을 누르면 지금 보이는 책이 한 번에 모두 선택되고(다시 누르면 **선택 해제**),
   그대로 도서관 조회를 돌릴 수 있습니다.
4. 결과에는 **지금 대출 가능한 책**만 나오고, 책마다 **자료실 위치와 청구기호**(한 줄 큰 글씨 박스)를 보여 줍니다.
   빌릴 수 없는 책은 **대출중** 배지만 붙여 아래에 따로 모읍니다.
5. 책을 눌러 열린 창에서 **읽음 · 책장으로**를 누르면 위시리스트에서 빠지고 오늘 날짜로 책장에 꽂힙니다.
   잘못 눌렀으면 아래 **[되돌리기]** 를 누르거나, 책 기록 창의 **위시리스트로 되돌리기**로 되돌립니다.

두 책장 모두 **한 줄에 4권씩** 꽂혀서, 폰 화면에서도 담아 둔 책을 한눈에 훑어볼 수 있습니다.

탭 배경도 다릅니다 — 내 책장은 크림색, 위시리스트는 연보라색으로 바뀌어 지금 어느 탭인지 한눈에 보입니다.

도서관 조회는 **서버(Supabase)가 대신** 도서관 자료검색을 돌려 줍니다.
`library.daegu.go.kr` 은 브라우저에서 직접 부르는 것을 막아 두었기(CORS 없음) 때문에,
알라딘 표지 검색과 같은 방식(pg_net)을 씁니다. **`supabase-wishlist-library.sql` 이 적용되어 있어야** 동작합니다.

## 폰 홈 화면에 앱처럼 추가하기

- **안드로이드(Chrome)** — 주소창의 `⋮` → `앱 설치` 또는 `홈 화면에 추가`
- **아이폰(Safari)** — 아래 `공유` 버튼 → `홈 화면에 추가`

## 저장 구조

| 무엇 | 어디에 |
| --- | --- |
| 화면(HTML·JS·표지 아이콘) | 이 GitHub 저장소 / GitHub Pages |
| 책 기록(제목·저자·표지·날짜·별점·감상) | Supabase `public.books` |
| 위시리스트(읽고 싶은 책) | Supabase `public.wishlist` (없으면 그 폰에만 저장) |
| 도서관 조회 캐시(3시간) | Supabase `private.library_cache` |
| 가족 비밀번호 | Supabase `private.family_secrets` (bcrypt 해시) |

- `anon`(공개) 키로는 `public.books` 를 직접 읽거나 쓸 수 없습니다.
  (RLS 켜짐 + 정책 없음 + 테이블 권한 회수)
- 조회·저장·삭제는 아래 함수로만 되고, 모든 함수가 **먼저 가족 비밀번호를 확인**합니다.
  - `public.family_unlock(p_passcode)` — 비밀번호 확인 (가족 달력과 같은 함수)
  - `public.family_load_books(p_passcode)` — 책 전체 읽기
  - `public.family_save_book(p_passcode, ...)` — 새 책 / 수정
  - `public.family_delete_book(p_passcode, p_id)` — 삭제
  - `public.family_load_wishlist` · `family_save_wishlist` · `family_delete_wishlist` — 위시리스트
  - `public.family_library_check_start` · `family_library_check_result` — 도서관 대출 조회
- 인터넷이 잠깐 끊기면 그 폰(localStorage)에 먼저 저장해 두고, 다시 연결되면 서버로 올립니다.
- 서버가 "가족 비밀번호가 달라요"라고 하면 자동으로 잠금 화면으로 돌아가 다시 묻습니다.

## 처음부터 다시 만들 때 (참고)

같은 Supabase 프로젝트(`family-calendar`, Northeast Asia · Seoul,
`https://tuejokazctxejnpjmwwt.supabase.co`)를 함께 씁니다.

1. `family-calendar` 의 `supabase-setup.sql` 이 먼저 적용되어 있어야 합니다. (가족 비밀번호 구조)
2. 이 폴더의 **`supabase-setup.sql`** 을 Supabase `SQL Editor` 에 붙여넣고 RUN → `books` 테이블과 함수가 생깁니다.
   (달력의 `schedules` 테이블·함수는 건드리지 않습니다)
3. **`supabase-wishlist-library.sql`** 를 이어서 RUN → `wishlist` 표와 도서관 조회 함수가 생깁니다.
   (위시리스트·도서관 기능을 쓰려면 필요합니다)
4. `index.html` · `app.js` 의 `CONFIG` 에 Project URL 과 publishable 키를 넣습니다.
5. GitHub 저장소 `Settings > Pages` → `Deploy from a branch` / `main` / `/ (root)`.

### 가족 비밀번호 바꾸기

Supabase `SQL Editor` 에서 한 줄:

```sql
select private.set_passcode('새 비밀번호');
```

`index.html` 은 고칠 필요가 없습니다. 이미 열어 둔 폰도 다음 접속 때 다시 입력하게 됩니다.

## 파일

| 파일 | 설명 |
| --- | --- |
| `index.html` | 화면(잠금 · 책장 · 검색 · 기록 창)과 스타일 |
| `app.js` | 동작 전체(Supabase 연결, 책 검색, 표지 생성, 저장) |
| `sw.js` | 서비스 워커 — 화면은 네트워크 우선, 오프라인일 때 캐시 |
| `manifest.json` | 홈 화면 앱(PWA) 설정 |
| `icon.svg`, `icon-192.png`, `icon-512.png`, `apple-touch-icon.png` | 아이콘 |
| `supabase-setup.sql` | `books` 테이블과 RPC 함수 정의 |
| `supabase-book-search.sql` | 서버 책 검색(알라딘) 함수 정의 |
| `supabase-wishlist-library.sql` | 위시리스트 표 + 도서관 대출 조회 함수 정의 |

## 책 검색은 어떻게 표지를 찾나요

제목을 넣으면 **Supabase 서버**가 알라딘 검색 결과를 받아 제목·저자·앞표지 주소만 정리해서 돌려줍니다
(`family_search_books_start` → `family_search_books_result`, 가족 비밀번호 필요).
브라우저에서 직접 다른 사이트를 부르면 막히는 경우가 많아서, 서버가 대신 찾아 주는 방식입니다.

- 서버 검색이 비어 있으면 브라우저에서 **Google Books · Open Library**를 한 번 더 조회합니다.
- 같은 검색어는 서버에 14일 캐시되어 두 번째부터는 바로 뜹니다.
- 그래도 표지가 없으면 **직접 추가하기**에서 표지 주소·사진·기본 표지로 넣을 수 있습니다.
- 이 기능을 쓰려면 `supabase-book-search.sql` 이 프로젝트에 적용되어 있어야 합니다.

## 고칠 때 (캐시 주의)

폰에 한 번 열어 둔 화면은 브라우저가 잠시(약 10분) 기억합니다. `app.js` 를 고치면
`index.html` 의 `app.js?v=` 숫자와 `sw.js` 의 `CACHE` 버전을 **함께** 올려 주세요.
그러면 다음 접속에서 옛 파일 대신 새 파일을 받고, 새 서비스워커가 준비되면 화면이 한 번 자동으로 새로고침됩니다.

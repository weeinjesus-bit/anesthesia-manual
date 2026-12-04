# ANE & SUM 직원 인증 모듈 (초기 구현)

이 디렉터리는 기존 공개 매뉴얼 화면과 카카오톡 챗봇을 변경하지 않는 별도 인증 모듈입니다.

## 현재 포함된 파일
- `login.html`: 병원 이메일 OTP 인증 및 직원 접근 신청
- `admin.html`: 관리자 승인·반려·차단 화면
- `schema.sql`: 사용자 상태, 관리자 권한, 승인 RPC 및 비공개 Storage 접근 정책
- `config.example.js`: 브라우저 공개 설정 예시

## 중요: 아직 운영 배포 상태가 아닙니다
Supabase 프로젝트 생성, SQL 적용, 관리자 계정 등록, 비공개 Storage 생성 및 매뉴얼 파일 이전이 끝나기 전에는 실제 직원 정보를 입력하거나 운영에 사용하지 마세요.

## 설치 순서
1. 병원 정보보안 담당 부서의 외부 클라우드 사용 승인을 받습니다.
2. 별도 Supabase 프로젝트를 생성합니다.
3. Supabase SQL Editor에서 `schema.sql`을 실행합니다.
4. Authentication에서 이메일 OTP를 설정하고 허용할 이메일 도메인을 검토합니다. 단, 이메일 도메인만으로 재직 여부가 증명되지는 않습니다.
5. Storage에 `anesthesia-manual`이라는 PRIVATE bucket을 만듭니다.
6. 첫 관리자 계정을 이메일 OTP로 생성한 뒤 SQL Editor에서 아래 명령을 실행합니다. 실제 관리자 이메일로 바꿔야 합니다.

```sql
insert into public.app_admins(user_id)
select id from auth.users where email = 'YOUR_APPROVED_ADMIN_EMAIL';
```

7. `config.example.js`를 `config.js`로 복사하고 Supabase Project URL과 publishable/anon key를 입력합니다. 이 값은 브라우저 공개값이며 service_role key는 절대 넣지 않습니다.
8. `login.html`에서 테스트 계정을 신청하고 관리자 페이지에서 승인·반려·차단을 확인합니다.

## 기존 매뉴얼 보호 이전
현재 GitHub Pages의 `index.html`은 공개 저장소에 있는 정적 파일입니다. 인증 화면을 추가하거나 저장소를 private로 바꾸는 것만으로는 이 파일에 대한 직접 접근을 막을 수 없습니다.

따라서 운영 전환 전에:
- 기존 디자인/메뉴/콘텐츠를 보존한 보호용 매뉴얼 렌더링 방식을 확정합니다.
- 공개 저장소에 들어 있는 실제 매뉴얼 본문을 비공개 저장소로 이전합니다.
- 브라우저에서 Supabase Auth 세션을 확인한 후, 승인 상태가 확인된 사용자에게만 비공개 Storage 파일을 내려줍니다.
- 직접 URL, 오래된 세션, 로그아웃 후 재요청, 승인 취소 후 재요청을 테스트합니다.

## 개인정보 및 보안
- 사번·이름·부서·이메일은 병원 승인과 적법한 처리 근거가 확인된 범위에서만 수집합니다.
- 실제 환자정보, EMR 캡처, 진료정보는 이 시스템에 업로드하지 않습니다.
- service_role key, 관리자 비밀번호, 직원 명단을 GitHub에 올리지 않습니다.
- 관리자 계정에는 MFA를 적용합니다.
- 승인 취소는 다음 자료 요청부터 적용되며, 이미 다운로드된 파일/촬영/복사본을 원격으로 회수할 수는 없습니다.

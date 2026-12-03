# G2 EvenPptNotes

Mac의 PowerPoint에서 지금 보고 있는 슬라이드의 **발표자 노트**를 Even Realities G2 안경에 띄워 주는 Even Hub 플러그인입니다. 폰과 Mac은 Tailscale로 연결합니다.

```
[Mac PowerPoint] ─AppleScript─ [server :8790] ══ Tailscale ══ [iPhone Even 앱 · 플러그인] ─BLE─ [G2]
```

## 빠른 시작

```bash
cd /Volumes/External/app/g2-ppt-notes
./start.sh            # PowerPoint 연동
./start.sh --demo     # PowerPoint 없이 데모 슬라이드로 테스트
```

1. 터미널에 `Tailscale: http://100.x.x.x:8790/?token=...` 주소와 QR 코드가 나옵니다.
2. iPhone에서 Tailscale을 켜고, Even 앱의 개발자 모드에서 QR을 스캔합니다.
3. 안경에 현재 슬라이드 노트가 표시됩니다. 같은 주소를 폰이나 PC 브라우저로 열면 조작 화면과 안경 화면 미리보기도 볼 수 있습니다.

> 처음 실행하면 macOS가 "터미널이 Microsoft PowerPoint / System Events를 제어하려고 합니다"라고 묻습니다. **허용**을 눌러야 노트를 읽을 수 있어요.
> 나중에 바꾸려면 시스템 설정 → 개인정보 보호 및 보안 → 자동화에서 설정합니다.

## 슬라이드 넘기는 방법

| 방법 | 동작 |
|---|---|
| ① **PC에 연결한 프레젠터** (권장) | PowerPoint가 넘어가면 0.4초 안에 안경도 자동으로 따라옵니다 |
| ② **R1 링 / 안경 터치패드** | 탭: 다음 슬라이드 · 길게 누르기: 이전 슬라이드 · 위/아래 스와이프: 노트 페이지 넘기기 · 더블탭: 앱 종료 |
| ③ **폰에 연결한 블루투스 프레젠터** (실험적) | 폰에서 Even 앱의 플러그인 화면을 열어 둔 상태에서 PageDown/PageUp, 방향키, Space를 받으면 PC로 넘김 명령을 보냅니다. 화면의 "폰에 연결한 프레젠터 테스트" 칸에 키가 찍히는지 확인하세요 |

- 더블탭은 Even Hub 심사 규칙(루트 화면 더블탭 = 종료 확인창) 때문에 종료에 쓰고, 이전 슬라이드는 길게 누르기로 넘깁니다.
- 슬라이드쇼 중에는 쇼 화면을, 편집 화면에서는 선택된 슬라이드를 기준으로 동작합니다.

## 폰에 받아 둔 파일로 바로 발표하기 (가장 간단, 인터넷 불필요)

링크나 설정 없이, iPhone에 받아 둔 파일을 앱에서 바로 엽니다.

1. 발표 파일을 iPhone **파일 앱**에 받아 둡니다. Google Drive 앱의 "사본 보내기", 메일 첨부 저장, AirDrop 등 어떤 방법이든 됩니다.
   - **.pptx**: 발표자 노트를 담당합니다.
   - **.pdf**: 발표 화면(슬라이드 이미지)을 담당합니다. Google Slides는 "다운로드 → PDF", PowerPoint는 "PDF로 내보내기"로 만듭니다.
2. EvenPptNotes 오른쪽 위 **📂**를 눌러 파일을 고릅니다. 두 파일을 함께 골라도 됩니다. 앱이 자동으로 "폰의 파일" 모드로 바뀝니다.
3. 안경에 노트가 뜹니다. .pdf도 열었다면 **▶ 발표 시작**으로 폰 화면에 슬라이드를 띄우고 미러링하세요.

- 연 파일은 폰에 저장되어, 다음에 앱을 열면 바로 그 파일로 시작합니다. 다른 발표 파일을 열면 이름이 다른 이전 파일은 정리됩니다.
- 숨긴 슬라이드는 건너뜁니다. PDF가 숨긴 슬라이드를 빼고 만들어져 있어도 쪽 번호를 맞춥니다. 장수가 맞지 않으면 기록에 경고가 남습니다.
- 수십 MB짜리 .pptx도 노트에 필요한 부분만 읽으므로 빠르게 열립니다. 60MB·120장 파일이 0.3초 걸렸습니다.
- 📂 파일 선택 창에 **Google Drive가 안 보이면**: iPhone **파일 앱 → 둘러보기 → 오른쪽 위 ⋯ → 편집**에서 Google Drive를 켜세요(Google Drive 앱이 설치돼 있어야 함). 켜기 어렵다면 아래 Google Slides 모드의 **📁 Drive에서 고르기**를 쓰세요.

## Google Slides로 발표하기 (PC 없이)

플러그인 설정의 **모드**에서 고릅니다.

| 모드 | 언제 | 넘기는 방법 |
|---|---|---|
| **Google Slides · 노트만** (A) | 다른 PC에서 Google Slides로 발표할 때 | 안경(링·터치패드)으로 노트를 넘기고, 발표 화면은 PC에서 따로 넘깁니다. 안경 위쪽에 슬라이드 제목이 보여서 어긋났는지 바로 알 수 있습니다 |
| **Google Slides · 발표 화면** (B) | 폰 하나로 발표할 때 | "▶ 발표 시작"을 누르면 폰 화면 전체에 슬라이드가 뜹니다. 폰 화면을 AirPlay나 HDMI 어댑터로 미러링하세요. 링, 터치패드, 프레젠터, 화면 탭(왼쪽 30%는 이전, 나머지는 다음)으로 넘기면 슬라이드와 노트가 함께 넘어갑니다 |

- 숨김 처리한 슬라이드는 건너뜁니다.
- 발표 도중 노트를 고쳤다면 **노트 다시 불러오기**를 누르세요. 보던 슬라이드는 그대로 유지됩니다.
- B 모드는 슬라이드를 이미지로 보여 줍니다. 애니메이션, 전환 효과, 동영상은 재생되지 않습니다.
- 폰은 인터넷에 연결되어 있어야 합니다.

### Apps Script 설정 (한 번만)

Even 앱 안에서는 구글 로그인이 막혀 있어서, 내 계정에서 "나로 실행"되는 작은 웹 앱이 노트를 대신 읽어 옵니다.

1. [script.google.com](https://script.google.com)에서 **새 프로젝트**를 만들고, `apps-script/Code.gs` 내용을 붙여 넣습니다.
2. 프로젝트 설정(⚙︎)에서 **"appsscript.json 매니페스트 파일 표시"**를 켜고, `apps-script/appsscript.json` 내용을 붙여 넣습니다.
3. 같은 화면의 **스크립트 속성**에 `KEY` = 아무도 모를 긴 문자열을 추가합니다.
4. **배포 → 새 배포 → 웹 앱**을 고릅니다. 실행은 "나", 액세스 권한은 "모든 사용자"로 하고 배포한 뒤 권한을 허용합니다.
5. 플러그인 설정에 아래 세 가지를 입력하고 **저장하고 적용**을 누릅니다.
   - 웹 앱 URL(`…/exec`)
   - KEY
   - 프레젠테이션: 링크를 붙여 넣는 대신 **📁 Drive에서 고르기**를 누르면 내 Drive의 Google Slides · .pptx 목록(최근 순, 이름 검색 가능)에서 바로 고를 수 있습니다.
   - 이후에는 화면의 **📁 Drive** 버튼으로 언제든 다른 발표로 바꿉니다.
   - Code.gs를 고친 뒤에는 **배포 → 배포 관리 → ✏️ → 버전: 새 버전 → 배포**로 다시 배포해야 반영됩니다(웹 앱 URL은 그대로).

> 웹 앱 주소를 아는 사람이라도 KEY가 없으면 아무것도 읽을 수 없습니다. KEY가 새어 나갔다면 스크립트 속성에서 바꾸세요.

- ⚠ **Even 앱은 플러그인이 다른 앱을 여는 것을 막습니다** (Even SDK에 앱 열기 기능이 없고, `pptbridge://` 링크도 웹뷰가 넘기지 않음 — 0.9.2에서 3가지 방법 모두 실패 확인). 그래서 "파일을 열면 EvenPptBridge 자동 실행"은 기본 꺼짐이고, 📺 버튼은 막히면 안내만 보여 줍니다.
  - 앱 전환: 화면 아래 가장자리에서 위로 밀어 EvenPptBridge 선택
  - 뒷면 탭: **단축어** 앱 → 새 단축어 → "앱 열기" → EvenPptBridge → 설정 → 손쉬운 사용 → 터치 → **뒷면 탭** → 이중 탭에 그 단축어 지정 → 폰 뒷면을 두 번 톡

## PDF 하나로 슬라이드 + 노트 (PDF 메모)

PDF에는 .pptx 같은 발표자 노트 칸이 없습니다. 대신 **각 페이지에 메모(주석·스티커 메모)를 달면** EvenPptNotes가 그 메모를 그 페이지의 안경 노트로 씁니다. 메모는 페이지 그림에 나오지 않으므로 모니터에는 슬라이드만 보입니다.

- 메모 다는 법: iPhone **파일** 앱에서 PDF 열기 → 마크업(펜 아이콘) → **+** → 텍스트/메모, 또는 Mac **미리보기**(도구 → 메모), Adobe Acrobat의 댓글(스티커 메모)
- 한 페이지에 메모가 여러 개면 위에서 아래 순서로 이어 붙입니다
- .pptx와 .pdf를 함께 열면 .pptx의 노트가 우선입니다

## 외장 모니터로 발표하기 (모니터엔 슬라이드만, 폰엔 버튼만)

iPhone을 USB-C·HDMI 어댑터로 모니터나 프로젝터에 연결하면 **EvenPptBridge** 앱이 모니터에 슬라이드만 전체화면으로 띄웁니다. 슬라이드는 모니터 해상도에 맞춰 선명하게 그려지고, 폰 화면에는 넘기기 버튼과 노트만 남습니다.

1. EvenPptBridge를 설치합니다(아래 "EvenPptBridge 설치" 참고, 0.2.0 이상).
2. Even 앱 EvenPptNotes에서 📂로 발표 .pptx와 .pdf를 엽니다.
3. EvenPptBridge를 열면 EvenPptNotes가 PDF를 자동으로 Bridge에 넘깁니다. Bridge의 **PDF** 버튼으로 직접 열어도 됩니다.
4. 모니터를 연결하고 **EvenPptBridge를 화면에 띄운 채** 발표합니다.
   - 폰: ◀ 이전 · 다음 ▶ · ▲ 노트 · 노트 ▼, 지금 슬라이드와 다음 슬라이드 미리보기
   - 안경: 탭·링·폰 버튼 어디서 넘겨도 모니터 슬라이드와 안경 노트가 같이 넘어갑니다.

- 위치의 기준은 EvenPptNotes입니다. Bridge 버튼은 EvenPptNotes에 명령을 보내고, EvenPptNotes가 숨긴 슬라이드를 건너뛰며 넘긴 결과를 모니터에 보냅니다.
- EvenPptNotes와 연결이 끊겨 있으면 Bridge가 슬라이드만 직접 넘기고, 다시 연결되면 EvenPptNotes가 그 위치로 따라옵니다.
- ⚠ 이때 Even 앱은 뒤에 있습니다. Even 앱이 뒤에 있는 동안 안경 노트가 계속 넘어가는지는 실제 iPhone에서 확인이 필요합니다.
- iOS 27부터는 앱이 **scene accessory**(`registerSceneAccessory(.externalNonInteractive…)`)를 등록해야 외장 모니터 화면을 받습니다. 등록하지 않으면 Info.plist에 선언해도 미러링만 됩니다. EvenPptBridge 0.3.0+는 등록합니다 (실제 iPhone + 4K 모니터 3840×2160 확인).
- 문제 확인용 기록은 앱의 Documents/bridge.log 에 남습니다 (`xcrun devicectl device copy from --domain-type appDataContainer --domain-identifier com.aikamisama.g2pptbridge --source Documents/bridge.log …`).
- ❗ 모니터에 폰 화면이 그대로 보이면(미러링) **EvenPptBridge가 앞에 있지 않은 것**입니다. iOS는 맨 앞에 있는 앱에게만 외장 모니터 전용 화면을 허락하고, 나머지 앱은 미러링합니다. Even 앱(EvenPptNotes)을 앞에 둔 채로는 슬라이드 전체화면이 나올 수 없습니다. Bridge 상단에 `모니터 1920×1080`처럼 해상도가 보이면 정상입니다.

## Apple Watch 리모컨 (R1 링 대신)

EvenPptBridge(0.3.0 이상)를 설치하면 Apple Watch 앱 **PPT 리모컨**이 함께 들어갑니다.

- **다음** (큰 초록 버튼) = 다음 슬라이드, **‹** = 이전 슬라이드 · 누를 때마다 손목에 진동
- **디지털 크라운** = 안경 노트 위·아래 (R1 링의 문지르기 대신)
- 맨 위: 슬라이드 번호와 노트 쪽수, 아래: 지금 노트 미리보기 · 점 색: 초록 = 안경 노트 연결, 노랑 = Bridge만 연결, 빨강 = iPhone 연결 없음
- 경로: 워치 → (WatchConnectivity) → iPhone EvenPptBridge → EvenPptNotes → 안경 노트·모니터. 폰의 파일 모드에서 동작합니다.

추가 기능 (옆으로 밀어 3쪽: 리모컨 · 타이머 · 설정)
- **더블 탭**: 엄지와 검지를 두 번 맞대면 다음 슬라이드 (Series 9 · Ultra 2 이상, watchOS 11+)
- **손목 튕기기**(설정에서 켜기): 손목을 빠르게 바깥으로 비틀면 다음, 안쪽이면 이전. 방향 반대로 설정 가능. 앱이 앞에 있을 때만 센서를 씁니다
  - ⚠️ watchOS 26부터는 시스템에도 같은 손목 튕기기 제스처가 있어서, 켜 둔 채로 비틀면 앱이 닫히고 **시계 화면으로 돌아갑니다**. 워치의 **설정 → 제스처 → 손목 튕기기**(또는 iPhone Watch 앱 → 제스처)를 끄세요.
- **발표 타이머**: 시간을 정하고 ▶. 리모컨 화면 위에 남은 시간(경고 시점부터 주황, 넘기면 빨강 +). 경고 시점(기본 5분 전) · 1분 전 · 시간 끝에 손목 진동 — 알림으로 예약해서 손목을 내려도 울립니다 (처음 시작할 때 알림 허용)
- **노트가 2쪽 이상**이면 위에 "노트 1/3"처럼 쪽수가 보이고, 디지털 크라운을 돌리면 다음·이전 쪽으로 넘어갑니다

설치·사용
1. iPhone의 **Watch** 앱 → 일반 → 사용 가능한 앱에서 **PPT 리모컨** 설치 (처음엔 워치의 설정 → 개인정보 보호 및 보안 → **개발자 모드** 켜기가 필요할 수 있음)
   - 개발자 모드 메뉴는 Xcode가 워치를 한 번 인식해야 나타납니다: iPhone을 USB로 Mac에 연결하고 워치 잠금을 푼 뒤 Xcode에서 ⇧⌘2(Devices and Simulators) → iPhone 아래에 워치가 나타나고 준비가 끝날 때까지 기다리기
2. 발표 중에는 EvenPptBridge를 폰 앞에 띄워 두고 워치에서 PPT 리모컨을 엽니다.
3. 손목을 내려도 리모컨이 유지되게: 워치의 설정 → 일반 → **화면 깨우기 → 앱으로 돌아가기**에서 PPT 리모컨을 **1시간 후**로.

## 클리커 모드 (iPhone을 PC·Mac 리모컨 + 공중 마우스로)

EvenPptBridge → **PC 연결** 탭 → **클리커 모드**. iPhone이 PC·Mac의 발표 리모컨이 됩니다. PowerPoint뿐 아니라 Keynote · Google Slides · PDF 뷰어 등 방향키로 넘기는 모든 앱에서 됩니다.

- **◀ 이전 / 다음 ▶**: ← / → 키를 보냅니다
- **공중 마우스**: 버튼을 누르고 있는 동안 폰을 좌우·위아래로 돌리면 커서가 움직입니다 (감도 슬라이더)
- **트랙패드**: 끌면 커서 이동, 탭하면 클릭 · **클릭** 버튼 · **화면 가리기**(B 키)
- Apple Watch의 이전·다음, 아이폰에 연결한 **블루투스 프레젠터**도 클리커 모드에서는 PC·Mac으로 갑니다
- **번호로 이동** (#): 슬라이드 번호를 넣으면 바로 이동합니다. 발표 탭에서는 모니터 슬라이드·안경 노트가(숨긴 슬라이드면 다음 보이는 슬라이드로), 클리커 모드에서는 PC에 번호 + Enter를 보내 PowerPoint·Keynote·Google Slides 발표가 그 슬라이드로 갑니다
- **▲ 노트 / 노트 ▼**: 지금 슬라이드의 안경 노트가 2쪽 이상이면 클리커 화면에도 노트 넘기기 버튼과 쪽수(예: 노트 1/3)가 나옵니다 (Apple Watch는 디지털 크라운)
- **발표 슬라이드·안경 노트도 같이 넘기기**(기본 켜짐): 클리커의 이전·다음이 PC와 함께 EvenPptBridge 발표 탭의 슬라이드·모니터·안경 노트도 넘깁니다

iPhone 앱은 USB 키보드·마우스나 블루투스 마우스가 될 수 없어서, **컴퓨터에 보조 앱 EvenPptClicker**를 실행해야 합니다. 이 앱이 명령을 받아 실제 키·마우스 입력을 만듭니다.

```
[iPhone EvenPptBridge 클리커 모드] ─USB(usbmux) 또는 블루투스 LE─▶ [EvenPptClicker] ─▶ 키·마우스 입력
```

USB와 블루투스가 둘 다 붙어 있으면 USB로만 보냅니다.

### Mac: `clicker-mac/`
1. 빌드: `cd clicker-mac && xcodegen generate && xcodebuild -scheme EvenPptClicker -configuration Release -derivedDataPath build build`
2. `build/Build/Products/Release/EvenPptClicker.app`을 응용 프로그램 폴더로 옮겨 실행 → 메뉴 막대에 커서 아이콘
3. 처음 한 번: 메뉴 막대 아이콘 → **손쉬운 사용 권한 열기** → EvenPptClicker 켜기. 블루투스 권한도 허용
4. USB 케이블을 꽂거나(처음엔 iPhone에서 "이 컴퓨터 신뢰"), 블루투스로 자동 연결
- 메뉴 막대에 "마지막 입력"은 바뀌는데 키가 안 눌리고 커서가 안 움직이면 **손쉬운 사용 권한이 없는 것**입니다. 권한 없이 만든 입력은 macOS가 조용히 버립니다. `tccutil reset Accessibility com.aikamisama.evenpptclicker` 후 앱을 다시 열면 권한 창이 뜹니다.
- 앱은 개발자 인증서로 서명돼 있어서 다시 빌드해도 권한이 유지됩니다 (임시 서명이면 빌드할 때마다 권한이 풀림).
- 받은 명령은 `~/Library/Logs/EvenPptClicker.log`에 남습니다 (문제 확인용).

### Windows: `clicker-windows/`
1. 빌드(.NET 8 SDK): `cd clicker-windows && dotnet publish -c Release` → `bin/Release/net8.0-windows10.0.19041.0/win-x64/publish/EvenPptClicker.exe` 하나 (약 78MB, .NET 설치 없이 실행)
   - 이 Mac에는 SDK가 외장 볼륨 `/Volumes/External/dotnet`에 있습니다:
     `DOTNET_ROOT=/Volumes/External/dotnet NUGET_PACKAGES=/Volumes/External/dotnet/.nuget/packages /Volumes/External/dotnet/dotnet publish -c Release`
2. Windows 10(2004) 이상에서 exe 실행 → 작업 표시줄 알림 영역에 아이콘 (우클릭 = 상태·종료)
3. USB: **Apple Devices** 앱(또는 iTunes)이 설치돼 있어야 iPhone을 인식합니다
4. 블루투스: PC에 블루투스 LE가 있어야 합니다. iOS는 앱이 뒤에 있으면 Windows에 광고가 보이지 않을 수 있어서, 처음 연결할 때는 EvenPptBridge를 앞에 띄워 두세요
- ⚠ Windows 앱은 Mac에서 빌드만 확인했고 실제 Windows에서는 아직 시험하지 않았습니다

## 블루투스 프레젠터 (아이폰에 연결)

시중의 블루투스 프레젠터(리모컨)를 iPhone에 페어링해 두면 EvenPptBridge가 앞에 있을 때 그 버튼을 받습니다.
- PageDown · → · ↓ · Space · Enter = 다음, PageUp · ← · ↑ = 이전, B · . = 화면 가리기(클리커 모드)
- 발표 탭: 모니터 슬라이드와 안경 노트를 넘깁니다 · 클리커 모드로 PC에 붙어 있으면: PC로 보냅니다
- EvenPptNotes(Even 앱)가 앞에 있을 때는 플러그인이 같은 키를 받아 넘깁니다

## USB로만 연결하기 (오프라인 노트북 · 네트워크 없음)

네트워크가 없는 노트북에서도, iPhone을 **USB 케이블로만** 연결해서 쓸 수 있습니다. 대신 폰에 보조 앱 **EvenPptBridge**(`ios-bridge/`)를 설치해야 합니다.

```
[노트북 서버] ─USB(usbmux)─▶ [iPhone: EvenPptBridge 127.0.0.1:8790] ◀─ [Even 플러그인] ─BLE─ [G2]
```

- 노트북 서버는 USB로 연결된 iPhone을 자동으로 찾아, EvenPptBridge(폰의 8791 포트)로 연결을 2개 미리 열어 둡니다.
- 플러그인은 저장된 서버 주소로 연결이 안 되면 `http://127.0.0.1:8790`(EvenPptBridge)을 자동으로 시도합니다. 설정의 **USB 보조 앱 주소 넣기** 버튼으로 직접 지정할 수도 있습니다.
- EvenPptBridge는 무음 오디오를 재생해서, Even 앱이 화면 앞에 있는 동안에도 멈추지 않습니다. 앱 안의 "백그라운드에서 계속 실행"이 켜져 있어야 합니다.

### EvenPptBridge 설치 (한 번만, Xcode가 있는 Mac에서)

1. 프로젝트를 만들고 Xcode로 엽니다.
   ```bash
   cd /Volumes/External/app/g2-ppt-notes/ios-bridge && xcodegen generate && open PPTNotesBridge.xcodeproj
   ```
2. Xcode → Settings → Accounts에서 Apple ID로 로그인합니다.
3. PPTNotesBridge 타깃 → Signing & Capabilities에서 Team을 내 계정(Personal Team)으로 고릅니다. 번들 ID가 겹친다고 나오면 `com.wonhyuk.g2pptbridge`를 다른 이름으로 바꾸세요.
4. iPhone을 USB로 연결하고, 상단에서 기기를 고른 뒤 ▶ 실행합니다.
5. iPhone 설정에서 아래 두 가지를 켜고 허용합니다.
   - 개인정보 보호 및 보안 → **개발자 모드**
   - 일반 → VPN 및 기기 관리 → 내 개발자 앱 **신뢰**

> 무료 Apple 계정으로 설치하면 **7일마다** 위 4번을 다시 해야 합니다. 유료 개발자 계정이면 1년입니다.

### 발표할 때 순서

1. iPhone에서 **EvenPptBridge**를 한 번 엽니다. "중계 포트: 열림"이 보이면 됩니다.
2. iPhone을 노트북에 USB로 연결합니다. 처음 연결할 때는 폰에서 "이 컴퓨터 신뢰"를 누릅니다.
3. 노트북에서 서버를 실행합니다(`./start.sh`). 터미널에 `[usb] iPhone 연결됨`, `[usb] 보조 앱 연결됨`이 나오면 준비가 끝난 것입니다.
4. Even 앱에서 EvenPptNotes를 엽니다. 처음 한 번은 설정에서 서버 주소 `http://127.0.0.1:8790`과 터미널에 표시된 토큰을 입력합니다.

### 알아둘 점

- EvenPptBridge를 앱 전환기에서 위로 밀어 종료하면 중계도 멈춥니다.
- 다른 앱이 오디오를 독점하면 백그라운드 유지가 잠깐 끊길 수 있습니다. 끝나면 자동으로 다시 켜집니다. 통화가 그런 예입니다.
- Windows 노트북은 USB 연결 자체는 지원합니다(Apple Devices 앱 또는 iTunes의 드라이버 필요). 하지만 PowerPoint 연동은 아직 Mac 전용입니다.
- 개발용: iOS 시뮬레이터에 EvenPptBridge를 띄우고 `node server/index.mjs --demo --port 8792 --usb-sim`을 실행하면 USB 없이 전체 경로를 시험할 수 있습니다.

## 화면에 맞게 조정하기

G2 폰트는 비례폭이라 줄바꿈 폭은 근사값입니다. 영문은 1칸, 한글은 2칸으로 셉니다.
- 기본값은 한 줄 58칸, 페이지당 8줄입니다. 공식 시뮬레이터에서 화면을 넘치지 않는 걸 확인했어요.
- 실제 안경에서 글자가 잘리거나 넘치면 폰 화면의 **설정**에서 줄이세요. URL에 `&cpl=54&lines=7`처럼 붙여도 됩니다. 값은 폰에 저장됩니다.

## HTTPS가 필요할 때

```bash
tailscale serve --bg 8790
```

이렇게 하면 `https://<mac이름>.<tailnet>.ts.net/?token=...`으로 열 수 있습니다. WebSocket도 자동으로 `wss://`를 씁니다.

## 개발

```bash
cd plugin
npm test                 # 줄바꿈/페이지 나누기 테스트
npm run build            # plugin/dist 생성 (서버가 이 폴더를 서빙)
npm run simulate         # 공식 Even Hub 시뮬레이터로 열기 (서버가 켜져 있어야 함)
npm run pack             # .ehpk 패키지 생성
```

## 패키지로 설치하기 (Even Hub)

```bash
cd /Volumes/External/app/g2-ppt-notes/plugin && npx evenhub login
```
```bash
cd /Volumes/External/app/g2-ppt-notes/plugin && npm run pack && npx evenhub create ppt-notes.ehpk --name "EvenPptNotes" --tagline "PPT 노트를 안경에" --icon icon.png
```

설치한 뒤 처음 열면 설정이 펼쳐집니다.
1. Mac 터미널의 `Tailscale: http://…:8790/?token=…` 줄을 보고 서버 주소와 토큰을 입력합니다. 토큰 칸에는 전체 주소를 붙여 넣어도 됩니다.
2. **저장하고 다시 연결**을 누릅니다. 값은 폰에 저장됩니다.

- 패키지 앱은 `plugin/app.json`의 network `whitelist`에 있는 서버에만 접속할 수 있습니다.
  - 내 PC 서버 주소(Tailscale IP, `https://….ts.net`)는 `plugin/app.local.json`에 넣으세요(`app.local.example.json` 참고, 저장소에는 올라가지 않음). `npm run pack`이 whitelist에 합쳐 줍니다. 기본 서버 주소는 `plugin/.env.local`의 `VITE_FALLBACK_SERVER`.
  - 다른 Mac에서 서버를 실행한다면 그 Mac의 주소를 추가하고 다시 패키징하세요.
- 접속 토큰은 `server/.token`에 저장됩니다. 지우면 새로 만들어지고, 그러면 QR을 다시 스캔해야 합니다.

## 파일 구성

- `server/index.mjs`: HTTP + WebSocket 서버, 토큰 인증, PowerPoint 감시, QR 출력
- `server/powerpoint.mjs`: PowerPoint for Mac AppleScript (현재 슬라이드, 노트, 이동)
- `server/demo.mjs`: 데모 슬라이드
- `plugin/src/glasses.ts`: Even Hub SDK 화면 구성과 입력 처리
- `plugin/src/connection.ts`: 자동 재연결과 하트비트
- `plugin/src/paginate.ts`: 안경 화면용 줄바꿈과 페이지 나누기
- `plugin/src/main.ts`: 상태 관리, 폰 화면, 키보드(프레젠터) 입력

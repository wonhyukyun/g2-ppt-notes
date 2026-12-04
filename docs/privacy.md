# EvenPptNotes Privacy Policy

**English** · [한국어](#korean)

Effective date: December 4, 2026

EvenPptNotes is an Even Hub plugin for Even Realities G2 glasses that shows the speaker notes of a presentation on the glasses. This policy covers the EvenPptNotes plugin and its companion apps in the same repository (EvenPptBridge, PPT Remote, EvenPptClicker).

## Summary

- The developer does not run any server for EvenPptNotes and does not collect, receive, store, or sell any of your data.
- There is no account, no advertising, no analytics, and no tracking.
- Your presentation files and settings stay on your own devices.

## What the plugin keeps on your phone

- **Files you open** (.pptx, .pdf) and the notes read from them are saved in the plugin's local storage on your phone (IndexedDB), so a presentation opens again quickly and works offline.
- **Settings** (mode, text size, connection addresses you enter, and similar) are saved in the plugin's local storage (localStorage).
- This data never leaves your phone unless you use one of the connections below. Removing the plugin from the Even app removes it.

## Network connections

The plugin connects only to addresses that are declared in its manifest and that you choose to use:

| Connection | When | What is sent |
|---|---|---|
| EvenPptBridge on the same phone (`127.0.0.1:8792`) | When you use EvenPptBridge for an external monitor | The open PDF and the current slide's number, title and notes, to the app on the same phone |
| Your own PC server (`127.0.0.1:8790` over USB, beta) | Only in PC link mode, which you turn on | Slide commands; the server on your own computer sends back the current slide and notes |
| Google Apps Script (`script.google.com`, beta) | Only in Google Slides mode, with a web app you deploy yourself | The presentation ID and the key you set, to **your own** Apps Script web app, which reads the notes from your Google account |

None of these connections go to the developer. Google's handling of your Google account data is governed by Google's privacy policy.

## Companion apps

- **EvenPptBridge** (iPhone) opens the files you choose, shows slides on an external display, and talks to the plugin and to PPT Remote over connections inside your own devices (the same phone, USB, Bluetooth, and Apple Watch). It keeps a short diagnostic log on the phone that you can share yourself from Settings → Log. Optional tips in Settings are In-App Purchases processed by Apple; the developer does not receive your payment details or identity.
- **EvenPptClicker** (Mac · Windows) turns commands from your iPhone into key and mouse input on your own computer. It needs the operating system's accessibility (input control) permission for that purpose only.

## Children

EvenPptNotes is not directed at children and does not knowingly collect any data from anyone.

## Changes

Changes to this policy are published at this address, with a new effective date.

## Contact

Questions: https://github.com/wonhyukyun/g2-ppt-notes/issues

---

<a id="korean"></a>

# EvenPptNotes 개인정보 처리방침

[English](#evenpptnotes-privacy-policy) · **한국어**

시행일: 2026년 12월 4일

EvenPptNotes는 Even Realities G2 안경에 발표자 노트를 보여 주는 Even Hub 플러그인입니다. 이 방침은 EvenPptNotes 플러그인과 같은 저장소의 보조 앱(EvenPptBridge, PPT 리모컨, EvenPptClicker)에 적용됩니다.

## 요약

- 개발자는 EvenPptNotes를 위한 서버를 운영하지 않으며, 이용자의 어떤 정보도 수집 · 수신 · 보관 · 판매하지 않습니다.
- 계정, 광고, 분석, 추적이 없습니다.
- 발표 파일과 설정은 이용자의 기기에만 있습니다.

## 폰에 저장하는 것

- **연 파일**(.pptx, .pdf)과 거기서 읽은 노트는 다시 빠르게 열고 오프라인에서도 쓸 수 있도록 폰의 플러그인 저장소(IndexedDB)에 저장합니다.
- **설정**(모드, 글자 크기, 직접 입력한 연결 주소 등)은 플러그인 저장소(localStorage)에 저장합니다.
- 아래 연결을 쓰지 않는 한 이 정보는 폰 밖으로 나가지 않습니다. Even 앱에서 플러그인을 지우면 함께 지워집니다.

## 네트워크 연결

플러그인은 매니페스트에 선언된 주소 가운데 이용자가 쓰기로 한 곳에만 연결합니다.

| 연결 | 언제 | 보내는 것 |
|---|---|---|
| 같은 폰의 EvenPptBridge (`127.0.0.1:8792`) | 외장 모니터 발표에 EvenPptBridge를 쓸 때 | 연 PDF와 지금 슬라이드의 번호 · 제목 · 노트 (같은 폰 안의 앱으로) |
| 내 PC 서버 (USB를 통한 `127.0.0.1:8790`, 베타) | 이용자가 켠 PC 연결 모드에서만 | 슬라이드 넘기기 명령. 내 컴퓨터의 서버가 지금 슬라이드와 노트를 돌려보냅니다 |
| Google Apps Script (`script.google.com`, 베타) | 이용자가 직접 배포한 웹 앱으로 Google Slides 모드를 쓸 때만 | 프레젠테이션 ID와 이용자가 정한 키를 **이용자 자신의** Apps Script 웹 앱으로. 웹 앱이 이용자의 Google 계정에서 노트를 읽습니다 |

어느 연결도 개발자에게 가지 않습니다. Google 계정 정보의 처리는 Google 개인정보처리방침을 따릅니다.

## 보조 앱

- **EvenPptBridge**(iPhone)는 이용자가 고른 파일을 열고 외장 모니터에 슬라이드를 보여 주며, 이용자 자신의 기기 안(같은 폰, USB, 블루투스, Apple Watch)에서만 플러그인 · PPT 리모컨과 주고받습니다. 문제 확인용 기록을 폰에 짧게 남기며, 이용자가 설정 → 기록에서 직접 공유할 수 있습니다. 설정의 팁(선택)은 Apple이 처리하는 앱 내 결제이며, 개발자는 이용자의 결제 정보나 신원을 받지 않습니다.
- **EvenPptClicker**(Mac · Windows)는 iPhone에서 온 명령을 이용자 컴퓨터의 키 · 마우스 입력으로 바꿉니다. 이 목적으로만 운영체제의 손쉬운 사용(입력 제어) 권한이 필요합니다.

## 아동

EvenPptNotes는 아동을 대상으로 하지 않으며, 누구의 정보도 수집하지 않습니다.

## 변경

이 방침이 바뀌면 이 주소에 새 시행일과 함께 게시합니다.

## 문의

https://github.com/wonhyukyun/g2-ppt-notes/issues

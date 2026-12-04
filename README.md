# G2 EvenPptNotes

**English** · [한국어](#korean) · [日本語](#japanese)

**EvenPptNotes** is an Even Hub plugin that shows a slide's **speaker notes** on Even Realities G2 glasses. This repository also holds the helper apps that work with it.

| Component | Folder | What it does |
|---|---|---|
| **EvenPptNotes** (Even Hub plugin) | `plugin/` | Shows notes on the glasses, handles ring and touchpad input, provides the phone control screen |
| PC server (beta) | `server/` | Reads the current slide and notes from PowerPoint on a Mac, sends them to the plugin, and passes slide commands back to PowerPoint |
| **EvenPptBridge** (iPhone app) | `ios-bridge/Bridge/` | Opens presentation files · slides on an external monitor · notes on the phone · PC link (USB relay and clicker mode, beta) |
| **PPT Remote** (Apple Watch app) | `ios-bridge/Watch/` | Changes slides and note pages from your wrist, presentation timer |
| **EvenPptClicker** (Mac · Windows, beta) | `clicker-mac/`, `clicker-windows/` | Receives clicker-mode commands and turns them into key and mouse input on the computer |
| Apps Script web app | `apps-script/` | Reads Google Slides notes and slide images on the plugin's behalf |

EvenPptNotes has three modes.

| Mode | Description |
|---|---|
| **Files on phone** (폰의 파일, default) | Opens a .pptx or .pdf saved on the iPhone. Needs no computer and no internet |
| **PC link** (PC 연결, beta) | Works with PowerPoint on a Mac over Tailscale or USB |
| **Google Slides** (beta) | Opens Google Slides through an Apps Script web app |

Beta modes appear in the mode list only after you turn on **Use beta features** (베타 기능 사용) in the plugin settings (⚙︎).

- You can also present with **EvenPptBridge alone**, without the glasses. See "Presenting with EvenPptBridge alone" below.
- **Every feature that connects to a PC or Mac is beta** (PowerPoint link, USB connection, clicker mode). They are collected in the "PC · Mac link (beta)" chapter near the end.

> The EvenPptNotes screen on the phone is in Korean only. This document gives an English name for each label, with the on-screen Korean label in parentheses. EvenPptBridge, PPT Remote and EvenPptClicker are localized in English, Japanese and Korean.

## Presenting from a file on the phone (simplest, no internet)

Open a file saved on the iPhone directly in the app, with no links or setup.

1. Save the presentation to the iPhone **Files** app. Any method works: "Send a copy" from the Google Drive app, saving a mail attachment, AirDrop, and so on.
   - **.pptx**: provides the speaker notes.
   - **.pdf**: provides the presentation screen (slide images). Make one with "Download → PDF" in Google Slides or "Export as PDF" in PowerPoint.
2. Tap **📂** at the top right of EvenPptNotes and pick the file. You can pick both files together. The app switches to "Files on phone" mode automatically.
3. The notes appear on the glasses. If you also opened a .pdf, tap **▶ Start presenting** (▶ 발표 시작) to show the slides on the phone screen, then mirror the phone.

- Opened files are stored on the phone, so the app starts with them next time. Opening a different presentation clears earlier files with other names.
- Hidden slides are skipped. Page numbers still line up when the PDF was made without the hidden slides. If the counts do not match, a warning is written to the log.
- Even a .pptx of tens of MB opens quickly, because only the parts needed for notes are read. A 60 MB, 120-slide file took 0.3 seconds.
- If **Google Drive does not appear** in the 📂 file picker: in the iPhone **Files app → Browse → ⋯ at the top right → Edit**, turn on Google Drive (the Google Drive app must be installed). If that is not possible, use **📁 Pick from Drive** (📁 Drive에서 고르기) in Google Slides mode below.

## Presenting with EvenPptBridge alone (no glasses, no plugin)

EvenPptBridge reads .pptx files itself, so you can present while reading your notes on the phone, without Even G2 or EvenPptNotes.

1. On the **Present** screen of EvenPptBridge, tap **Open File** (folder icon, top right) and pick a .pptx or .pdf. You can also long-press a file in the Files app or a share sheet and choose **Open in EvenPptBridge**.
2. When you open a .pptx, slide titles and notes appear right away and the app starts making slide images. Once they are ready, they are used for the phone preview (current and next slide) and for the external monitor.
3. Change slides with **Previous** · **Next**, the Apple Watch, or a Bluetooth presenter. The phone shows the full notes of the current slide (scroll if they are long).

- Hidden slides are left out.
- Slide images are drawn with the Office document preview built into iOS, so they can look slightly different from PowerPoint. If the images cannot be made, only the notes are shown (a message is written to the log).
- If you need an exact picture, **open the .pptx first, then the .pdf of the same presentation**. The PDF provides the slide screen and the .pptx provides the notes. The PDF page count must equal either the total number of slides in the .pptx or the number without hidden slides. Otherwise it is treated as a different presentation and the .pptx notes are dropped. In the other direction, opening a new .pptx drops the previous PDF.
- If you open only a .pdf, only the slide screen is shown. Reading PDF comments as notes is available in EvenPptNotes only.
- The **Notes** up/down buttons turn pages of the glasses notes, so they appear only while EvenPptNotes is connected and the notes of the current slide have two or more pages.
- The last opened file and position are remembered, so the app resumes from there.
- Tap the gear icon (top left) to open **Settings**. Turn on **Keep screen on** to stop the phone from locking during the presentation (it is always on while an external monitor is connected). Settings also has **Keep running in background**, **Use beta features** (shows the PC link tab, see "PC · Mac link (beta)"), and the **Log**.
- If you later open EvenPptNotes in the Even app, it connects automatically, and from then on EvenPptNotes is the reference for the position.

## Slides and notes from a single PDF (PDF comments)

A PDF has no speaker-notes field like a .pptx. Instead, **add a comment (annotation or sticky note) to each page**, and EvenPptNotes uses it as the glasses notes for that page. Comments are not part of the page image, so the monitor shows only the slide.

- Adding comments: open the PDF in the iPhone **Files** app → Markup (pen icon) → **+** → Text / Note, or use **Preview** on a Mac (Tools → Annotate → Note), or comments (sticky notes) in Adobe Acrobat
- Several comments on one page are joined from top to bottom
- If you open a .pptx and a .pdf together, the .pptx notes take priority

## Changing slides

| Method | Action |
|---|---|
| **R1 ring / glasses touchpad** | Tap: next slide · Long press: previous slide · Swipe up/down: turn note pages · Double tap: quit the app |
| **Bluetooth presenter paired with the phone** (experimental) | Works while the plugin screen is open in the Even app. PageDown · → · ↓ · Space · Enter · N = next, PageUp · ← · ↑ · Backspace · P = previous. Check that keys show up in the "Presenter test" box (폰에 연결한 프레젠터 테스트) on the screen |

- Double tap is used for quitting because of an Even Hub review rule (double tap on the root screen = exit confirmation), so the previous slide is on long press.
- You can also change slides with the EvenPptBridge buttons, the Apple Watch, or a Bluetooth presenter received by EvenPptBridge (see the sections below).

## Presenting on an external monitor (slides on the monitor, buttons on the phone)

Connect the iPhone to a monitor or projector with a USB-C or HDMI adapter and **EvenPptBridge** shows only the slides, full screen, on the monitor. Slides are drawn sharply at the monitor's resolution, and the phone keeps only the buttons and notes.

1. Install EvenPptBridge (see "Installing EvenPptBridge" below, 0.2.0 or later).
2. In EvenPptNotes in the Even app, open the presentation .pptx and .pdf with 📂.
3. Open EvenPptBridge and EvenPptNotes hands the PDF over automatically. You can also open a .pdf or .pptx yourself with **Open File** in Bridge (for use without glasses, see "Presenting with EvenPptBridge alone" above).
4. Connect the monitor and present **with EvenPptBridge on screen**. The phone does not auto-lock while a monitor is connected.
   - Phone: Previous · Next, Notes up/down, previews of the current and next slide
   - Glasses: wherever you change slides — tap, ring, or phone buttons — the monitor slide and the glasses notes move together.

- EvenPptNotes is the reference for the position. Bridge buttons send commands to EvenPptNotes, which skips hidden slides and sends the result to the monitor.
- While EvenPptNotes is disconnected, Bridge changes slides by itself. When it reconnects, EvenPptNotes follows to that position.
- ⚠ In this setup the Even app is in the background. Whether the glasses notes keep updating while the Even app is in the background still needs checking on a real iPhone.
- From iOS 27, an app must register a **scene accessory** (`registerSceneAccessory(.externalNonInteractive…)`) to receive the external display scene. Without it, the display is only mirrored even if Info.plist declares the scene. EvenPptBridge 0.3.0+ registers it (checked on a real iPhone with a 3840×2160 4K monitor).
- A troubleshooting log is written to Documents/bridge.log in the app (`xcrun devicectl device copy from --domain-type appDataContainer --domain-identifier com.aikamisama.g2pptbridge --source Documents/bridge.log …`).
- ❗ If the monitor shows the phone screen as is (mirroring), **EvenPptBridge is not in the foreground**. iOS gives the dedicated external display only to the frontmost app and mirrors everything else. Full-screen slides cannot appear while the Even app (EvenPptNotes) is in front. If the top of Bridge shows a resolution such as `Monitor 1920×1080`, it is working.
- ⚠ **The Even app blocks plugins from opening other apps** (the Even SDK has no app-launch function and the web view does not pass on `pptbridge://` links — all three methods failed in 0.9.2). So "Open EvenPptBridge automatically when a file is opened" (파일을 열면 EvenPptBridge 앱 자동으로 띄우기) in the EvenPptNotes settings is off by default, and the 📺 EvenPptBridge button only shows guidance when it is blocked. To switch to EvenPptBridge:
  - App switcher: swipe up from the bottom edge and pick EvenPptBridge
  - Back Tap: **Shortcuts** app → new shortcut → "Open App" → EvenPptBridge, then Settings → Accessibility → Touch → **Back Tap** → assign the shortcut to Double Tap → tap the back of the phone twice

## Apple Watch remote (instead of the R1 ring)

Installing EvenPptBridge (0.3.0 or later) also installs the Apple Watch app **PPT Remote**.

- **Next** (large green button) = next slide, **‹** = previous slide · a haptic tap on every press
- **Digital Crown** = glasses notes up / down (instead of rubbing the R1 ring)
- Top: slide number and note page count, below: preview of the current notes · Dot color: green = glasses notes connected, yellow = Bridge only, red = no iPhone connection
- Path: watch → (WatchConnectivity) → iPhone EvenPptBridge → EvenPptNotes → glasses notes and monitor. EvenPptNotes must be in "Files on phone" mode.
- It also works for a file opened directly in Bridge without EvenPptNotes. In that case only the slides move, and if you opened a .pptx the watch shows the beginning of that slide's notes.
- While EvenPptBridge is connected to a PC or Mac in clicker mode (beta), Prev and Next on the watch go to the computer.

Extra features (swipe sideways for three pages: remote · timer · settings)
- **Double Tap**: tap thumb and index finger together twice for the next slide (Series 9 · Ultra 2 or later, watchOS 11+)
- **Wrist flick** (turn on in settings): flick the wrist outward quickly for next, inward for previous. The direction can be reversed. While it is on, the watch opens an extended runtime session (up to 1 hour), so it keeps detecting and sending to the iPhone even when the flick turns the screen off. The session starts while PPT Remote is on screen
  - ⚠️ From watchOS 26 the system has the same wrist flick gesture, so flicking with it enabled closes the app and **returns to the watch face**. Turn off **Settings → Gestures → Wrist Flick** on the watch (or iPhone Watch app → Gestures).
- **Presentation timer**: set a time and press ▶. The remaining time is shown at the top of the remote screen (orange from the warning point, red with + when over). The wrist vibrates at the warning point (default 5 minutes before), 1 minute before, and at the end. These are scheduled as notifications, so they fire even with the wrist down (allow notifications the first time)
- **When the notes have two or more pages**, the top shows the page count such as "1/3", and turning the Digital Crown moves to the next or previous page

Install and use
1. In the iPhone **Watch** app → General → Available Apps, install **PPT Remote** (the first time, you may need to turn on **Developer Mode** in Settings → Privacy & Security on the watch)
   - The Developer Mode menu appears only after Xcode has recognized the watch once: connect the iPhone to the Mac with USB, unlock the watch, then in Xcode press ⇧⌘2 (Devices and Simulators) and wait until the watch appears under the iPhone and finishes preparing
2. While presenting, keep EvenPptBridge in front on the phone and open PPT Remote on the watch. Commands from the watch are designed to wake Bridge and be delivered even when Bridge is in the background, but the external monitor screen appears only while Bridge is in front. If the watch shows "Keep EvenPptBridge open on your iPhone", open Bridge once on the phone.
3. To keep the remote on screen with the wrist down: on the watch, Settings → General → **Return to Clock** (or Wake Screen → Return to App) and set PPT Remote to **After 1 hour**.

## Bluetooth presenter (paired with the iPhone)

Pair an ordinary Bluetooth presenter (remote) with the iPhone and EvenPptBridge receives its buttons while it is in front.
- PageDown · → · ↓ · Space · Enter · N = next, PageUp · ← · ↑ · P = previous, B · . = blank screen (clicker mode only)
- Present tab: changes the monitor slide and the glasses notes · when connected to a PC or Mac in clicker mode (beta): sends to the computer
- While EvenPptNotes (the Even app) is in front, the plugin receives the same keys and changes slides

## Installing EvenPptBridge (once, on a Mac with Xcode)

1. Generate the project and open it in Xcode.
   ```bash
   cd ios-bridge && xcodegen generate && open PPTNotesBridge.xcodeproj
   ```
2. Sign in with your Apple ID in Xcode → Settings → Accounts.
3. For both targets, **PPTNotesBridge** (iPhone) and **PPTRemoteWatch** (watch), choose your own account (Personal Team) as the Team in Signing & Capabilities. Alternatively, change `DEVELOPMENT_TEAM` in `project.yml` to your team ID and run `xcodegen generate` again.
   - If the bundle ID is reported as taken, change three places together: `com.aikamisama.g2pptbridge` and `com.aikamisama.g2pptbridge.watchkitapp` in `project.yml`, and `WKCompanionAppBundleIdentifier` in `Watch/Info.plist`. The watch app ID must start with the iPhone app ID.
   - Requires iOS 16 and watchOS 9 or later.
4. Connect the iPhone with USB, select the device at the top, and press ▶ Run. The Apple Watch app is installed with it.
5. In iPhone Settings, turn on and allow these two.
   - Privacy & Security → **Developer Mode**
   - General → VPN & Device Management → **Trust** your developer app

> With a free Apple account you have to repeat step 4 **every 7 days**. With a paid developer account it lasts a year.

## Fitting the text to the display

The G2 font is proportional, so line width is an approximation. Latin characters count as 1 unit and Korean characters as 2.
- The defaults are 58 units per line and 8 lines per page, checked in the official simulator not to overflow the display.
- If text is cut off or overflows on the real glasses, lower the values in **Settings** on the phone screen. You can also append `&cpl=54&lines=7` to the URL. The values are stored on the phone.

## Presenting with Google Slides (no computer · beta)

Turn on **Use beta features** (베타 기능 사용) in the plugin settings, then choose under **Mode** (모드).

| Mode | When | How slides change |
|---|---|---|
| **Google Slides · notes only** (A) | Presenting with Google Slides on another computer | Turn the notes with the glasses (ring or touchpad) and change the presentation screen separately on the computer. The slide title is shown at the top of the glasses, so you notice at once if they drift apart |
| **Google Slides · presentation screen** (B) | Presenting with the phone alone | Tap "▶ Start presenting" and the slide fills the phone screen. Mirror the phone with AirPlay or an HDMI adapter. Changing slides with the ring, touchpad, presenter, or a screen tap (left 30% = previous, the rest = next) moves the slide and notes together |

- Hidden slides are skipped.
- If you edit notes during the presentation, tap **Reload notes** (노트 다시 불러오기). The current slide is kept.
- Mode B shows slides as images. Animations, transitions and videos do not play.
- The phone must be connected to the internet.

### Apps Script setup (once)

Google sign-in is blocked inside the Even app, so a small web app that "runs as you" in your own account reads the notes instead.

1. Create a **new project** at [script.google.com](https://script.google.com) and paste in the contents of `apps-script/Code.gs`.
2. In Project Settings (⚙︎), turn on **"Show appsscript.json manifest file"** and paste in the contents of `apps-script/appsscript.json`.
3. On the same screen, add `KEY` = a long string nobody can guess under **Script Properties**.
4. Choose **Deploy → New deployment → Web app**. Set Execute as "Me" and Who has access to "Anyone", deploy, and grant the permissions.
5. Enter these three values in the plugin settings and tap **Save and apply** (저장하고 적용).
   - Web app URL (`…/exec`)
   - KEY
   - Presentation: instead of pasting a link, tap **📁 Pick from Drive** (📁 Drive에서 고르기) to choose from the Google Slides and .pptx files in your Drive (most recent first, searchable by name).
   - Afterwards, switch to another presentation at any time with the **📁 Drive** button on the screen.
   - After editing Code.gs, redeploy with **Deploy → Manage deployments → ✏️ → Version: New version → Deploy** for the change to take effect (the web app URL stays the same).

> Someone who knows the web app address still cannot read anything without the KEY. If the KEY leaks, change it in Script Properties.

## PC · Mac link (beta)

Every feature that connects to a PC or Mac is **beta**. The default "Files on phone" method works without a computer.

| Feature | What it connects | Needed on the computer |
|---|---|---|
| **PowerPoint link** (PC link mode) | Notes of the current slide in PowerPoint on a Mac, to the glasses | Run `server/` (Mac only) · Tailscale or USB |
| **USB-only connection** | Same as above, over a USB cable with no network | Run `server/` · EvenPptBridge on the iPhone |
| **Clicker mode** | The iPhone as a presentation remote and air mouse for a PC or Mac | EvenPptClicker (Mac · Windows) |

- To use PC link mode in EvenPptNotes, turn on **Use beta features** (베타 기능 사용) in settings (⚙︎) and set the mode to **PC link** (PC 연결). Opening the plugin from the QR code printed by the server selects PC link mode automatically.
- In EvenPptBridge, turn on **Settings (gear icon) → Use beta features** first. The **PC link** tab then appears, with **Server mode** (USB relay) and **Clicker mode**. While the setting is off, the tab is hidden and the app opens neither the relay ports nor the clicker's USB and Bluetooth connections.

### Linking with PowerPoint on a Mac (PC link mode)

```
[Mac PowerPoint] ─AppleScript─ [server :8790] ══ Tailscale ══ [iPhone Even app · plugin] ─BLE─ [G2]
```

```bash
./start.sh            # link with PowerPoint
./start.sh --demo     # test with demo slides, without PowerPoint
```

1. The terminal prints an address such as `Tailscale: http://100.x.x.x:8790/?token=...` and a QR code.
2. Turn on Tailscale on the iPhone and scan the QR code in the Even app's developer mode.
3. The notes of the current slide appear on the glasses. Opening the same address in a phone or computer browser shows the control screen and a preview of the glasses display.

> On first run macOS asks whether Terminal may control Microsoft PowerPoint / System Events. You must click **Allow** for the notes to be read.
> To change it later, go to System Settings → Privacy & Security → Automation.

- When you change slides in PowerPoint with a **presenter connected to the Mac**, the glasses notes follow within 0.4 seconds. This is the recommended method in this mode.
- When you change slides with the glasses, the ring, or a presenter paired with the phone, the plugin sends a command to the server, which moves PowerPoint.
- During a slide show the show window is the reference. In the editing view the selected slide is.
- The access token is stored in `server/.token`. If you delete it, a new one is created and you have to scan the QR code again.

### USB-only connection (offline laptop, no network)

On a laptop with no network you can connect the iPhone with **a USB cable alone**. The helper app **EvenPptBridge** must be installed on the phone (see "Installing EvenPptBridge" above).

```
[laptop server] ─USB(usbmux)─▶ [iPhone: EvenPptBridge 127.0.0.1:8790] ◀─ [Even plugin] ─BLE─ [G2]
```

- The laptop server finds a USB-connected iPhone automatically and keeps two connections open to EvenPptBridge (port 8791 on the phone).
- If the plugin cannot reach the saved server address, it tries `http://127.0.0.1:8790` (EvenPptBridge) automatically. You can also set it with the **Use USB helper app address** button (USB 보조 앱 주소 넣기) in settings.
- EvenPptBridge plays silent audio so that it is not suspended while the Even app is in front. **Keep running in background** must be on in the app's Settings.

#### Steps when presenting

1. Open **EvenPptBridge** on the iPhone, turn on **Settings → Use beta features**, and choose the **PC link** tab → **Server mode**. It is ready when you see "Relay port: Open".
2. Connect the iPhone to the laptop with USB. The first time, tap "Trust This Computer" on the phone.
3. Start the server on the laptop (`./start.sh`). It is ready when the terminal prints `[usb] iPhone 연결됨` and `[usb] 보조 앱 연결됨`.
4. Open EvenPptNotes in the Even app. The first time, turn on **Use beta features** in settings, set the mode to **PC link**, and enter the server address `http://127.0.0.1:8790` and the token shown in the terminal.

#### Good to know

- Swiping EvenPptBridge away in the app switcher stops the relay too.
- If another app takes over audio, the background keep-alive can drop briefly. It restarts automatically afterwards. A phone call is one example.
- A Windows laptop supports the USB connection itself (it needs the driver from the Apple Devices app or iTunes), but the PowerPoint link is Mac only for now.
- For development: run EvenPptBridge in the iOS simulator and start `node server/index.mjs --demo --port 8792 --usb-sim` to test the whole path without USB.

### When you need HTTPS

```bash
tailscale serve --bg 8790
```

After this you can open `https://<mac-name>.<tailnet>.ts.net/?token=...`. WebSocket switches to `wss://` automatically.

### Using the PC server from a packaged plugin

How to connect to the PC server from EvenPptNotes installed as a package (.ehpk) instead of opened from the QR code.

1. In settings (⚙︎), turn on **Use beta features** and set the mode to **PC link**.
2. Read the `Tailscale: http://…:8790/?token=…` line in the Mac terminal and enter the server address and token. You can paste the whole address into the token field.
3. Tap **Save and apply** (저장하고 적용). The values are stored on the phone.

- A packaged app can reach only the servers listed in the network `whitelist` of `plugin/app.json`.
  - Put your own PC server address (Tailscale IP, `https://….ts.net`) in `plugin/app.local.json` (see `app.local.example.json`; it is not committed). `npm run pack` merges it into the whitelist. The default server address is `VITE_FALLBACK_SERVER` in `plugin/.env.local`.
  - If you run the server on another Mac, add that Mac's address and package again.

### Clicker mode (iPhone as a PC · Mac remote and air mouse)

EvenPptBridge → **PC link** tab (needs **Settings → Use beta features**) → **Clicker mode**. The iPhone becomes a presentation remote for a PC or Mac. It works in PowerPoint and in any app that changes pages with Page Up / Page Down, such as Keynote, Google Slides, and PDF viewers.

- **Previous / Next**: sends Page Up / Page Down
- **Air mouse**: while holding the button, turn the phone left/right and up/down to move the cursor (sensitivity slider)
- **Trackpad**: drag to move the cursor, tap to click · **Click** button · **Blank screen** (B key)
- Prev and Next on the Apple Watch and a **Bluetooth presenter** paired with the iPhone also go to the computer in clicker mode
- **Go to number** (#): enter a slide number to jump there. In the Present tab the monitor slide and glasses notes move (to the next visible slide if that one is hidden). In clicker mode the number + Enter is sent to the computer, so a PowerPoint, Keynote, or Google Slides show jumps to that slide
- **Notes up / down**: when the glasses notes of the current slide have two or more pages, the clicker screen also shows note buttons and the page count (for example 1/3) (on the Apple Watch, use the Digital Crown)
- **Also move the presentation slide and glasses notes** (on by default): Prev and Next in the clicker also move the slide, monitor, and glasses notes of the Present tab in EvenPptBridge

An iPhone app cannot act as a USB keyboard or mouse or as a Bluetooth mouse, so you have to run **the helper app EvenPptClicker on the computer**. It receives the commands and produces the real key and mouse input.

```
[iPhone EvenPptBridge clicker mode] ─USB(usbmux) or Bluetooth LE─▶ [EvenPptClicker] ─▶ key and mouse input
```

When both USB and Bluetooth are connected, only USB is used.

#### Mac
1. Download `EvenPptClicker-mac-<version>.zip` from [Releases](https://github.com/wonhyukyun/g2-ppt-notes/releases) (macOS 13 or later, Apple silicon and Intel)
2. Unzip it, move **EvenPptClicker.app** to the Applications folder, and open it → a cursor icon appears in the menu bar
3. The app is not notarized, so macOS blocks it the first time. Open **System Settings → Privacy & Security** and click **Open Anyway**
4. First time only: menu bar icon → **Open Accessibility settings** → turn on EvenPptClicker. Allow Bluetooth too
5. Plug in a USB cable (the first time, tap "Trust This Computer" on the iPhone), or let it connect over Bluetooth automatically
- If "Last input" in the menu changes but no key is pressed and the cursor does not move, **Accessibility permission is missing**. macOS silently drops input created without it. Run `tccutil reset Accessibility com.aikamisama.evenpptclicker` and reopen the app to get the permission prompt. Do the same after installing a new version.
- Received commands are logged to `~/Library/Logs/EvenPptClicker.log` (for troubleshooting).
- Building from source (`clicker-mac/`): `cd clicker-mac && xcodegen generate && xcodebuild -scheme EvenPptClicker -configuration Release -derivedDataPath build build`, then use `build/Build/Products/Release/EvenPptClicker.app`. The project signs with a developer certificate so the permission survives rebuilds (with ad-hoc signing it is lost on every build). Set your own team in `clicker-mac/project.yml`.

#### Windows
1. Download `EvenPptClicker-windows-x64-<version>.exe` from [Releases](https://github.com/wonhyukyun/g2-ppt-notes/releases) (a single file of about 78 MB, runs without installing .NET)
2. Run it on Windows 10 (2004) or later → an icon appears in the taskbar notification area (right-click = status and quit). The exe is not code-signed, so if SmartScreen warns you, choose **More info → Run anyway**
3. USB: the **Apple Devices** app (or iTunes) must be installed for the iPhone to be recognized
4. Bluetooth: the PC needs Bluetooth LE. iOS advertising may not be visible to Windows while the app is in the background, so keep EvenPptBridge in front when connecting for the first time
- ⚠ The Windows app has only been build-checked on a Mac and has not yet been tested on real Windows
- Building from source (`clicker-windows/`, .NET 8 SDK): `cd clicker-windows && dotnet publish -c Release` → `bin/Release/net8.0-windows10.0.19041.0/win-x64/publish/EvenPptClicker.exe`

## Development

```bash
cd plugin
npm test                 # line wrapping / pagination · .pptx reading · PDF comment tests
npm run build            # builds plugin/dist (served by the PC server)
npm run simulate         # opens the official Even Hub simulator (the PC server must be running)
npm run pack             # builds the .ehpk package (adds your own addresses from app.local.json)
npm run pack:public      # builds ppt-notes-public.ehpk for public release (without app.local.json and .env.local)
```

The app icons come from `art/icon.svg` (iPhone · Watch) and `art/icon-mac.svg` (Mac · Windows). After editing them, run `art/build-icons.sh` to regenerate the PNG and ICO files of each app (macOS, needs the Xcode command line tools and python3).

A debug build of EvenPptBridge opens a file at launch when started with the argument `-openFile <path>` (a relative path is resolved against the app's Documents folder).

## Installing as a package (Even Hub)

```bash
cd plugin && npx evenhub login
```
```bash
cd plugin && npm run pack && npx evenhub create ppt-notes.ehpk --name "EvenPptNotes" --tagline "PPT 노트를 안경에" --icon icon.png
```

To publish for everyone, upload a package made with `npm run pack:public` (it stops if the build still contains an address from `app.local.json` or `.env.local`):

```bash
cd plugin && npm run pack:public && npx evenhub upload ppt-notes-public.ehpk -m "<changelog>"
```

`npx evenhub promote <version> --to beta` puts a version on the beta channel. Public release is requested in the Even Hub portal (https://hub.evenrealities.com → app → Builds).

A plugin installed as a package starts in the default "Files on phone" mode. To connect it to the PC server, see "Using the PC server from a packaged plugin" under "PC · Mac link (beta)".

## File layout

PC server (`server/`)
- `index.mjs`: HTTP + WebSocket server, token authentication, PowerPoint polling, QR output
- `powerpoint.mjs`: AppleScript for PowerPoint for Mac (current slide, notes, navigation)
- `usbmux.mjs`: opens connections to EvenPptBridge on a USB-connected iPhone
- `demo.mjs`: demo slides

EvenPptNotes plugin (`plugin/src/`)
- `main.ts`: modes and state, phone screen, keyboard (presenter) input
- `glasses.ts`: Even Hub SDK page layout and input handling
- `paginate.ts`: line wrapping and pagination for the glasses display
- `connection.ts`: PC server connection, automatic reconnect and heartbeat
- `pptx.ts`: reads slide order, titles, hidden flags and notes from a .pptx
- `pdf.ts`, `pdfnotes.ts`: draws PDF slides, reads PDF comments as notes
- `google.ts`: calls the Apps Script web app (Google Slides modes)
- `monitor.ts`: connection to EvenPptBridge on the same phone (127.0.0.1:8792)
- `store.ts`: stores opened files on the phone (IndexedDB)

EvenPptBridge (`ios-bridge/Bridge/`)
- `BridgeApp.swift`: entry point, tabs (Present, plus PC link when beta features are on), opening files
- `SettingsView.swift`: settings sheet (keep screen on, background, beta features, log)
- `Presenter.swift`, `PresenterView.swift`: presentation file, slide position, plugin connection (8792), the Present screen
- `Pptx.swift`, `PptxRenderer.swift`: reads .pptx notes, makes slide images
- `ExternalDisplay.swift`: external monitor screen
- `WatchLink.swift`: communication with the Apple Watch
- `PresenterKeys.swift`: Bluetooth presenter keys, iOS 27 external display registration
- `GotoSlide.swift`: go to slide number
- `Relay.swift`, `KeepAlive.swift`: USB relay (8790 · 8791), background keep-alive
- `PCLinkView.swift`: PC link tab (server mode · clicker mode)
- `Clicker.swift`, `ClickerView.swift`: clicker mode (USB 8793 · Bluetooth LE)

PPT Remote (`ios-bridge/Watch/`)
- `WatchApp.swift`: remote screen, iPhone link
- `Extras.swift`: Double Tap, wrist flick, presentation timer, settings

Other
- `clicker-mac/Sources/`: EvenPptClicker (Mac menu bar app)
- `clicker-windows/Program.cs`: EvenPptClicker (Windows notification area app)
- `apps-script/Code.gs`: web app for Google Slides
- `art/`: app icon sources (SVG) and the generation script
- `start.sh`: installs and builds if needed, then starts the PC server

---

<a id="korean"></a>

# G2 EvenPptNotes · 한국어

슬라이드의 **발표자 노트**를 Even Realities G2 안경에 띄워 주는 Even Hub 플러그인 **EvenPptNotes**와, 함께 쓰는 보조 앱 모음입니다.

| 구성 요소 | 폴더 | 하는 일 |
|---|---|---|
| **EvenPptNotes** (Even Hub 플러그인) | `plugin/` | 안경에 노트 표시, 링·터치패드 입력, 폰 조작 화면 |
| PC 서버 (베타) | `server/` | Mac PowerPoint의 현재 슬라이드·노트를 읽어 플러그인에 보내고, 넘김 명령을 PowerPoint에 전달 |
| **EvenPptBridge** (iPhone 앱) | `ios-bridge/Bridge/` | 발표 파일 열기 · 외장 모니터에 슬라이드 · 폰에 노트 · PC 연결(USB 중계 · 클리커 모드, 베타) |
| **PPT 리모컨** (Apple Watch 앱) | `ios-bridge/Watch/` | 손목에서 슬라이드·노트 넘기기, 발표 타이머 |
| **EvenPptClicker** (Mac · Windows, 베타) | `clicker-mac/`, `clicker-windows/` | 클리커 모드의 명령을 받아 PC·Mac에 키·마우스 입력 |
| Apps Script 웹 앱 | `apps-script/` | Google Slides 노트·슬라이드 이미지를 대신 읽어 옴 |

EvenPptNotes에는 모드가 세 가지 있습니다.

| 모드 | 설명 |
|---|---|
| **폰의 파일** (기본) | iPhone에 받아 둔 .pptx · .pdf를 바로 엽니다. PC도 인터넷도 필요 없습니다 |
| **PC 연결** (베타) | Mac의 PowerPoint와 Tailscale 또는 USB로 연동합니다 |
| **Google Slides** (베타) | Apps Script 웹 앱을 통해 Google Slides를 엽니다 |

베타 모드는 플러그인 설정(⚙︎)에서 **베타 기능 사용**을 켜야 모드 목록에 나옵니다.

- 안경 없이 **EvenPptBridge만으로도** 발표할 수 있습니다. 아래 "EvenPptBridge만으로 발표하기"를 보세요.
- **PC나 Mac과 연결하는 기능은 모두 베타**입니다(PowerPoint 연동, USB 연결, 클리커 모드). 맨 아래 "PC · Mac 연결 (베타)" 챕터에 따로 모아 두었습니다.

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

## EvenPptBridge만으로 발표하기 (안경 · 플러그인 없이)

EvenPptBridge가 .pptx를 직접 읽어서, Even G2나 EvenPptNotes 없이도 폰에서 노트를 보며 발표할 수 있습니다.

1. EvenPptBridge **발표** 화면 오른쪽 위의 **파일 열기**(폴더 아이콘)로 .pptx 또는 .pdf를 고릅니다. 파일 앱이나 공유 시트에서 파일을 길게 눌러 **EvenPptBridge로 열기**를 골라도 됩니다.
2. .pptx를 열면 슬라이드 제목과 노트가 바로 나오고, 앱이 슬라이드 그림을 만듭니다. 그림이 준비되면 폰 미리보기(지금 · 다음 슬라이드)와 외장 모니터에 쓰입니다.
3. **이전** · **다음**, Apple Watch, 블루투스 프레젠터로 넘깁니다. 폰 화면에는 지금 슬라이드의 노트 전체가 나옵니다(길면 스크롤).

- 숨긴 슬라이드는 빼고 보여 줍니다.
- 슬라이드 그림은 iOS에 내장된 Office 문서 미리보기로 그리므로 PowerPoint와 모양이 조금 다를 수 있습니다. 그림을 만들지 못하면 노트만 보여 줍니다(기록에 안내가 남습니다).
- 정확한 화면이 필요하면 **.pptx를 먼저 열고, 같은 발표의 .pdf를 이어서** 여세요. PDF가 슬라이드 화면을, .pptx가 노트를 맡습니다. PDF 쪽수가 .pptx의 전체 슬라이드 수 또는 숨김을 뺀 수와 같아야 하고, 다르면 다른 발표로 보고 .pptx 노트를 내려놓습니다. 반대로 .pptx를 새로 열면 이전 PDF는 내려놓습니다.
- .pdf만 열면 슬라이드 화면만 나옵니다. PDF 메모를 노트로 읽는 기능은 EvenPptNotes 쪽에만 있습니다.
- **노트** 위·아래 버튼은 안경 노트 페이지를 넘기는 버튼이라, EvenPptNotes가 연결돼 있고 지금 슬라이드의 노트가 2쪽 이상일 때만 나옵니다.
- 마지막에 연 파일과 위치를 기억해서, 앱을 다시 열면 그대로 시작합니다.
- 왼쪽 위 톱니바퀴를 누르면 **설정**이 열립니다. **화면 꺼지지 않음**을 켜면 발표 중 폰이 자동으로 잠기지 않습니다(외장 모니터가 연결돼 있으면 항상 켜짐). 설정에는 **백그라운드에서 계속 실행**, **베타 기능 사용**(PC 연결 탭 표시, "PC · Mac 연결 (베타)" 참고), **기록**도 있습니다.
- 나중에 Even 앱에서 EvenPptNotes를 열면 자동으로 연결되고, 그때부터는 EvenPptNotes가 위치의 기준이 됩니다.

## PDF 하나로 슬라이드 + 노트 (PDF 메모)

PDF에는 .pptx 같은 발표자 노트 칸이 없습니다. 대신 **각 페이지에 메모(주석·스티커 메모)를 달면** EvenPptNotes가 그 메모를 그 페이지의 안경 노트로 씁니다. 메모는 페이지 그림에 나오지 않으므로 모니터에는 슬라이드만 보입니다.

- 메모 다는 법: iPhone **파일** 앱에서 PDF 열기 → 마크업(펜 아이콘) → **+** → 텍스트/메모, 또는 Mac **미리보기**(도구 → 메모), Adobe Acrobat의 댓글(스티커 메모)
- 한 페이지에 메모가 여러 개면 위에서 아래 순서로 이어 붙입니다
- .pptx와 .pdf를 함께 열면 .pptx의 노트가 우선입니다

## 슬라이드 넘기는 방법

| 방법 | 동작 |
|---|---|
| **R1 링 / 안경 터치패드** | 탭: 다음 슬라이드 · 길게 누르기: 이전 슬라이드 · 위/아래 스와이프: 노트 페이지 넘기기 · 더블탭: 앱 종료 |
| **폰에 연결한 블루투스 프레젠터** (실험적) | 폰에서 Even 앱의 플러그인 화면을 열어 둔 상태에서 키를 받으면 넘깁니다. PageDown · → · ↓ · Space · Enter · N = 다음, PageUp · ← · ↑ · Backspace · P = 이전. 화면의 "폰에 연결한 프레젠터 테스트" 칸에 키가 찍히는지 확인하세요 |

- 더블탭은 Even Hub 심사 규칙(루트 화면 더블탭 = 종료 확인창) 때문에 종료에 쓰고, 이전 슬라이드는 길게 누르기로 넘깁니다.
- EvenPptBridge의 버튼, Apple Watch, EvenPptBridge가 받는 블루투스 프레젠터로도 넘길 수 있습니다(아래 각 절).

## 외장 모니터로 발표하기 (모니터엔 슬라이드만, 폰엔 버튼만)

iPhone을 USB-C·HDMI 어댑터로 모니터나 프로젝터에 연결하면 **EvenPptBridge** 앱이 모니터에 슬라이드만 전체화면으로 띄웁니다. 슬라이드는 모니터 해상도에 맞춰 선명하게 그려지고, 폰 화면에는 넘기기 버튼과 노트만 남습니다.

1. EvenPptBridge를 설치합니다(아래 "EvenPptBridge 설치" 참고, 0.2.0 이상).
2. Even 앱 EvenPptNotes에서 📂로 발표 .pptx와 .pdf를 엽니다.
3. EvenPptBridge를 열면 EvenPptNotes가 PDF를 자동으로 Bridge에 넘깁니다. Bridge의 **파일 열기**로 .pdf나 .pptx를 직접 열어도 됩니다(안경 없이 쓰는 방법은 위 "EvenPptBridge만으로 발표하기").
4. 모니터를 연결하고 **EvenPptBridge를 화면에 띄운 채** 발표합니다. 모니터가 연결돼 있는 동안에는 폰이 자동으로 잠기지 않습니다.
   - 폰: 이전 · 다음 · 노트 위·아래, 지금 슬라이드와 다음 슬라이드 미리보기
   - 안경: 탭·링·폰 버튼 어디서 넘겨도 모니터 슬라이드와 안경 노트가 같이 넘어갑니다.

- 위치의 기준은 EvenPptNotes입니다. Bridge 버튼은 EvenPptNotes에 명령을 보내고, EvenPptNotes가 숨긴 슬라이드를 건너뛰며 넘긴 결과를 모니터에 보냅니다.
- EvenPptNotes와 연결이 끊겨 있으면 Bridge가 슬라이드만 직접 넘기고, 다시 연결되면 EvenPptNotes가 그 위치로 따라옵니다.
- ⚠ 이때 Even 앱은 뒤에 있습니다. Even 앱이 뒤에 있는 동안 안경 노트가 계속 넘어가는지는 실제 iPhone에서 확인이 필요합니다.
- iOS 27부터는 앱이 **scene accessory**(`registerSceneAccessory(.externalNonInteractive…)`)를 등록해야 외장 모니터 화면을 받습니다. 등록하지 않으면 Info.plist에 선언해도 미러링만 됩니다. EvenPptBridge 0.3.0+는 등록합니다 (실제 iPhone + 4K 모니터 3840×2160 확인).
- 문제 확인용 기록은 앱의 Documents/bridge.log 에 남습니다 (`xcrun devicectl device copy from --domain-type appDataContainer --domain-identifier com.aikamisama.g2pptbridge --source Documents/bridge.log …`).
- ❗ 모니터에 폰 화면이 그대로 보이면(미러링) **EvenPptBridge가 앞에 있지 않은 것**입니다. iOS는 맨 앞에 있는 앱에게만 외장 모니터 전용 화면을 허락하고, 나머지 앱은 미러링합니다. Even 앱(EvenPptNotes)을 앞에 둔 채로는 슬라이드 전체화면이 나올 수 없습니다. Bridge 상단에 `모니터 1920×1080`처럼 해상도가 보이면 정상입니다.
- ⚠ **Even 앱은 플러그인이 다른 앱을 여는 것을 막습니다** (Even SDK에 앱 열기 기능이 없고, `pptbridge://` 링크도 웹뷰가 넘기지 않음 — 0.9.2에서 3가지 방법 모두 실패 확인). 그래서 EvenPptNotes 설정의 "파일을 열면 EvenPptBridge 앱 자동으로 띄우기"는 기본 꺼짐이고, 📺 EvenPptBridge 버튼은 막히면 안내만 보여 줍니다. EvenPptBridge로 넘어가려면:
  - 앱 전환: 화면 아래 가장자리에서 위로 밀어 EvenPptBridge 선택
  - 뒷면 탭: **단축어** 앱 → 새 단축어 → "앱 열기" → EvenPptBridge → 설정 → 손쉬운 사용 → 터치 → **뒷면 탭** → 이중 탭에 그 단축어 지정 → 폰 뒷면을 두 번 톡

## Apple Watch 리모컨 (R1 링 대신)

EvenPptBridge(0.3.0 이상)를 설치하면 Apple Watch 앱 **PPT 리모컨**이 함께 들어갑니다.

- **다음** (큰 초록 버튼) = 다음 슬라이드, **‹** = 이전 슬라이드 · 누를 때마다 손목에 진동
- **디지털 크라운** = 안경 노트 위·아래 (R1 링의 문지르기 대신)
- 맨 위: 슬라이드 번호와 노트 쪽수, 아래: 지금 노트 미리보기 · 점 색: 초록 = 안경 노트 연결, 노랑 = Bridge만 연결, 빨강 = iPhone 연결 없음
- 경로: 워치 → (WatchConnectivity) → iPhone EvenPptBridge → EvenPptNotes → 안경 노트·모니터. EvenPptNotes는 폰의 파일 모드여야 합니다.
- EvenPptNotes 없이 Bridge에서 직접 연 파일도 넘깁니다. 이때는 슬라이드만 넘어가고, .pptx를 열었다면 워치에 그 슬라이드 노트의 앞부분이 보입니다.
- EvenPptBridge가 클리커 모드(베타)로 PC·Mac에 연결돼 있으면 워치의 이전·다음은 PC·Mac으로 갑니다.

추가 기능 (옆으로 밀어 3쪽: 리모컨 · 타이머 · 설정)
- **더블 탭**: 엄지와 검지를 두 번 맞대면 다음 슬라이드 (Series 9 · Ultra 2 이상, watchOS 11+)
- **손목 튕기기**(설정에서 켜기): 손목을 빠르게 바깥으로 비틀면 다음, 안쪽이면 이전. 방향 반대로 설정 가능. 켜 두면 워치가 확장 실행 세션(최대 1시간)을 열어서, 손목을 비틀다 화면이 꺼져도 계속 감지하고 iPhone으로 보냅니다. 세션은 PPT 리모컨이 화면에 떠 있을 때 시작됩니다
  - ⚠️ watchOS 26부터는 시스템에도 같은 손목 튕기기 제스처가 있어서, 켜 둔 채로 비틀면 앱이 닫히고 **시계 화면으로 돌아갑니다**. 워치의 **설정 → 제스처 → 손목 튕기기**(또는 iPhone Watch 앱 → 제스처)를 끄세요.
- **발표 타이머**: 시간을 정하고 ▶. 리모컨 화면 위에 남은 시간(경고 시점부터 주황, 넘기면 빨강 +). 경고 시점(기본 5분 전) · 1분 전 · 시간 끝에 손목 진동 — 알림으로 예약해서 손목을 내려도 울립니다 (처음 시작할 때 알림 허용)
- **노트가 2쪽 이상**이면 위에 "노트 1/3"처럼 쪽수가 보이고, 디지털 크라운을 돌리면 다음·이전 쪽으로 넘어갑니다

설치·사용
1. iPhone의 **Watch** 앱 → 일반 → 사용 가능한 앱에서 **PPT 리모컨** 설치 (처음엔 워치의 설정 → 개인정보 보호 및 보안 → **개발자 모드** 켜기가 필요할 수 있음)
   - 개발자 모드 메뉴는 Xcode가 워치를 한 번 인식해야 나타납니다: iPhone을 USB로 Mac에 연결하고 워치 잠금을 푼 뒤 Xcode에서 ⇧⌘2(Devices and Simulators) → iPhone 아래에 워치가 나타나고 준비가 끝날 때까지 기다리기
2. 발표 중에는 EvenPptBridge를 폰 앞에 띄워 두고 워치에서 PPT 리모컨을 엽니다. Bridge가 뒤에 있어도 워치가 보낸 명령이 Bridge를 깨워 전달하도록 되어 있지만, 외장 모니터 화면은 Bridge가 앞에 있어야 나옵니다. 워치에 "iPhone의 EvenPptBridge를 열어 두세요"가 뜨면 폰에서 Bridge를 한 번 여세요.
3. 손목을 내려도 리모컨이 유지되게: 워치의 설정 → 일반 → **화면 깨우기 → 앱으로 돌아가기**에서 PPT 리모컨을 **1시간 후**로.

## 블루투스 프레젠터 (아이폰에 연결)

시중의 블루투스 프레젠터(리모컨)를 iPhone에 페어링해 두면 EvenPptBridge가 앞에 있을 때 그 버튼을 받습니다.
- PageDown · → · ↓ · Space · Enter · N = 다음, PageUp · ← · ↑ · P = 이전, B · . = 화면 가리기(클리커 모드에서만)
- 발표 탭: 모니터 슬라이드와 안경 노트를 넘깁니다 · 클리커 모드(베타)로 PC·Mac에 붙어 있으면: PC·Mac으로 보냅니다
- EvenPptNotes(Even 앱)가 앞에 있을 때는 플러그인이 같은 키를 받아 넘깁니다

## EvenPptBridge 설치 (한 번만, Xcode가 있는 Mac에서)

1. 프로젝트를 만들고 Xcode로 엽니다.
   ```bash
   cd ios-bridge && xcodegen generate && open PPTNotesBridge.xcodeproj
   ```
2. Xcode → Settings → Accounts에서 Apple ID로 로그인합니다.
3. **PPTNotesBridge**(iPhone)와 **PPTRemoteWatch**(워치) 두 타깃 모두 Signing & Capabilities에서 Team을 내 계정(Personal Team)으로 고릅니다. `project.yml`에 적힌 `DEVELOPMENT_TEAM`을 내 팀 ID로 바꾸고 `xcodegen generate`를 다시 해도 됩니다.
   - 번들 ID가 겹친다고 나오면 세 곳을 함께 바꾸세요: `project.yml`의 `com.aikamisama.g2pptbridge`와 `com.aikamisama.g2pptbridge.watchkitapp`, 그리고 `Watch/Info.plist`의 `WKCompanionAppBundleIdentifier`. 워치 앱 ID는 iPhone 앱 ID로 시작해야 합니다.
   - iOS 16 · watchOS 9 이상이 필요합니다.
4. iPhone을 USB로 연결하고, 상단에서 기기를 고른 뒤 ▶ 실행합니다. Apple Watch 앱도 함께 들어갑니다.
5. iPhone 설정에서 아래 두 가지를 켜고 허용합니다.
   - 개인정보 보호 및 보안 → **개발자 모드**
   - 일반 → VPN 및 기기 관리 → 내 개발자 앱 **신뢰**

> 무료 Apple 계정으로 설치하면 **7일마다** 위 4번을 다시 해야 합니다. 유료 개발자 계정이면 1년입니다.

## 화면에 맞게 조정하기

G2 폰트는 비례폭이라 줄바꿈 폭은 근사값입니다. 영문은 1칸, 한글은 2칸으로 셉니다.
- 기본값은 한 줄 58칸, 페이지당 8줄입니다. 공식 시뮬레이터에서 화면을 넘치지 않는 걸 확인했어요.
- 실제 안경에서 글자가 잘리거나 넘치면 폰 화면의 **설정**에서 줄이세요. URL에 `&cpl=54&lines=7`처럼 붙여도 됩니다. 값은 폰에 저장됩니다.

## Google Slides로 발표하기 (PC 없이 · 베타)

플러그인 설정에서 **베타 기능 사용**을 켠 뒤 **모드**에서 고릅니다.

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

## PC · Mac 연결 (베타)

PC나 Mac과 연결해서 쓰는 기능은 모두 **베타**입니다. 기본 방식인 "폰의 파일"은 PC 없이 동작합니다.

| 기능 | 무엇을 연결하나 | 컴퓨터에 필요한 것 |
|---|---|---|
| **PowerPoint 연동** (PC 연결 모드) | Mac PowerPoint의 지금 슬라이드 노트를 안경에 | `server/` 실행 (Mac 전용) · Tailscale 또는 USB |
| **USB로만 연결하기** | 위와 같지만 네트워크 없이 USB 케이블로 | `server/` 실행 · iPhone에 EvenPptBridge |
| **클리커 모드** | iPhone을 PC·Mac의 발표 리모컨 + 공중 마우스로 | EvenPptClicker (Mac · Windows) |

- EvenPptNotes에서 PC 연결 모드를 쓰려면 설정(⚙︎)에서 **베타 기능 사용**을 켜고 모드를 **PC 연결**로 바꿉니다. 서버가 띄운 QR로 열면 자동으로 PC 연결 모드가 됩니다.
- EvenPptBridge에서는 먼저 **설정(톱니바퀴) → 베타 기능 사용**을 켭니다. 그러면 **PC 연결** 탭이 나타나고, 그 안에 **서버 모드**(USB 중계)와 **클리커 모드**가 있습니다. 꺼져 있는 동안에는 탭이 보이지 않고, 중계 포트와 클리커의 USB·블루투스 연결도 열지 않습니다.

### Mac PowerPoint와 연동하기 (PC 연결 모드)

```
[Mac PowerPoint] ─AppleScript─ [server :8790] ══ Tailscale ══ [iPhone Even 앱 · 플러그인] ─BLE─ [G2]
```

```bash
./start.sh            # PowerPoint 연동
./start.sh --demo     # PowerPoint 없이 데모 슬라이드로 테스트
```

1. 터미널에 `Tailscale: http://100.x.x.x:8790/?token=...` 주소와 QR 코드가 나옵니다.
2. iPhone에서 Tailscale을 켜고, Even 앱의 개발자 모드에서 QR을 스캔합니다.
3. 안경에 현재 슬라이드 노트가 표시됩니다. 같은 주소를 폰이나 PC 브라우저로 열면 조작 화면과 안경 화면 미리보기도 볼 수 있습니다.

> 처음 실행하면 macOS가 "터미널이 Microsoft PowerPoint / System Events를 제어하려고 합니다"라고 묻습니다. **허용**을 눌러야 노트를 읽을 수 있어요.
> 나중에 바꾸려면 시스템 설정 → 개인정보 보호 및 보안 → 자동화에서 설정합니다.

- **Mac에 연결한 프레젠터**로 PowerPoint를 넘기면 0.4초 안에 안경 노트도 따라옵니다. 이 모드에서는 이 방법을 권합니다.
- 안경 · 링 · 폰에 연결한 프레젠터로 넘기면 플러그인이 서버에 명령을 보내 PowerPoint를 넘깁니다.
- 슬라이드쇼 중에는 쇼 화면을, 편집 화면에서는 선택된 슬라이드를 기준으로 동작합니다.
- 접속 토큰은 `server/.token`에 저장됩니다. 지우면 새로 만들어지고, 그러면 QR을 다시 스캔해야 합니다.

### USB로만 연결하기 (오프라인 노트북 · 네트워크 없음)

네트워크가 없는 노트북에서도, iPhone을 **USB 케이블로만** 연결해서 쓸 수 있습니다. 대신 폰에 보조 앱 **EvenPptBridge**를 설치해야 합니다(위 "EvenPptBridge 설치").

```
[노트북 서버] ─USB(usbmux)─▶ [iPhone: EvenPptBridge 127.0.0.1:8790] ◀─ [Even 플러그인] ─BLE─ [G2]
```

- 노트북 서버는 USB로 연결된 iPhone을 자동으로 찾아, EvenPptBridge(폰의 8791 포트)로 연결을 2개 미리 열어 둡니다.
- 플러그인은 저장된 서버 주소로 연결이 안 되면 `http://127.0.0.1:8790`(EvenPptBridge)을 자동으로 시도합니다. 설정의 **USB 보조 앱 주소 넣기** 버튼으로 직접 지정할 수도 있습니다.
- EvenPptBridge는 무음 오디오를 재생해서, Even 앱이 화면 앞에 있는 동안에도 멈추지 않습니다. 앱 설정의 **백그라운드에서 계속 실행**이 켜져 있어야 합니다.

#### 발표할 때 순서

1. iPhone에서 **EvenPptBridge**를 열고 **설정 → 베타 기능 사용**을 켠 뒤 **PC 연결** 탭 → **서버 모드**를 고릅니다. "중계 포트: 열림"이 보이면 됩니다.
2. iPhone을 노트북에 USB로 연결합니다. 처음 연결할 때는 폰에서 "이 컴퓨터 신뢰"를 누릅니다.
3. 노트북에서 서버를 실행합니다(`./start.sh`). 터미널에 `[usb] iPhone 연결됨`, `[usb] 보조 앱 연결됨`이 나오면 준비가 끝난 것입니다.
4. Even 앱에서 EvenPptNotes를 엽니다. 처음 한 번은 설정에서 **베타 기능 사용**을 켜고 모드를 **PC 연결**로 바꾼 뒤, 서버 주소 `http://127.0.0.1:8790`과 터미널에 표시된 토큰을 입력합니다.

#### 알아둘 점

- EvenPptBridge를 앱 전환기에서 위로 밀어 종료하면 중계도 멈춥니다.
- 다른 앱이 오디오를 독점하면 백그라운드 유지가 잠깐 끊길 수 있습니다. 끝나면 자동으로 다시 켜집니다. 통화가 그런 예입니다.
- Windows 노트북은 USB 연결 자체는 지원합니다(Apple Devices 앱 또는 iTunes의 드라이버 필요). 하지만 PowerPoint 연동은 아직 Mac 전용입니다.
- 개발용: iOS 시뮬레이터에 EvenPptBridge를 띄우고 `node server/index.mjs --demo --port 8792 --usb-sim`을 실행하면 USB 없이 전체 경로를 시험할 수 있습니다.

### HTTPS가 필요할 때

```bash
tailscale serve --bg 8790
```

이렇게 하면 `https://<mac이름>.<tailnet>.ts.net/?token=...`으로 열 수 있습니다. WebSocket도 자동으로 `wss://`를 씁니다.

### 패키지로 설치한 플러그인에서 PC 서버 쓰기

QR로 여는 대신 패키지(.ehpk)로 설치한 EvenPptNotes에서 PC 서버에 연결하는 방법입니다.

1. 설정(⚙︎)에서 **베타 기능 사용**을 켜고 모드를 **PC 연결**로 바꿉니다.
2. Mac 터미널의 `Tailscale: http://…:8790/?token=…` 줄을 보고 서버 주소와 토큰을 입력합니다. 토큰 칸에는 전체 주소를 붙여 넣어도 됩니다.
3. **저장하고 적용**을 누릅니다. 값은 폰에 저장됩니다.

- 패키지 앱은 `plugin/app.json`의 network `whitelist`에 있는 서버에만 접속할 수 있습니다.
  - 내 PC 서버 주소(Tailscale IP, `https://….ts.net`)는 `plugin/app.local.json`에 넣으세요(`app.local.example.json` 참고, 저장소에는 올라가지 않음). `npm run pack`이 whitelist에 합쳐 줍니다. 기본 서버 주소는 `plugin/.env.local`의 `VITE_FALLBACK_SERVER`.
  - 다른 Mac에서 서버를 실행한다면 그 Mac의 주소를 추가하고 다시 패키징하세요.

### 클리커 모드 (iPhone을 PC·Mac 리모컨 + 공중 마우스로)

EvenPptBridge → **PC 연결** 탭(**설정 → 베타 기능 사용** 필요) → **클리커 모드**. iPhone이 PC·Mac의 발표 리모컨이 됩니다. PowerPoint뿐 아니라 Keynote · Google Slides · PDF 뷰어 등 Page Up / Page Down 키로 넘기는 앱에서 됩니다.

- **이전 / 다음**: Page Up / Page Down 키를 보냅니다
- **공중 마우스**: 버튼을 누르고 있는 동안 폰을 좌우·위아래로 돌리면 커서가 움직입니다 (감도 슬라이더)
- **트랙패드**: 끌면 커서 이동, 탭하면 클릭 · **클릭** 버튼 · **화면 가리기**(B 키)
- Apple Watch의 이전·다음, 아이폰에 연결한 **블루투스 프레젠터**도 클리커 모드에서는 PC·Mac으로 갑니다
- **번호로 이동** (#): 슬라이드 번호를 넣으면 바로 이동합니다. 발표 탭에서는 모니터 슬라이드·안경 노트가(숨긴 슬라이드면 다음 보이는 슬라이드로), 클리커 모드에서는 PC에 번호 + Enter를 보내 PowerPoint·Keynote·Google Slides 발표가 그 슬라이드로 갑니다
- **노트 위 / 아래**: 지금 슬라이드의 안경 노트가 2쪽 이상이면 클리커 화면에도 노트 넘기기 버튼과 쪽수(예: 노트 1/3)가 나옵니다 (Apple Watch는 디지털 크라운)
- **발표 슬라이드·안경 노트도 같이 넘기기**(기본 켜짐): 클리커의 이전·다음이 PC와 함께 EvenPptBridge 발표 탭의 슬라이드·모니터·안경 노트도 넘깁니다

iPhone 앱은 USB 키보드·마우스나 블루투스 마우스가 될 수 없어서, **컴퓨터에 보조 앱 EvenPptClicker**를 실행해야 합니다. 이 앱이 명령을 받아 실제 키·마우스 입력을 만듭니다.

```
[iPhone EvenPptBridge 클리커 모드] ─USB(usbmux) 또는 블루투스 LE─▶ [EvenPptClicker] ─▶ 키·마우스 입력
```

USB와 블루투스가 둘 다 붙어 있으면 USB로만 보냅니다.

#### Mac
1. [Releases](https://github.com/wonhyukyun/g2-ppt-notes/releases)에서 `EvenPptClicker-mac-<버전>.zip`을 받습니다 (macOS 13 이상, Apple 실리콘 · Intel)
2. 압축을 풀어 **EvenPptClicker.app**을 응용 프로그램 폴더로 옮기고 실행 → 메뉴 막대에 커서 아이콘
3. 공증을 받지 않은 앱이라 처음에는 macOS가 막습니다. **시스템 설정 → 개인정보 보호 및 보안**에서 **그래도 열기**를 누르세요
4. 처음 한 번: 메뉴 막대 아이콘 → **손쉬운 사용 권한 열기** → EvenPptClicker 켜기. 블루투스 권한도 허용
5. USB 케이블을 꽂거나(처음엔 iPhone에서 "이 컴퓨터 신뢰"), 블루투스로 자동 연결
- 메뉴 막대에 "마지막 입력"은 바뀌는데 키가 안 눌리고 커서가 안 움직이면 **손쉬운 사용 권한이 없는 것**입니다. 권한 없이 만든 입력은 macOS가 조용히 버립니다. `tccutil reset Accessibility com.aikamisama.evenpptclicker` 후 앱을 다시 열면 권한 창이 뜹니다. 새 버전을 설치한 뒤에도 같은 방법으로 다시 허용하세요.
- 받은 명령은 `~/Library/Logs/EvenPptClicker.log`에 남습니다 (문제 확인용).
- 소스에서 빌드(`clicker-mac/`): `cd clicker-mac && xcodegen generate && xcodebuild -scheme EvenPptClicker -configuration Release -derivedDataPath build build` 후 `build/Build/Products/Release/EvenPptClicker.app`을 씁니다. 프로젝트는 개발자 인증서로 서명해서 다시 빌드해도 권한이 유지됩니다 (임시 서명이면 빌드할 때마다 권한이 풀림). `clicker-mac/project.yml`의 팀을 내 것으로 바꾸세요.

#### Windows
1. [Releases](https://github.com/wonhyukyun/g2-ppt-notes/releases)에서 `EvenPptClicker-windows-x64-<버전>.exe`를 받습니다 (약 78MB 파일 하나, .NET 설치 없이 실행)
2. Windows 10(2004) 이상에서 실행 → 작업 표시줄 알림 영역에 아이콘 (우클릭 = 상태·종료). 코드 서명이 없어 SmartScreen 경고가 나오면 **추가 정보 → 실행**을 누르세요
3. USB: **Apple Devices** 앱(또는 iTunes)이 설치돼 있어야 iPhone을 인식합니다
4. 블루투스: PC에 블루투스 LE가 있어야 합니다. iOS는 앱이 뒤에 있으면 Windows에 광고가 보이지 않을 수 있어서, 처음 연결할 때는 EvenPptBridge를 앞에 띄워 두세요
- ⚠ Windows 앱은 Mac에서 빌드만 확인했고 실제 Windows에서는 아직 시험하지 않았습니다
- 소스에서 빌드(`clicker-windows/`, .NET 8 SDK): `cd clicker-windows && dotnet publish -c Release` → `bin/Release/net8.0-windows10.0.19041.0/win-x64/publish/EvenPptClicker.exe`

## 개발

```bash
cd plugin
npm test                 # 줄바꿈/페이지 나누기 · .pptx 읽기 · PDF 메모 테스트
npm run build            # plugin/dist 생성 (서버가 이 폴더를 서빙)
npm run simulate         # 공식 Even Hub 시뮬레이터로 열기 (PC 서버가 켜져 있어야 함)
npm run pack             # .ehpk 패키지 생성 (app.local.json의 내 주소 포함)
npm run pack:public      # 공개 배포용 ppt-notes-public.ehpk 생성 (app.local.json · .env.local 제외)
```

앱 아이콘은 `art/icon.svg`(iPhone · Watch)와 `art/icon-mac.svg`(Mac · Windows)가 원본입니다. 고친 뒤 `art/build-icons.sh`를 실행하면 각 앱의 PNG · ICO가 다시 만들어집니다(macOS, Xcode 명령줄 도구와 python3 필요).

디버그 빌드의 EvenPptBridge는 실행 인자 `-openFile <경로>`로 시작하자마자 파일을 엽니다(상대 경로는 앱의 Documents 기준).

## 패키지로 설치하기 (Even Hub)

```bash
cd plugin && npx evenhub login
```
```bash
cd plugin && npm run pack && npx evenhub create ppt-notes.ehpk --name "EvenPptNotes" --tagline "PPT 노트를 안경에" --icon icon.png
```

모두에게 공개할 때는 `npm run pack:public`으로 만든 패키지를 올리세요(`app.local.json` · `.env.local`의 주소가 빌드에 남아 있으면 멈춥니다).

```bash
cd plugin && npm run pack:public && npx evenhub upload ppt-notes-public.ehpk -m "<변경 내용>"
```

`npx evenhub promote <버전> --to beta`로 베타 채널에 올리고, 공개는 Even Hub 포털(https://hub.evenrealities.com → 앱 → Builds)에서 신청합니다.

패키지로 설치한 플러그인은 기본인 "폰의 파일" 모드로 시작합니다. PC 서버에 연결하려면 "PC · Mac 연결 (베타)"의 "패키지로 설치한 플러그인에서 PC 서버 쓰기"를 보세요.

## 파일 구성

PC 서버 (`server/`)
- `index.mjs`: HTTP + WebSocket 서버, 토큰 인증, PowerPoint 감시, QR 출력
- `powerpoint.mjs`: PowerPoint for Mac AppleScript (현재 슬라이드, 노트, 이동)
- `usbmux.mjs`: USB로 연결된 iPhone의 EvenPptBridge로 연결 열기
- `demo.mjs`: 데모 슬라이드

EvenPptNotes 플러그인 (`plugin/src/`)
- `main.ts`: 모드 · 상태 관리, 폰 화면, 키보드(프레젠터) 입력
- `glasses.ts`: Even Hub SDK 화면 구성과 입력 처리
- `paginate.ts`: 안경 화면용 줄바꿈과 페이지 나누기
- `connection.ts`: PC 서버 연결, 자동 재연결과 하트비트
- `pptx.ts`: .pptx에서 슬라이드 순서 · 제목 · 숨김 · 노트 읽기
- `pdf.ts`, `pdfnotes.ts`: PDF 슬라이드 그리기, PDF 메모를 노트로 읽기
- `google.ts`: Apps Script 웹 앱 호출 (Google Slides 모드)
- `monitor.ts`: 같은 폰의 EvenPptBridge(127.0.0.1:8792)와 연결
- `store.ts`: 연 파일을 폰에 저장 (IndexedDB)

EvenPptBridge (`ios-bridge/Bridge/`)
- `BridgeApp.swift`: 진입점, 탭 구성(발표, 베타 기능을 켜면 PC 연결 추가), 파일 열기
- `SettingsView.swift`: 설정 시트(화면 꺼지지 않음 · 백그라운드 · 베타 기능 · 기록)
- `Presenter.swift`, `PresenterView.swift`: 발표 파일 · 슬라이드 위치 · 플러그인 연결(8792), 발표 화면
- `Pptx.swift`, `PptxRenderer.swift`: .pptx 노트 읽기, 슬라이드 그림 만들기
- `ExternalDisplay.swift`: 외장 모니터 화면
- `WatchLink.swift`: Apple Watch와 주고받기
- `PresenterKeys.swift`: 블루투스 프레젠터 키, iOS 27 외장 모니터 등록
- `GotoSlide.swift`: 번호로 이동
- `Relay.swift`, `KeepAlive.swift`: USB 중계(8790 · 8791), 백그라운드 유지
- `PCLinkView.swift`: PC 연결 탭(서버 모드 · 클리커 모드)
- `Clicker.swift`, `ClickerView.swift`: 클리커 모드(USB 8793 · 블루투스 LE)

PPT 리모컨 (`ios-bridge/Watch/`)
- `WatchApp.swift`: 리모컨 화면, iPhone 연결
- `Extras.swift`: 더블 탭, 손목 튕기기, 발표 타이머, 설정

그 밖에
- `clicker-mac/Sources/`: EvenPptClicker (Mac 메뉴 막대 앱)
- `clicker-windows/Program.cs`: EvenPptClicker (Windows 알림 영역 앱)
- `apps-script/Code.gs`: Google Slides용 웹 앱
- `art/`: 앱 아이콘 원본(SVG)과 생성 스크립트
- `start.sh`: 필요하면 설치 · 빌드한 뒤 PC 서버 실행

---

<a id="japanese"></a>

# G2 EvenPptNotes · 日本語

スライドの**発表者ノート**を Even Realities G2 メガネに表示する Even Hub プラグイン **EvenPptNotes** と、一緒に使う補助アプリをまとめたリポジトリです。

| 構成要素 | フォルダ | 役割 |
|---|---|---|
| **EvenPptNotes** (Even Hub プラグイン) | `plugin/` | メガネにノートを表示、リング・タッチパッド入力、スマホの操作画面 |
| PC サーバー (ベータ) | `server/` | Mac の PowerPoint から現在のスライドとノートを読んでプラグインに送り、スライド送りの命令を PowerPoint に伝える |
| **EvenPptBridge** (iPhone アプリ) | `ios-bridge/Bridge/` | 発表ファイルを開く · 外部モニターにスライド · スマホにノート · PC 接続 (USB 中継とクリッカーモード、ベータ) |
| **PPTリモコン** (Apple Watch アプリ) | `ios-bridge/Watch/` | 手首からスライドとノートを送る、発表タイマー |
| **EvenPptClicker** (Mac · Windows、ベータ) | `clicker-mac/`, `clicker-windows/` | クリッカーモードの命令を受けて PC・Mac にキー・マウス入力を行う |
| Apps Script ウェブアプリ | `apps-script/` | Google スライドのノートとスライド画像を代わりに読み込む |

EvenPptNotes には 3 つのモードがあります。

| モード | 説明 |
|---|---|
| **スマホのファイル** (폰의 파일、既定) | iPhone に保存した .pptx · .pdf をそのまま開きます。PC もインターネットも不要です |
| **PC 接続** (PC 연결、ベータ) | Mac の PowerPoint と Tailscale または USB で連携します |
| **Google Slides** (ベータ) | Apps Script ウェブアプリ経由で Google スライドを開きます |

ベータのモードは、プラグインの設定 (⚙︎) で **ベータ機能を使う** (베타 기능 사용) をオンにするとモード一覧に表示されます。

- メガネなしで **EvenPptBridge だけでも** 発表できます。下の「EvenPptBridge だけで発表する」を見てください。
- **PC や Mac と接続する機能はすべてベータ**です (PowerPoint 連携、USB 接続、クリッカーモード)。後ろのほうの「PC · Mac 接続 (ベータ)」の章にまとめてあります。

> EvenPptNotes のスマホ画面は韓国語のみです。この文書では各ラベルを日本語で書き、画面に出る韓国語のラベルをかっこ内に示します。EvenPptBridge、PPTリモコン、EvenPptClicker は日本語・英語・韓国語に対応しています。

## スマホに保存したファイルでそのまま発表する (いちばん簡単、インターネット不要)

リンクも設定も使わず、iPhone に保存したファイルをアプリで直接開きます。

1. 発表ファイルを iPhone の**ファイル**アプリに保存します。Google ドライブアプリの「コピーを送信」、メール添付の保存、AirDrop など、方法は問いません。
   - **.pptx**: 発表者ノートを担当します。
   - **.pdf**: 発表画面 (スライド画像) を担当します。Google スライドは「ダウンロード → PDF」、PowerPoint は「PDF としてエクスポート」で作ります。
2. EvenPptNotes 右上の **📂** をタップしてファイルを選びます。2 つのファイルを一緒に選んでもかまいません。アプリは自動的に「スマホのファイル」モードに切り替わります。
3. メガネにノートが表示されます。.pdf も開いた場合は **▶ 発表開始** (▶ 발표 시작) でスマホ画面にスライドを表示し、ミラーリングしてください。

- 開いたファイルはスマホに保存され、次にアプリを開くとそのファイルで始まります。別の発表ファイルを開くと、名前の違う以前のファイルは整理されます。
- 非表示スライドは飛ばします。PDF が非表示スライドを除いて作られていてもページ番号を合わせます。枚数が合わない場合は記録に警告が残ります。
- 数十 MB の .pptx でも、ノートに必要な部分だけを読むのですぐに開きます。60 MB・120 枚のファイルで 0.3 秒でした。
- 📂 のファイル選択画面に **Google ドライブが出ない**場合: iPhone の**ファイルアプリ → ブラウズ → 右上の ⋯ → 編集**で Google ドライブをオンにしてください (Google ドライブアプリのインストールが必要)。難しい場合は、下の Google Slides モードの **📁 Drive から選ぶ** (📁 Drive에서 고르기) を使ってください。

## EvenPptBridge だけで発表する (メガネ · プラグインなし)

EvenPptBridge が .pptx を直接読むので、Even G2 や EvenPptNotes がなくても、スマホでノートを見ながら発表できます。

1. EvenPptBridge の**発表**画面で、右上の **ファイルを開く** (フォルダのアイコン) をタップし、.pptx または .pdf を選びます。ファイルアプリや共有シートでファイルを長押しして **EvenPptBridge で開く**を選んでもかまいません。
2. .pptx を開くとスライドのタイトルとノートがすぐに表示され、アプリがスライド画像を作り始めます。画像ができると、スマホのプレビュー (現在 · 次のスライド) と外部モニターに使われます。
3. **前へ** · **次へ**、Apple Watch、Bluetooth プレゼンターで送ります。スマホ画面には現在のスライドのノート全体が表示されます (長い場合はスクロール)。

- 非表示スライドは除いて表示します。
- スライド画像は iOS 内蔵の Office 文書プレビューで描くため、PowerPoint と見た目が少し違うことがあります。画像を作れなかった場合はノートだけを表示します (記録に案内が残ります)。
- 正確な画面が必要な場合は、**先に .pptx を開き、続けて同じ発表の .pdf** を開いてください。PDF がスライド画面を、.pptx がノートを担当します。PDF のページ数は、.pptx の全スライド数か、非表示を除いた数のどちらかと同じでなければなりません。違う場合は別の発表とみなして .pptx のノートを外します。逆に、新しく .pptx を開くと以前の PDF は外します。
- .pdf だけを開いた場合はスライド画面だけが表示されます。PDF の注釈をノートとして読む機能は EvenPptNotes 側にしかありません。
- **ノート**の上・下ボタンはメガネのノートのページを送るボタンなので、EvenPptNotes が接続されていて、現在のスライドのノートが 2 ページ以上あるときだけ表示されます。
- 最後に開いたファイルと位置を覚えていて、アプリを開き直すとそこから始まります。
- 左上の歯車をタップすると**設定**が開きます。**画面をオフにしない**をオンにすると、発表中にスマホが自動ロックされません (外部モニターの接続中は常にオン)。設定には**バックグラウンドで実行し続ける**、**ベータ機能を使う** (PC 接続タブを表示、「PC · Mac 接続 (ベータ)」を参照)、**記録**もあります。
- あとで Even アプリで EvenPptNotes を開くと自動的に接続され、それ以降は EvenPptNotes が位置の基準になります。

## PDF ひとつでスライド + ノート (PDF の注釈)

PDF には .pptx のような発表者ノートの欄がありません。代わりに**各ページに注釈 (メモ・付箋) を付けると**、EvenPptNotes がその注釈をそのページのメガネ用ノートとして使います。注釈はページの画像には出ないので、モニターにはスライドだけが映ります。

- 注釈の付け方: iPhone の**ファイル**アプリで PDF を開く → マークアップ (ペンのアイコン) → **+** → テキスト/メモ、または Mac の**プレビュー** (ツール → 注釈 → メモ)、Adobe Acrobat のコメント (付箋)
- 1 ページに注釈が複数ある場合は、上から下の順につなげます
- .pptx と .pdf を一緒に開いた場合は .pptx のノートが優先です

## スライドの送り方

| 方法 | 動作 |
|---|---|
| **R1 リング / メガネのタッチパッド** | タップ: 次のスライド · 長押し: 前のスライド · 上/下スワイプ: ノートのページ送り · ダブルタップ: アプリ終了 |
| **スマホに接続した Bluetooth プレゼンター** (実験的) | Even アプリでプラグイン画面を開いている間に動作します。PageDown · → · ↓ · Space · Enter · N = 次へ、PageUp · ← · ↑ · Backspace · P = 前へ。画面の「プレゼンターのテスト」(폰에 연결한 프레젠터 테스트) の欄にキーが表示されるか確認してください |

- ダブルタップは Even Hub の審査ルール (ルート画面のダブルタップ = 終了確認) のため終了に使い、前のスライドは長押しで送ります。
- EvenPptBridge のボタン、Apple Watch、EvenPptBridge が受ける Bluetooth プレゼンターでも送れます (下の各節)。

## 外部モニターで発表する (モニターにはスライドだけ、スマホにはボタンだけ)

iPhone を USB-C・HDMI アダプターでモニターやプロジェクターにつなぐと、**EvenPptBridge** がモニターにスライドだけを全画面で表示します。スライドはモニターの解像度に合わせて鮮明に描かれ、スマホ画面にはボタンとノートだけが残ります。

1. EvenPptBridge をインストールします (下の「EvenPptBridge のインストール」参照、0.2.0 以降)。
2. Even アプリの EvenPptNotes で、📂 から発表の .pptx と .pdf を開きます。
3. EvenPptBridge を開くと、EvenPptNotes が PDF を自動的に Bridge に渡します。Bridge の **ファイルを開く**で .pdf や .pptx を直接開くこともできます (メガネなしで使う方法は上の「EvenPptBridge だけで発表する」)。
4. モニターを接続し、**EvenPptBridge を画面に表示したまま**発表します。モニターの接続中はスマホが自動ロックされません。
   - スマホ: 前へ · 次へ · ノートの上・下、現在と次のスライドのプレビュー
   - メガネ: タップ・リング・スマホのボタンのどれで送っても、モニターのスライドとメガネのノートが一緒に進みます。

- 位置の基準は EvenPptNotes です。Bridge のボタンは EvenPptNotes に命令を送り、EvenPptNotes が非表示スライドを飛ばして送った結果をモニターに送ります。
- EvenPptNotes との接続が切れている間は Bridge がスライドだけを直接送り、再接続すると EvenPptNotes がその位置に追従します。
- ⚠ このとき Even アプリは背面にあります。Even アプリが背面にある間もメガネのノートが進み続けるかは、実機の iPhone での確認が必要です。
- iOS 27 からは、アプリが **scene accessory** (`registerSceneAccessory(.externalNonInteractive…)`) を登録しないと外部モニター用の画面を受け取れません。登録しないと、Info.plist に宣言してもミラーリングになるだけです。EvenPptBridge 0.3.0 以降は登録します (実機の iPhone と 4K モニター 3840×2160 で確認)。
- 問題確認用の記録はアプリの Documents/bridge.log に残ります (`xcrun devicectl device copy from --domain-type appDataContainer --domain-identifier com.aikamisama.g2pptbridge --source Documents/bridge.log …`)。
- ❗ モニターにスマホ画面がそのまま映る (ミラーリング) 場合は、**EvenPptBridge が前面にありません**。iOS は最前面のアプリにだけ外部モニター専用の画面を許可し、それ以外はミラーリングします。Even アプリ (EvenPptNotes) を前面にしたままではスライドの全画面表示はできません。Bridge の上部に `モニター 1920×1080` のように解像度が出ていれば正常です。
- ⚠ **Even アプリはプラグインがほかのアプリを開くことをブロックします** (Even SDK にアプリを開く機能がなく、`pptbridge://` リンクもウェブビューが渡さない。0.9.2 で 3 つの方法すべての失敗を確認)。そのため EvenPptNotes の設定の「ファイルを開いたら EvenPptBridge を自動で起動」(파일을 열면 EvenPptBridge 앱 자동으로 띄우기) は既定でオフで、📺 EvenPptBridge ボタンはブロックされると案内だけを表示します。EvenPptBridge に切り替えるには:
  - アプリスイッチャー: 画面下端から上にスワイプして EvenPptBridge を選ぶ
  - 背面タップ: **ショートカット**アプリ → 新規ショートカット →「アプリを開く」→ EvenPptBridge。設定 → アクセシビリティ → タッチ → **背面タップ** → ダブルタップにそのショートカットを割り当て → スマホの背面を 2 回たたく

## Apple Watch リモコン (R1 リングの代わり)

EvenPptBridge (0.3.0 以降) をインストールすると、Apple Watch アプリ **PPTリモコン**も一緒に入ります。

- **次へ** (大きな緑のボタン) = 次のスライド、**‹** = 前のスライド · 押すたびに手首に振動
- **デジタルクラウン** = メガネのノートを上・下へ (R1 リングをこする操作の代わり)
- 上: スライド番号とノートのページ数、下: 現在のノートのプレビュー · 点の色: 緑 = メガネのノートと接続、黄 = Bridge のみ接続、赤 = iPhone と未接続
- 経路: Watch → (WatchConnectivity) → iPhone の EvenPptBridge → EvenPptNotes → メガネのノート・モニター。EvenPptNotes は「スマホのファイル」モードである必要があります。
- EvenPptNotes なしで Bridge から直接開いたファイルも送れます。この場合はスライドだけが進み、.pptx を開いていれば Watch にそのスライドのノートの冒頭が表示されます。
- EvenPptBridge がクリッカーモード (ベータ) で PC・Mac に接続している間は、Watch の前へ・次へは PC・Mac に送られます。

追加機能 (横にスワイプして 3 ページ: リモコン · タイマー · 設定)
- **ダブルタップ**: 親指と人差し指を 2 回合わせると次のスライド (Series 9 · Ultra 2 以降、watchOS 11+)
- **手首フリック** (設定でオン): 手首をすばやく外側にひねると次へ、内側で前へ。方向は逆にできます。オンにしておくと Watch が拡張ランタイムセッション (最大 1 時間) を開くので、ひねって画面が消えても検出と iPhone への送信を続けます。セッションは PPTリモコンが画面に出ているときに始まります
  - ⚠️ watchOS 26 からはシステムにも同じ手首フリックのジェスチャがあり、オンのままひねるとアプリが閉じて**文字盤に戻ります**。Watch の**設定 → ジェスチャ → 手首フリック** (または iPhone の Watch アプリ → ジェスチャ) をオフにしてください。
- **発表タイマー**: 時間を決めて ▶。リモコン画面の上に残り時間が出ます (警告時点からオレンジ、超過すると赤で +)。警告時点 (既定は 5 分前) · 1 分前 · 終了時に手首が振動します。通知として予約するので、手首を下ろしていても鳴ります (初回は通知を許可)
- **ノートが 2 ページ以上**あると上に「1/3」のようにページ数が出て、デジタルクラウンを回すと次・前のページに進みます

インストールと使い方
1. iPhone の **Watch** アプリ → 一般 → 利用可能な App で **PPTリモコン**をインストール (初回は Watch の設定 → プライバシーとセキュリティ → **デベロッパモード**をオンにする必要がある場合があります)
   - デベロッパモードのメニューは、Xcode が Watch を一度認識すると表示されます: iPhone を USB で Mac につなぎ、Watch のロックを解除してから、Xcode で ⇧⌘2 (Devices and Simulators) を開き、iPhone の下に Watch が表示されて準備が終わるまで待ちます
2. 発表中は EvenPptBridge をスマホの前面に出しておき、Watch で PPTリモコンを開きます。Bridge が背面にあっても、Watch からの命令が Bridge を起こして届くように作ってありますが、外部モニターの画面は Bridge が前面にあるときだけ表示されます。Watch に「iPhone の EvenPptBridge を開いておいてください」と出たら、スマホで Bridge を一度開いてください。
3. 手首を下ろしてもリモコンを表示したままにする: Watch の設定 → 一般 → **画面をスリープ解除 → App に戻る**で PPTリモコンを **1 時間後**に。

## Bluetooth プレゼンター (iPhone に接続)

市販の Bluetooth プレゼンター (リモコン) を iPhone にペアリングしておくと、EvenPptBridge が前面にあるときにそのボタンを受け取ります。
- PageDown · → · ↓ · Space · Enter · N = 次へ、PageUp · ← · ↑ · P = 前へ、B · . = 画面を隠す (クリッカーモードのみ)
- 発表タブ: モニターのスライドとメガネのノートを送ります · クリッカーモード (ベータ) で PC・Mac に接続している場合: PC・Mac に送ります
- EvenPptNotes (Even アプリ) が前面にあるときは、プラグインが同じキーを受けて送ります

## EvenPptBridge のインストール (一度だけ、Xcode のある Mac で)

1. プロジェクトを生成して Xcode で開きます。
   ```bash
   cd ios-bridge && xcodegen generate && open PPTNotesBridge.xcodeproj
   ```
2. Xcode → Settings → Accounts で Apple ID にサインインします。
3. **PPTNotesBridge** (iPhone) と **PPTRemoteWatch** (Watch) の両方のターゲットで、Signing & Capabilities の Team を自分のアカウント (Personal Team) にします。`project.yml` の `DEVELOPMENT_TEAM` を自分のチーム ID に書き換えて `xcodegen generate` をやり直してもかまいません。
   - バンドル ID が重複していると言われたら、3 か所を一緒に変えてください: `project.yml` の `com.aikamisama.g2pptbridge` と `com.aikamisama.g2pptbridge.watchkitapp`、そして `Watch/Info.plist` の `WKCompanionAppBundleIdentifier`。Watch アプリの ID は iPhone アプリの ID で始まる必要があります。
   - iOS 16 · watchOS 9 以降が必要です。
4. iPhone を USB でつなぎ、上部でデバイスを選んで ▶ 実行します。Apple Watch アプリも一緒に入ります。
5. iPhone の設定で次の 2 つをオンにして許可します。
   - プライバシーとセキュリティ → **デベロッパモード**
   - 一般 → VPN とデバイス管理 → 自分のデベロッパ App を**信頼**

> 無料の Apple アカウントでインストールした場合は、**7 日ごと**に上の 4 をやり直す必要があります。有料のデベロッパアカウントなら 1 年です。

## 画面に合わせて調整する

G2 のフォントはプロポーショナルなので、改行幅は近似値です。英字は 1 マス、ハングルや漢字・かなは 2 マスとして数えます。
- 既定値は 1 行 58 マス、1 ページ 8 行です。公式シミュレーターで画面からはみ出さないことを確認しています。
- 実際のメガネで文字が切れたりはみ出したりする場合は、スマホ画面の**設定**で値を小さくしてください。URL に `&cpl=54&lines=7` のように付けることもできます。値はスマホに保存されます。

## Google スライドで発表する (PC なし · ベータ)

プラグインの設定で **ベータ機能を使う** (베타 기능 사용) をオンにしてから、**モード** (모드) で選びます。

| モード | いつ | 送り方 |
|---|---|---|
| **Google Slides · ノートのみ** (A) | 別の PC で Google スライドを使って発表するとき | メガネ (リング・タッチパッド) でノートを送り、発表画面は PC で別に送ります。メガネの上部にスライドのタイトルが出るので、ずれてもすぐに気づけます |
| **Google Slides · 発表画面** (B) | スマホ 1 台で発表するとき | 「▶ 発表開始」をタップするとスマホ画面いっぱいにスライドが出ます。スマホ画面を AirPlay や HDMI アダプターでミラーリングしてください。リング、タッチパッド、プレゼンター、画面タップ (左 30% は前へ、残りは次へ) で送ると、スライドとノートが一緒に進みます |

- 非表示にしたスライドは飛ばします。
- 発表の途中でノートを直した場合は **ノートを再読み込み** (노트 다시 불러오기) をタップしてください。見ていたスライドはそのままです。
- B モードはスライドを画像として表示します。アニメーション、画面切り替え効果、動画は再生されません。
- スマホがインターネットに接続されている必要があります。

### Apps Script の設定 (一度だけ)

Even アプリの中では Google ログインがブロックされているため、自分のアカウントで「自分として実行」される小さなウェブアプリがノートを代わりに読み込みます。

1. [script.google.com](https://script.google.com) で**新しいプロジェクト**を作り、`apps-script/Code.gs` の内容を貼り付けます。
2. プロジェクトの設定 (⚙︎) で **「appsscript.json マニフェスト ファイルをエディタで表示する」**をオンにし、`apps-script/appsscript.json` の内容を貼り付けます。
3. 同じ画面の**スクリプト プロパティ**に `KEY` = 誰にも推測できない長い文字列を追加します。
4. **デプロイ → 新しいデプロイ → ウェブアプリ**を選びます。実行ユーザーは「自分」、アクセスできるユーザーは「全員」にしてデプロイし、権限を許可します。
5. プラグインの設定に次の 3 つを入力し、**保存して適用** (저장하고 적용) をタップします。
   - ウェブアプリの URL (`…/exec`)
   - KEY
   - プレゼンテーション: リンクを貼り付ける代わりに **📁 Drive から選ぶ** (📁 Drive에서 고르기) をタップすると、自分のドライブの Google スライド · .pptx の一覧 (新しい順、名前で検索可) から直接選べます。
   - その後は、画面の **📁 Drive** ボタンでいつでも別の発表に切り替えられます。
   - Code.gs を直したあとは、**デプロイ → デプロイを管理 → ✏️ → バージョン: 新バージョン → デプロイ**でデプロイし直すと反映されます (ウェブアプリの URL はそのまま)。

> ウェブアプリのアドレスを知っている人でも、KEY がなければ何も読めません。KEY が漏れた場合はスクリプト プロパティで変更してください。

## PC · Mac 接続 (ベータ)

PC や Mac と接続して使う機能はすべて**ベータ**です。既定の「スマホのファイル」方式は PC なしで動きます。

| 機能 | 何を接続するか | コンピューター側に必要なもの |
|---|---|---|
| **PowerPoint 連携** (PC 接続モード) | Mac の PowerPoint の現在のスライドのノートをメガネに | `server/` の実行 (Mac のみ) · Tailscale または USB |
| **USB だけで接続** | 上と同じ内容を、ネットワークなしで USB ケーブルで | `server/` の実行 · iPhone に EvenPptBridge |
| **クリッカーモード** | iPhone を PC・Mac の発表リモコン + エアマウスに | EvenPptClicker (Mac · Windows) |

- EvenPptNotes で PC 接続モードを使うには、設定 (⚙︎) で **ベータ機能を使う** (베타 기능 사용) をオンにし、モードを **PC 接続** (PC 연결) にします。サーバーが表示した QR コードから開くと、自動的に PC 接続モードになります。
- EvenPptBridge では、まず**設定 (歯車) → ベータ機能を使う**をオンにします。すると **PC 接続**タブが現れ、その中に**サーバーモード** (USB 中継) と**クリッカーモード**があります。オフの間はタブが表示されず、中継ポートもクリッカーの USB・Bluetooth 接続も開きません。

### Mac の PowerPoint と連携する (PC 接続モード)

```
[Mac PowerPoint] ─AppleScript─ [server :8790] ══ Tailscale ══ [iPhone Even アプリ · プラグイン] ─BLE─ [G2]
```

```bash
./start.sh            # PowerPoint と連携
./start.sh --demo     # PowerPoint なしでデモスライドを使ってテスト
```

1. ターミナルに `Tailscale: http://100.x.x.x:8790/?token=...` というアドレスと QR コードが出ます。
2. iPhone で Tailscale をオンにし、Even アプリの開発者モードで QR コードをスキャンします。
3. メガネに現在のスライドのノートが表示されます。同じアドレスをスマホや PC のブラウザで開くと、操作画面とメガネ画面のプレビューも見られます。

> 初回実行時に、macOS が「ターミナルが Microsoft PowerPoint / System Events を制御しようとしています」と確認します。**許可**を押さないとノートを読めません。
> あとで変更するには、システム設定 → プライバシーとセキュリティ → オートメーションで設定します。

- **Mac に接続したプレゼンター**で PowerPoint を送ると、0.4 秒以内にメガネのノートも追従します。このモードではこの方法をおすすめします。
- メガネ · リング · スマホに接続したプレゼンターで送ると、プラグインがサーバーに命令を送り、PowerPoint を送ります。
- スライドショー中はショーの画面を、編集画面では選択中のスライドを基準に動作します。
- アクセストークンは `server/.token` に保存されます。削除すると新しく作られ、QR コードをスキャンし直す必要があります。

### USB だけで接続する (オフラインのノート PC · ネットワークなし)

ネットワークのないノート PC でも、iPhone を **USB ケーブルだけ**でつないで使えます。その代わり、スマホに補助アプリ **EvenPptBridge** をインストールする必要があります (上の「EvenPptBridge のインストール」)。

```
[ノート PC のサーバー] ─USB(usbmux)─▶ [iPhone: EvenPptBridge 127.0.0.1:8790] ◀─ [Even プラグイン] ─BLE─ [G2]
```

- ノート PC のサーバーは USB でつながった iPhone を自動的に見つけ、EvenPptBridge (スマホの 8791 番ポート) への接続を 2 本あらかじめ開いておきます。
- プラグインは、保存されたサーバーアドレスに接続できない場合、`http://127.0.0.1:8790` (EvenPptBridge) を自動的に試します。設定の **USB 補助アプリのアドレスを入れる** (USB 보조 앱 주소 넣기) ボタンで直接指定することもできます。
- EvenPptBridge は無音のオーディオを再生するので、Even アプリが前面にある間も停止しません。アプリの設定の**バックグラウンドで実行し続ける**がオンになっている必要があります。

#### 発表するときの手順

1. iPhone で **EvenPptBridge** を開き、**設定 → ベータ機能を使う**をオンにしてから、**PC 接続**タブ → **サーバーモード**を選びます。「中継ポート: 開いています」と出れば準備完了です。
2. iPhone をノート PC に USB でつなぎます。初めて接続するときは、スマホで「このコンピュータを信頼」をタップします。
3. ノート PC でサーバーを起動します (`./start.sh`)。ターミナルに `[usb] iPhone 연결됨`、`[usb] 보조 앱 연결됨` と出れば準備完了です。
4. Even アプリで EvenPptNotes を開きます。初回だけ、設定で **ベータ機能を使う**をオンにしてモードを **PC 接続**に変え、サーバーアドレス `http://127.0.0.1:8790` とターミナルに表示されたトークンを入力します。

#### 知っておくこと

- EvenPptBridge をアプリスイッチャーで上にスワイプして終了すると、中継も止まります。
- ほかのアプリがオーディオを占有すると、バックグラウンド維持が一時的に切れることがあります。終わると自動的に再開します。通話がその例です。
- Windows のノート PC は USB 接続自体には対応しています (Apple Devices アプリまたは iTunes のドライバーが必要)。ただし PowerPoint 連携はまだ Mac のみです。
- 開発用: iOS シミュレーターで EvenPptBridge を起動し、`node server/index.mjs --demo --port 8792 --usb-sim` を実行すると、USB なしで全経路をテストできます。

### HTTPS が必要なとき

```bash
tailscale serve --bg 8790
```

これで `https://<mac の名前>.<tailnet>.ts.net/?token=...` で開けます。WebSocket も自動的に `wss://` を使います。

### パッケージでインストールしたプラグインから PC サーバーを使う

QR コードから開く代わりに、パッケージ (.ehpk) でインストールした EvenPptNotes から PC サーバーに接続する方法です。

1. 設定 (⚙︎) で **ベータ機能を使う**をオンにし、モードを **PC 接続**に変えます。
2. Mac のターミナルの `Tailscale: http://…:8790/?token=…` の行を見て、サーバーアドレスとトークンを入力します。トークン欄にはアドレス全体を貼り付けてもかまいません。
3. **保存して適用** (저장하고 적용) をタップします。値はスマホに保存されます。

- パッケージ版のアプリは、`plugin/app.json` の network `whitelist` にあるサーバーにしか接続できません。
  - 自分の PC サーバーのアドレス (Tailscale の IP、`https://….ts.net`) は `plugin/app.local.json` に入れてください (`app.local.example.json` を参照。リポジトリにはコミットされません)。`npm run pack` が whitelist にまとめます。既定のサーバーアドレスは `plugin/.env.local` の `VITE_FALLBACK_SERVER` です。
  - 別の Mac でサーバーを動かす場合は、その Mac のアドレスを追加してパッケージを作り直してください。

### クリッカーモード (iPhone を PC・Mac のリモコン + エアマウスに)

EvenPptBridge → **PC 接続**タブ (**設定 → ベータ機能を使う**が必要) → **クリッカーモード**。iPhone が PC・Mac の発表リモコンになります。PowerPoint のほか、Keynote · Google スライド · PDF ビューアーなど、Page Up / Page Down キーでページを送るアプリで使えます。

- **前へ / 次へ**: Page Up / Page Down キーを送ります
- **エアマウス**: ボタンを押している間、スマホを左右・上下に回すとカーソルが動きます (感度スライダー)
- **トラックパッド**: ドラッグでカーソル移動、タップでクリック · **クリック**ボタン · **画面を隠す** (B キー)
- Apple Watch の前へ・次へ、iPhone に接続した **Bluetooth プレゼンター**も、クリッカーモードでは PC・Mac に送られます
- **番号で移動** (#): スライド番号を入れるとすぐに移動します。発表タブではモニターのスライドとメガネのノートが移動し (非表示スライドの場合は次に表示されるスライドへ)、クリッカーモードでは PC に番号 + Enter を送って PowerPoint · Keynote · Google スライドの発表をそのスライドに移動させます
- **ノートの上 / 下**: 現在のスライドのメガネ用ノートが 2 ページ以上あると、クリッカー画面にもノート送りのボタンとページ数 (例: 1/3) が出ます (Apple Watch ではデジタルクラウン)
- **発表スライドとメガネのノートも一緒に送る** (既定でオン): クリッカーの前へ・次へが、PC と一緒に EvenPptBridge の発表タブのスライド・モニター・メガネのノートも送ります

iPhone アプリは USB キーボード・マウスや Bluetooth マウスにはなれないので、**コンピューターで補助アプリ EvenPptClicker** を実行する必要があります。このアプリが命令を受けて、実際のキー・マウス入力を作ります。

```
[iPhone EvenPptBridge クリッカーモード] ─USB(usbmux) または Bluetooth LE─▶ [EvenPptClicker] ─▶ キー・マウス入力
```

USB と Bluetooth の両方がつながっている場合は、USB だけで送ります。

#### Mac
1. [Releases](https://github.com/wonhyukyun/g2-ppt-notes/releases) から `EvenPptClicker-mac-<バージョン>.zip` をダウンロードします (macOS 13 以降、Apple シリコン · Intel)
2. 解凍して **EvenPptClicker.app** をアプリケーションフォルダに移し、開きます → メニューバーにカーソルのアイコン
3. 公証を受けていないアプリなので、初回は macOS がブロックします。**システム設定 → プライバシーとセキュリティ**で**このまま開く**をクリックしてください
4. 初回のみ: メニューバーのアイコン → **アクセシビリティ設定を開く** → EvenPptClicker をオン。Bluetooth も許可
5. USB ケーブルを挿す (初回は iPhone で「このコンピュータを信頼」) か、Bluetooth で自動接続
- メニューの「最後の入力」は変わるのにキーが押されずカーソルも動かない場合は、**アクセシビリティの権限がありません**。権限なしで作った入力は macOS が黙って捨てます。`tccutil reset Accessibility com.aikamisama.evenpptclicker` のあとアプリを開き直すと、権限の確認画面が出ます。新しいバージョンをインストールしたあとも同じ方法で許可し直してください。
- 受け取った命令は `~/Library/Logs/EvenPptClicker.log` に残ります (問題確認用)。
- ソースからビルド (`clicker-mac/`): `cd clicker-mac && xcodegen generate && xcodebuild -scheme EvenPptClicker -configuration Release -derivedDataPath build build` のあと `build/Build/Products/Release/EvenPptClicker.app` を使います。プロジェクトはデベロッパ証明書で署名するので、ビルドし直しても権限が保たれます (アドホック署名だとビルドのたびに権限が外れます)。`clicker-mac/project.yml` のチームを自分のものに変えてください。

#### Windows
1. [Releases](https://github.com/wonhyukyun/g2-ppt-notes/releases) から `EvenPptClicker-windows-x64-<バージョン>.exe` をダウンロードします (約 78 MB のファイルひとつ、.NET のインストールなしで実行可)
2. Windows 10 (2004) 以降で実行 → タスクバーの通知領域にアイコン (右クリック = 状態・終了)。コード署名がないため SmartScreen の警告が出たら、**詳細情報 → 実行**を選んでください
3. USB: iPhone を認識するには **Apple Devices** アプリ (または iTunes) のインストールが必要です
4. Bluetooth: PC に Bluetooth LE が必要です。iOS はアプリが背面にあると Windows からアドバタイズが見えないことがあるので、初めて接続するときは EvenPptBridge を前面に出しておいてください
- ⚠ Windows アプリは Mac でビルドを確認しただけで、実際の Windows ではまだテストしていません
- ソースからビルド (`clicker-windows/`、.NET 8 SDK): `cd clicker-windows && dotnet publish -c Release` → `bin/Release/net8.0-windows10.0.19041.0/win-x64/publish/EvenPptClicker.exe`

## 開発

```bash
cd plugin
npm test                 # 改行/ページ分割 · .pptx の読み込み · PDF 注釈のテスト
npm run build            # plugin/dist を生成 (PC サーバーがこのフォルダを配信)
npm run simulate         # 公式 Even Hub シミュレーターで開く (PC サーバーの起動が必要)
npm run pack             # .ehpk パッケージを生成 (app.local.json の自分のアドレスを含む)
npm run pack:public      # 公開配布用の ppt-notes-public.ehpk を生成 (app.local.json · .env.local を除く)
```

アプリアイコンの元データは `art/icon.svg` (iPhone · Watch) と `art/icon-mac.svg` (Mac · Windows) です。直したあと `art/build-icons.sh` を実行すると、各アプリの PNG · ICO が作り直されます (macOS、Xcode コマンドラインツールと python3 が必要)。

デバッグビルドの EvenPptBridge は、起動引数 `-openFile <パス>` を付けると起動直後にファイルを開きます (相対パスはアプリの Documents 基準)。

## パッケージとしてインストールする (Even Hub)

```bash
cd plugin && npx evenhub login
```
```bash
cd plugin && npm run pack && npx evenhub create ppt-notes.ehpk --name "EvenPptNotes" --tagline "PPT 노트를 안경에" --icon icon.png
```

一般公開するときは、`npm run pack:public` で作ったパッケージをアップロードしてください (`app.local.json` · `.env.local` のアドレスがビルドに残っていると止まります)。

```bash
cd plugin && npm run pack:public && npx evenhub upload ppt-notes-public.ehpk -m "<変更内容>"
```

`npx evenhub promote <バージョン> --to beta` でベータチャンネルに載せ、公開は Even Hub ポータル (https://hub.evenrealities.com → アプリ → Builds) から申請します。

パッケージでインストールしたプラグインは、既定の「スマホのファイル」モードで始まります。PC サーバーに接続するには、「PC · Mac 接続 (ベータ)」の「パッケージでインストールしたプラグインから PC サーバーを使う」を見てください。

## ファイル構成

PC サーバー (`server/`)
- `index.mjs`: HTTP + WebSocket サーバー、トークン認証、PowerPoint の監視、QR 出力
- `powerpoint.mjs`: PowerPoint for Mac 用の AppleScript (現在のスライド、ノート、移動)
- `usbmux.mjs`: USB でつながった iPhone の EvenPptBridge への接続を開く
- `demo.mjs`: デモスライド

EvenPptNotes プラグイン (`plugin/src/`)
- `main.ts`: モードと状態の管理、スマホ画面、キーボード (プレゼンター) 入力
- `glasses.ts`: Even Hub SDK の画面構成と入力処理
- `paginate.ts`: メガネ画面用の改行とページ分割
- `connection.ts`: PC サーバーへの接続、自動再接続とハートビート
- `pptx.ts`: .pptx からスライドの順序 · タイトル · 非表示 · ノートを読む
- `pdf.ts`, `pdfnotes.ts`: PDF スライドの描画、PDF 注釈をノートとして読む
- `google.ts`: Apps Script ウェブアプリの呼び出し (Google Slides モード)
- `monitor.ts`: 同じスマホの EvenPptBridge (127.0.0.1:8792) との接続
- `store.ts`: 開いたファイルをスマホに保存 (IndexedDB)

EvenPptBridge (`ios-bridge/Bridge/`)
- `BridgeApp.swift`: 入口、タブ構成 (発表、ベータ機能をオンにすると PC 接続を追加)、ファイルを開く
- `SettingsView.swift`: 設定シート (画面をオフにしない · バックグラウンド · ベータ機能 · 記録)
- `Presenter.swift`, `PresenterView.swift`: 発表ファイル · スライド位置 · プラグイン接続 (8792)、発表画面
- `Pptx.swift`, `PptxRenderer.swift`: .pptx のノートを読む、スライド画像を作る
- `ExternalDisplay.swift`: 外部モニターの画面
- `WatchLink.swift`: Apple Watch との通信
- `PresenterKeys.swift`: Bluetooth プレゼンターのキー、iOS 27 の外部モニター登録
- `GotoSlide.swift`: 番号で移動
- `Relay.swift`, `KeepAlive.swift`: USB 中継 (8790 · 8791)、バックグラウンド維持
- `PCLinkView.swift`: PC 接続タブ (サーバーモード · クリッカーモード)
- `Clicker.swift`, `ClickerView.swift`: クリッカーモード (USB 8793 · Bluetooth LE)

PPTリモコン (`ios-bridge/Watch/`)
- `WatchApp.swift`: リモコン画面、iPhone との接続
- `Extras.swift`: ダブルタップ、手首フリック、発表タイマー、設定

その他
- `clicker-mac/Sources/`: EvenPptClicker (Mac のメニューバーアプリ)
- `clicker-windows/Program.cs`: EvenPptClicker (Windows の通知領域アプリ)
- `apps-script/Code.gs`: Google スライド用のウェブアプリ
- `art/`: アプリアイコンの元データ (SVG) と生成スクリプト
- `start.sh`: 必要ならインストールとビルドを行い、PC サーバーを起動

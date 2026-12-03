# Adhan & Prayer Reminder (iOS — Native SwiftUI)

Native SwiftUI companion to [SambayangReminder](https://github.com/bensdev932/SambayangReminder) with 1:1 visual and feature parity, built cleanly using **Ports & Adapters** (`SambayangDomain` pure-Swift package + thin SwiftUI views & iOS platform adapters) and **`xtool`**.

## Features
- **Dynamic Sky-Gradient Hero Card**: Gregorian & Hijri dates (`islamicUmmAlQura` with Kuwaiti tabular fallback), next Fard prayer countdown (`HH:MM:SS`), Open-Meteo local weather, GPS reverse geocoding (Manila `14.5995, 120.9842` fallback), and pull-to-refresh.
- **5 Fard Prayers (Muslim World League + Shafi)**: Exact astronomical engine cross-verified against Node `adhan`, `NEXT` badge highlight, and per-row full-length Adhan audio preview.
- **Full-Length Adhan Playback + Lock-Screen Controls**: Bundled `adhan.mp3` (Fajr special `fajr_adhan.mp3`) via `AVAudioPlayer` + `MPNowPlayingInfoCenter`, 120-second foreground arrival auto-play, and automatic Post-Salah Du'a sheet launch when recitation ends.
- **Reliable iOS Lock-Screen Alerts**: 6-day (60-slot) rolling queue (`30` prayer notifications using 29s `pcm_s16le` `.caf` clips + `30` +15m Post-Salah Du'a reminders) staying safely below Apple's 64-notification cap, replenished on launch, foreground resume, and `BGAppRefreshTask`, plus `@available(iOS 26.0, *)` `AlarmKit` progressive support.
- **iOS Prayer Alarm Readiness Hub**: 4-point diagnostic checklist (Notifications, Time-Sensitive/AlarmKit, Location Access, Background App Refresh), Settings deep-links, Silent/Focus tip, and **Test Native Alarm (5s)**.
- **Islamic Event Countdown & Post-Salah Du'a**: Multi-month calendar-aligned Ramadan -> Eid al-Fitr -> Eid al-Adha countdown (`MO/DAYS/HOURS/MIN/SEC`), Ramadan anticipation bar, and interactive `33x3` Tasbih + 100th Seal (`Sahih Muslim 597`) with haptics.
- **Updates & Sideloading**: Cache-busted GitHub Releases + `altstore-source.json` feed (`SideStore` / `AltStore` / unsigned `.ipa`).

## Development (Windows WSL + `xtool` or macOS Xcode)

```powershell
# Run pure-Swift domain unit tests (in WSL / Linux / macOS)
wsl -d Ubuntu -- bash -c "cd /mnt/c/Users/ben/SambayangReminderIOS/Packages/SambayangDomain && swift test"

# Build iOS .app or unsigned Release .ipa via xtool
.\xtool.cmd dev build
.\xtool.cmd dev build -c release -i

# Deploy over USB to a connected iPhone
.\xtool.cmd dev run
```

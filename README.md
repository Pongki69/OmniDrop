<div align="center">

<img src="assets/brand/omnidrop_logo.png" alt="OmniDrop logo" width="128" />

# OmniDrop

**Fast, private, encrypted file sharing between your phone and PC — no cloud, no cables, no accounts.**

[![Latest release](https://img.shields.io/github/v/release/Pongki69/OmniDrop?include_prereleases&label=release&color=6C5CE7&style=for-the-badge)](https://github.com/Pongki69/OmniDrop/releases/latest)
[![Platforms](https://img.shields.io/badge/platforms-Android%20%7C%20Windows-00B894?style=for-the-badge)](#-download)
[![Built with Flutter](https://img.shields.io/badge/built%20with-Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Encryption](https://img.shields.io/badge/encryption-AES--256--GCM-E17055?style=for-the-badge)](#-security)

<br />

<a href="https://github.com/Pongki69/OmniDrop/releases/latest/download/OmniDrop-Android.apk">
  <img src="https://img.shields.io/badge/Download-Android%20APK-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Download for Android" height="42" />
</a>
&nbsp;
<a href="https://github.com/Pongki69/OmniDrop/releases/latest/download/OmniDrop-Setup.exe">
  <img src="https://img.shields.io/badge/Download-Windows%20Setup-0078D4?style=for-the-badge&logo=windows&logoColor=white" alt="Download for Windows" height="42" />
</a>

</div>

---

## ✨ Why OmniDrop

<table>
<tr>
<td width="33%" valign="top">

### ⚡ Fast
Native, hardware-accelerated AES-GCM and a pipelined transfer engine that keeps the disk, crypto and Wi-Fi busy at the same time.

</td>
<td width="33%" valign="top">

### 🔒 Private
Files go straight from device to device on your local network. Every transfer is authenticated and end-to-end encrypted.

</td>
<td width="33%" valign="top">

### 🔁 Reliable
Pause, resume and retry from the last verified chunk — even after the connection drops.

</td>
</tr>
</table>

## 🧩 Features

| | Feature | What it does |
|---|---|---|
| 📡 | **Nearby radar** | Finds every OmniDrop device on your Wi-Fi automatically. |
| 🤝 | **Easy pairing** | Scan a QR code shown on your PC, or tap the device and approve — works on any phone, camera or not. |
| 📶 | **Two routes** | Send over the same Wi-Fi, or router-free with **Wi-Fi Direct** (Android). |
| 📦 | **Huge transfers** | Send files up to **1 TB** each — multi-hour transfers keep going, and resume if interrupted. |
| 💾 | **Storage check** | The receiver checks free space first; if it won't fit, both sides see exactly how much room is needed. |
| ⏯️ | **Pause & resume** | Stop any time and continue exactly where you left off. |
| ✅ | **You approve** | Incoming files always ask first, then land in `Downloads/OmniDrop`. |
| 💬 | **Chat & clipboard** | Message paired devices and push copied text between them. |
| 🗂️ | **History & explorer** | Transfer records plus a built-in file browser. |
| 🎨 | **Themes** | Light, dark or system, with a choice of accent colours. |
| 🔄 | **In-app updates** | Settings shows your version and installs new releases from GitHub. |

## 🚀 How it works

```mermaid
sequenceDiagram
    autonumber
    participant P as 📱 Phone
    participant C as 💻 PC
    P->>C: Discover each other on the local network (mDNS)
    P->>C: Pair once — scan the QR code, or tap and approve
    Note over P,C: A shared secret is stored in each device's secure store
    P->>C: Transfer request + mutual authentication (HMAC)
    C-->>P: You approve the incoming files
    loop Every 1 MiB chunk
        P->>C: AES-256-GCM encrypted chunk
    end
    C-->>P: Receipt — files saved to Downloads/OmniDrop
```

## 📥 Download

Grab the latest build from the **[Releases page](https://github.com/Pongki69/OmniDrop/releases/latest)**.

| Platform | File | How to install |
|---|---|---|
| <img src="https://img.shields.io/badge/-Android-3DDC84?logo=android&logoColor=white" /> | `OmniDrop-Android.apk` | Open the APK and allow installs from your browser or file manager. |
| <img src="https://img.shields.io/badge/-Windows-0078D4?logo=windows&logoColor=white" /> | `OmniDrop-Setup.exe` | Run the installer — no admin rights needed. Allow OmniDrop through the firewall on **private** networks when asked. |

> [!TIP]
> Already installed? Open **Settings → Check for updates** and OmniDrop updates itself.

### Quick start

1. Install OmniDrop on both devices and connect them to the **same Wi-Fi**.
2. On the PC, click **Pair with QR**; on the phone tap **QR → Scan a code**. No camera? Tap the PC on the Radar and approve on the PC instead.
3. Tap **Choose files**, then **Send**. Accept on the other device. Done ✨

## 🆕 What's new in 0.2.2

- 📷 **QR pairing** — the PC shows a code, the phone scans it, done. Phones can show codes too. Tap-to-pair still works for phones without a camera.
- 🧹 **Cleaner pairing** — one waiting screen instead of a code-match prompt; leftover prompts close themselves.
- 🔁 **Pause & resume fixed** — a resumed transfer updates its entry instead of showing twice.
- 🪟 **Windows installer** — a single `OmniDrop-Setup.exe` with Start menu shortcut and silent in-app updates.
- 🏷️ **Real device names** — phones show their model (or your profile name) instead of “localhost”.

## What's new in 0.2.1

- 📦 **Send files up to 1 TB** — no more 20 GB limit or 2-hour cutoff; stalled connections fail fast and resume.
- 💾 **Storage check** — if the receiving device is short on space, you get a clear popup with how much to free up.
- 🖼️ **OmniDrop logo** in the app header and About screen.

## What's new in 0.2.0

- 🚀 **Up to ~19× faster transfers** with native encryption (Android `javax.crypto`, Windows CNG) and a pipelined engine.
- 🧈 **Smooth UI during transfers** — heavy work no longer runs on the UI thread.
- 📶 **More reliable phone → PC sends** — prefers IPv4, tries every known address, retries automatically.
- 🔋 **Steadier Android transfers** — Wi-Fi stays in low-latency mode while sending or receiving.
- 🎯 **Redesigned send panel** — choose files, send, pause and cancel from one place.
- 🔄 **In-app updates** and version info in Settings.

## 🔐 Security

- **Pairing** uses an X25519 key exchange. QR codes carry a one-time token and the key fingerprint, so scanning authenticates both devices; tap-to-pair shows a 6-digit code on both screens and needs approval.
- **Secrets** live in the platform secure store (Android Keystore-backed storage, Windows Credential Manager).
- **Every transfer** mutually authenticates both devices with HMAC-SHA256, derives a fresh session key with HKDF, and encrypts the file list and each chunk with **AES-256-GCM**.
- **Tampered or corrupted chunks are rejected**; incoming transfers always need your approval.

> [!IMPORTANT]
> Only pair with devices you recognise, and only approve when the codes on both screens match.

## 🛠️ Build from source

**Requirements:** Flutter SDK · Android SDK + Java 17 (Android) · Visual Studio C++ desktop tools (Windows)

```powershell
flutter pub get
flutter test
flutter build apk --release       # build/app/outputs/flutter-apk/app-release.apk
flutter build windows --release   # build/windows/x64/runner/Release/
& "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe" /DAppVersion=X.Y.Z windows\installer\omnidrop.iss   # dist/OmniDrop-Setup.exe
```

<details>
<summary><b>Publishing a new release</b></summary>

1. Bump `version:` in `pubspec.yaml` **and** `lib/app_version.dart` (a test checks they match).
2. Build both platforms, then build the installer with [Inno Setup 6](https://jrsoftware.org/isinfo.php) (`windows/installer/omnidrop.iss`).
3. Create a GitHub release tagged `vX.Y.Z+build` and attach `OmniDrop-Android.apk` and `OmniDrop-Setup.exe`.
4. Build Android releases on the same machine so the signing key matches, or in-app updates can't install over the old version.

</details>

<details>
<summary><b>Project layout</b></summary>

```
lib/
├── ui/omnidrop_app.dart                 # App shell and screens
├── services/
│   ├── trusted_transfer_protocol.dart   # Authenticated, encrypted, resumable transfers
│   ├── chunk_cipher.dart                # Native AES-GCM backends (Android / Windows)
│   ├── local_discovery_service.dart     # mDNS discovery, pairing, connections
│   ├── update_service.dart              # GitHub release checks and installs
│   └── …
└── app_version.dart                     # Version shown in Settings
```

</details>

---

<div align="center">
<sub>Made with 💜 and Flutter · <a href="https://github.com/Pongki69/OmniDrop/releases">Releases</a> · <a href="https://github.com/Pongki69/OmniDrop/issues">Report an issue</a></sub>
</div>

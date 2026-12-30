<div align="center">

# 🕯️ RESURRECTION 🕯️

### *Bring the old masters back to life, one stroke at a time.*

![Flutter](https://img.shields.io/badge/Flutter-0d0d0d?style=for-the-badge&logo=flutter&logoColor=c9a227)
![Web](https://img.shields.io/badge/Web-0d0d0d?style=for-the-badge&logo=googlechrome&logoColor=c9a227)
![iPad](https://img.shields.io/badge/iPad%20%2B%20Pencil-0d0d0d?style=for-the-badge&logo=apple&logoColor=c9a227)
![InnovArt](https://img.shields.io/badge/InnovArt-2027-6e0b14?style=for-the-badge)

## [⚰️ Enter the crypt: live demo](https://mutha-varun.github.io/Resurrection/)

</div>

---

## 🩸 The idea

> **The artwork itself is the feedback.**

A gothic drawing app where you learn from real old master line studies. There is no tick or cross. The art answers you.

| Your stroke | What happens |
|:---:|:---|
| ✨ **True** | The etching is restored along your line |
| 🩸 **Astray** | The stroke bleeds red and fades away |

## 🗝️ Three trials

One study, three stages, so you can see what you really remember.

| Stage | Challenge | Status |
|:---|:---|:---:|
| **I. Trace** | Draw over the study | ✅ Ready |
| **II. Copy** | Draw with a reduced reference | 🔨 In progress |
| **III. Memory** | Draw with the reference hidden | 🔨 In progress |

## Features

- **Pressure-sensitive canvas** with undo and clear
- **Reference lines** that you can show or hide
- **Live scoring** for accuracy and completion
- **Restore and bleed effects** that respond as you draw
- **Gothic study gallery**, with more studies sealed for now

## 💀 The first study

**Skull**, etched by Wenceslaus Hollar after Leonardo da Vinci, 1645. Public domain.

## ⚙️ Run it

You need [Flutter](https://docs.flutter.dev/get-started/install) installed. First, in the project folder:

```bash
flutter pub get
```

### Web

```bash
flutter run -d chrome
```

### iPad

Needs a Mac with Xcode.

1. Connect the iPad, tap **Trust**, and turn on **Developer Mode** in Settings, Privacy & Security.
2. Open `ios/Runner.xcworkspace` in Xcode. Under **Signing & Capabilities**, pick your own team and a unique bundle identifier.
3. Find your iPad's ID, then run a release build:

```bash
flutter devices
flutter run --release -d <device-id>
```

With a free Apple account, the app stops opening after 7 days. Run it again to reinstall.

---

<p align="center"><img src="docs/screenshots/icon.png" width="96" alt="Ovoz"></p>

<h1 align="center">Ovoz</h1>
<p align="center"><b>O‘zbekcha ovozdan matnga</b> — telefonda va kompyuterda, istalgan dastur ustida.</p>

<p align="center">
  <a href="https://github.com/Saidmirzo/ovoz/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/Saidmirzo/ovoz?label=yuklab%20olish&color=5B5BF7"></a>
  <img alt="Platforms" src="https://img.shields.io/badge/Android%20·%20macOS%20·%20Windows%20·%20Linux-9B5CFF">
</p>

## ⬇️ Yuklab olish va sinab ko‘rish

| Platforma | Fayl | Qo‘llanma |
|---|---|---|
| **Android** (7.0+) | [Ovoz-android-arm64.apk](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-android-arm64.apk) — deyarli barcha telefonlar<br><sub>eski 32-bit: [armv7](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-android-armv7.apk) · emulyator: [x86_64](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-android-x86_64.apk)</sub> | [docs/android.md](docs/android.md) |
| **macOS** (11+, Intel va Apple Silicon) | [Ovoz-macos.dmg](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-macos.dmg) | [docs/macos.md](docs/macos.md) |
| **Windows** (10/11, 64-bit) | [Ovoz-windows-setup.exe](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-windows-setup.exe) — o‘rnatuvchi<br><sub>yoki portativ: [Ovoz-windows-x64.zip](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-windows-x64.zip)</sub> | [docs/windows.md](docs/windows.md) |
| **Linux** (x64) | [Ovoz-linux-amd64.deb](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-linux-amd64.deb) — Ubuntu / Debian<br><sub>boshqa distributivlar: [Ovoz-linux-x64.tar.gz](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-linux-x64.tar.gz)</sub> | [docs/linux.md](docs/linux.md) |
| **iOS** | Hozircha faqat manba koddan | [docs/ios.md](docs/ios.md) |

Birinchi ochilishda qisqa qo‘llanma chiqadi. Unda bepul **Gemini API kaliti**ni qanday olish ham ko‘rsatiladi: [docs/api-key.md](docs/api-key.md).

## Nima uchun

O‘zbekcha uzun xabarni klaviaturada yozish qiyin, standart ovozli kiritish esa o‘zbek tilini yaxshi tanimaydi.
**Ovoz** — bosasiz, gapirasiz, matn tayyor. Google Gemini nutqni aniq o‘zbekcha matnga aylantiradi
(tinish belgilari bilan, ruscha/inglizcha so‘zlar o‘z holicha qoladi).

<p align="center"><img src="docs/screenshots/flow.gif" width="240" alt="Telefonda"> &nbsp; <img src="docs/screenshots/desktop/overlay-flow.png" width="560" alt="Kompyuterda"></p>

## Imkoniyatlar

**Hamma platformada**
- Gemini bilan aniq o‘zbekcha transkripsiya, Lotin yoki Kirill, tutuq belgisi (o' / oʻ).
- Matn avtomatik buferga nusxalanadi.
- **Tarix**: barcha yozuvlar kun bo‘yicha, qidiruv, qayta aylantirish.
- **Ulashish**: ovozli xabar, ovoz + matn yoki faqat matn.
- Bir nechta API kalit: qo‘shish, tekshirish, almashtirish; limit tugasa keyingisiga avtomatik o‘tadi.
- Model tanlash, jimlikdan himoya (gapirilmasa matn “to‘qilmaydi”), ovoz siqilib yuboriladi (~7× kichik).
- Birinchi ochilishda qisqa qo‘llanma.

**Telefonda (Android)** — ekran chekkasidagi suzuvchi tugma: bosib turing → gapiring → qo‘yib yuboring.
Natija tugma yonida chiqadi. Pastki o‘rtaga sudrasangiz yopiladi.

**Kompyuterda (macOS · Windows · Linux)**
- Global yorliq: **⌃⇧Space** (macOS) yoki **Ctrl+Alt+Space** (Windows/Linux). Bosing → gapiring → yana bosing. Sozlamalarda o‘zgartiriladi.
- Animatsiya **matn kursori yonida** chiqadi, natija **kursor turgan joyga yoziladi**.
- Oyna faqat yorliq bosilganda chiqadi, ish tugagach yo‘qoladi. Xohlasangiz, Sozlamalarda doimiy suzuvchi tugmani yoqing.
- Tray / menyu satrida ishlab turadi. Esc — bekor qilish.

## Skrinshotlar

**Kompyuter**

| Bosh oyna | Natija kursor yonida | Sozlamalar |
|:---:|:---:|:---:|
| <img src="docs/screenshots/desktop/home.png" width="300"> | <img src="docs/screenshots/desktop/overlay-flow.png" width="300"> | <img src="docs/screenshots/desktop/settings.png" width="300"> |
| **Qo‘llanma: API kalit** | **Qo‘llanma: yorliq** | **Ruxsatlar** |
| <img src="docs/screenshots/desktop/setup-api-key.png" width="300"> | <img src="docs/screenshots/desktop/setup-shortcut.png" width="300"> | <img src="docs/screenshots/desktop/setup-permissions.png" width="300"> |

**Telefon**

| Bosh sahifa | Yozish | Natija | Yopish uchun sudrash |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/home.png" width="180"> | <img src="docs/screenshots/recording.png" width="180"> | <img src="docs/screenshots/result.png" width="180"> | <img src="docs/screenshots/drag-close.png" width="180"> |
| **Qo‘llanma** | **Tarix** | **Yozuv tafsilotlari** | **Sozlamalar** |
| <img src="docs/screenshots/guide-start.png" width="180"> | <img src="docs/screenshots/history.png" width="180"> | <img src="docs/screenshots/history-entry.png" width="180"> | <img src="docs/screenshots/settings.png" width="180"> |

## Texnologiyalar

| Qism | Texnologiya |
|---|---|
| Ilova | Flutter 3 / Dart 3 — bitta kod: Android, iOS, macOS, Windows, Linux |
| Telefon suzuvchi tugmasi | Native Kotlin: `TYPE_APPLICATION_OVERLAY`, `microphone` foreground service, Canvas animatsiyalar |
| Kompyuter overlay | `window_manager` (shaffof oyna), `hotkey_manager` (global yorliq), `tray_manager`, native kod: macOS Accessibility API (Swift), Win32 `SendInput`/`GetGUIThreadInfo` (C++), X11 XTest (C) |
| Ovoz | 16 kHz mono, yozish paytida siqiladi: Opus/OGG 24 kbps yoki AAC/M4A 32 kbps |
| Nutqni aniqlash | Google Gemini API (`gemini-3.5-flash`, zaxira modellar bilan) |
| Saqlash | SQLite (`sqflite`, kompyuterda FFI), `shared_preferences` |
| Ulashish | `share_plus`, `file_selector` |
| Build va release | GitHub Actions — har bir platforma uchun avtomatik |

## Manba koddan yig‘ish

```bash
git clone https://github.com/Saidmirzo/ovoz && cd ovoz
cp assets/.env.example assets/.env      # ixtiyoriy: GEMINI_API_KEY=... (standart kalit)
flutter pub get
flutter run -d macos                    # yoki windows / linux / Android qurilma
```

Release: `git tag v1.0.0 && git push --tags` — GitHub Actions barcha platformalarni yig‘ib, release’ga yuklaydi
([.github/workflows/release.yml](.github/workflows/release.yml)). Har bir platforma bo‘yicha batafsil: [docs/](docs/).

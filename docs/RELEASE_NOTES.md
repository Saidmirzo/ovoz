## Ovoz 1.0.2 — telefon va kompyuter uchun

### Tuzatildi (1.0.2)
- **macOS: yozish oynasi qora fon bilan chiqardi** — endi fon shaffof, faqat tugma va karta ko‘rinadi.
- **Kompyuterda mikrofon tugmasi ekranda doim turmaydi**: oyna faqat yorliq bosilganda chiqadi va ish tugagach yo‘qoladi.
  Doimiy suzuvchi tugma kerak bo‘lsa — Sozlamalar → “Suzuvchi tugma”.

### Tuzatildi (1.0.1)
- **Kompyuterda yorliq bosilganda ilova yopilib qolardi** (macOS, Windows). Yozish boshlanganda Esc tugmasi
  vaqtincha ro‘yxatdan o‘tkazilardi va bu ilovani butunlay yopib yuborardi. Tuzatildi.
- Yorliq bosib turilganda takrorlanib, yozuvni darhol to‘xtatib qo‘ymaydi (macOS, Windows, Linux).
- Mikrofon ruxsati haqidagi xabar endi uzoqroq ko‘rinadi.

O‘zbekcha ovozdan matnga: bosing, gapiring — matn tayyor. Google Gemini bilan.

### Yuklab olish
| Platforma | Fayl |
|---|---|
| Android | `Ovoz-android-arm64.apk` (deyarli barcha telefonlar) · `armv7` (eski) · `x86_64` (emulyator) |
| macOS 11+ | `Ovoz-macos.dmg` |
| Windows 10/11 | `Ovoz-windows-setup.exe` (o‘rnatuvchi) · `Ovoz-windows-x64.zip` (portativ) |
| Linux x64 | `Ovoz-linux-amd64.deb` · `Ovoz-linux-x64.tar.gz` |

### 1.0.0 dagi yangiliklar
- **Kompyuter versiyalari** (macOS, Windows, Linux): global yorliq (⌃⇧Space / Ctrl+Alt+Space), animatsiya matn kursori yonida, natija kursor turgan joyga yoziladi, suzuvchi tugma, tray.
- **Ulashish**: tarixdan ovozli xabar, ovoz + matn yoki faqat matn.
- **Birinchi ochilishda qo‘llanma**: Gemini API kalitini olish, ruxsatlar, yorliq.
- Ovoz siqilib yuboriladi (Opus / AAC, ~7× kichik).

Qo‘llanmalar: [Android](https://github.com/Saidmirzo/ovoz/blob/main/docs/android.md) · [macOS](https://github.com/Saidmirzo/ovoz/blob/main/docs/macos.md) · [Windows](https://github.com/Saidmirzo/ovoz/blob/main/docs/windows.md) · [Linux](https://github.com/Saidmirzo/ovoz/blob/main/docs/linux.md) · [API kalit](https://github.com/Saidmirzo/ovoz/blob/main/docs/api-key.md)

> macOS va Windows build’lari raqamli imzolanmagan — birinchi ochishda tizim ogohlantiradi, qo‘llanmalarda qanday ochish yozilgan.

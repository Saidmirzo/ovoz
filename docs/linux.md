# Ovoz — Linux

## O‘rnatish

**Ubuntu / Debian / Mint (x64):**

```bash
wget https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-linux-amd64.deb
sudo apt install ./Ovoz-linux-amd64.deb
ovoz        # yoki ilovalar menyusidan «Ovoz»
```

**Boshqa distributivlar** — [Ovoz-linux-x64.tar.gz](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-linux-x64.tar.gz):

```bash
tar xzf Ovoz-linux-x64.tar.gz && ./ovoz/ovoz
```

Kerakli paketlar (tar.gz uchun; .deb o‘zi o‘rnatadi): `libgtk-3-0 libkeybinder-3.0-0 libayatana-appindicator3-1 libxtst6`
va ovoz yozish uchun `pulseaudio-utils` (yoki `pipewire-pulse`). Ixtiyoriy: `ffmpeg` — audio siqilgan formatda yuboriladi.

## Birinchi ishga tushirish

1. **Gemini API kaliti** — [qanday olinadi](api-key.md).
2. **Yorliq** — standart: **Ctrl+Alt+Space**.

## Foydalanish (X11 sessiya)

1. Matn yoziladigan joyga kursorni qo‘ying.
2. **Ctrl+Alt+Space** — animatsiya chiqadi, gapiring.
3. Yana **Ctrl+Alt+Space** — matn o‘sha joyga yoziladi (buferda ham qoladi). **Esc** — bekor qilish.

Suzuvchi tugma, tray menyusi va tarix/ulashish boshqa platformalardagidek ishlaydi.
Linux’da audio faylni ulashish o‘rniga **Audioni saqlash…** va **Papkada ko‘rsatish** bor.

## Wayland (Ubuntu 22.04+ standarti)

Wayland xavfsizlik sababli boshqa dasturlarga avtomatik yozish va global yorliqlarni cheklaydi:

- Matn **buferga** tushadi — **Ctrl+V** bilan joylang.
- Global yorliq ishlamasa, tizimga o‘zingiz bog‘lang:
  **Settings → Keyboard → Custom Shortcuts → +** → Name: `Ovoz`, Command: `ovoz --toggle`, Shortcut: **Ctrl+Alt+Space**.
- To‘liq imkoniyat uchun kirish ekranida **«Ubuntu on Xorg»** sessiyasini tanlash mumkin.

Animatsiya Linux’da sichqoncha ko‘rsatkichi yonida chiqadi (Linux’da matn kursori o‘rnini olishning umumiy usuli yo‘q).

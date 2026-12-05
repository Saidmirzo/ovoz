# Ovoz — Android

## O‘rnatish

1. Telefonda yuklab oling: **[Ovoz-android-arm64.apk](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-android-arm64.apk)**
   (eski 32-bit telefonlar uchun: [armv7](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-android-armv7.apk)).
2. Faylni oching. «Noma’lum manbalardan o‘rnatish» so‘ralsa — fayl ochilgan ilovaga (Chrome, Telegram, Fayllar) ruxsat bering.
3. **O‘rnatish** ni bosing.

> Kompyuterdan: `adb install Ovoz-android-arm64.apk`

## Birinchi ishga tushirish

1. Qo‘llanma chiqadi → **Gemini API kalitini** qo‘shing ([qanday olinadi](api-key.md)).
2. Bosh sahifada **Suzuvchi tugma** ni yoqing va ruxsat bering:
   - **Mikrofon**
   - **Boshqa ilovalar ustida ko‘rsatish**
   - **Bildirishnomalar** (tugma fonda ishlashi uchun)

## Foydalanish

| Harakat | Natija |
|---|---|
| Tugmani **bosib turing**, gapiring, **qo‘yib yuboring** | Yozadi → matnga aylantiradi → buferga nusxalaydi |
| Bir marta **bosing** | Qayta bosguncha yozadi |
| **Sudrang** | Ekranning istalgan chekkasiga ko‘chadi |
| Pastki o‘rtadagi **✕ ga olib boring** | Tugma butunlay yopiladi |

Natija tugma yonidagi kartada chiqadi: **Nusxalash**, **Tarix**. Keyin istalgan chatga joylang.

**Tarix** bo‘limida har bir yozuvni ulashish mumkin: **ovozli xabar**, **ovoz + matn** yoki **faqat matn**.

## Muammolar

- **Tugma chiqmayapti** — Sozlamalar → Ilovalar → Ovoz → «Boshqa ilovalar ustida ko‘rsatish» yoqilganini tekshiring.
- **Samsung / Xiaomi fonda o‘chirib qo‘yadi** — Batareya sozlamalarida Ovoz uchun «Cheklanmagan» ni tanlang.
- **«Ovoz eshitilmadi»** — mikrofonga yaqinroq va balandroq gapiring.

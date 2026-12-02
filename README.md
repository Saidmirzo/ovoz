<p align="center"><img src="docs/screenshots/icon.png" width="96" alt="Ovoz"></p>

<h1 align="center">Ovoz</h1>
<p align="center">O‘zbekcha ovozdan matnga — istalgan ilova ustida, bir bosishda.</p>

<p align="center">
  <a href="https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz.apk"><b>⬇️ APK’ni yuklab olish va shu yerda sinab ko‘rish mumkin</b></a><br>
  <sub>Android 7.0+ · tayyor build, standart API kalit ichida — o‘rnating va darhol ishlating</sub>
</p>

## Nima uchun

Telefonda o‘zbekcha uzun xabar yozish qiyin, standart klaviaturalarning ovozli kiritishi esa o‘zbek tilini yaxshi tanimaydi.
**Ovoz** ekran chekkasida suzib turadigan kichik tugma: bosib turib gapirasiz, qo‘yib yuborasiz — Gemini nutqni aniq
o‘zbekcha matnga aylantiradi va u darhol buferga tushadi. Keyin uni Telegram, WhatsApp yoki istalgan chatga joylaysiz.

<p align="center"><img src="docs/screenshots/flow.gif" width="260" alt="Ishlash jarayoni"></p>

## Imkoniyatlar

- **Suzuvchi tugma** (Android) — barcha ilovalar ustida, ekran chekkasida yarim yashirin turadi; istalgan tomonga sudraladi.
- **Bosib turib yozish** yoki bir marta bosib yozish (qayta bosguncha). Yozish paytida ovozga mos animatsiya va taymer.
- **Natija kartasi** tugma yonida chiqadi: matn, “Nusxalash”, xatolikda “Qayta urinish”.
- **Avtomatik nusxalash** — matn o‘zi buferga tushadi.
- **Yopish** — tugmani pastki o‘rtadagi ✕ ga olib borib qo‘yib yuborsangiz, fondan butunlay o‘chadi.
- **Tarix** — barcha yozuvlar kun bo‘yicha: qidiruv, nusxalash, saqlangan audiodan qayta aylantirish, o‘chirish.
- **Bir nechta API kalit** — qo‘shish, tekshirish, tahrirlash, o‘chirish, faol kalitni tanlash; limit tugasa keyingisiga avtomatik o‘tadi.
- **Sozlamalar** — natija oynasi va avto-nusxalash on/off, oynaning yopilish vaqti, Lotin/Kirill, tutuq belgisi (o' / oʻ),
  model tanlash, tugma o‘lchami va shaffofligi, tebranish, audioni saqlash.
- **Qo‘llanma** — birinchi ochilishda qisqa yo‘riqnoma “shu yerga o‘ting” deb kerakli joylarni ko‘rsatadi (Sozlamalardan qayta ko‘rish mumkin).
- **Jimlik himoyasi** — hech kim gapirmasa so‘rov yuborilmaydi, model o‘zidan matn “to‘qib” chiqarmaydi.

## Skrinshotlar

| Qo‘llanma | Qo‘llanma: yozish | Bosh sahifa | Yozish |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/guide-start.png" width="190"> | <img src="docs/screenshots/guide-record.png" width="190"> | <img src="docs/screenshots/home.png" width="190"> | <img src="docs/screenshots/recording.png" width="190"> |

| Yuklanish | Natija | Nusxalandi | Yopish uchun sudrash |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/loading.png" width="190"> | <img src="docs/screenshots/result.png" width="190"> | <img src="docs/screenshots/copied.png" width="190"> | <img src="docs/screenshots/drag-close.png" width="190"> |

| Chap chekkada yozish | Tarix | Yozuv tafsilotlari | Sozlamalar |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/recording-left.png" width="190"> | <img src="docs/screenshots/history.png" width="190"> | <img src="docs/screenshots/history-entry.png" width="190"> | <img src="docs/screenshots/settings.png" width="190"> |

| Model va tugma |
|:---:|
| <img src="docs/screenshots/settings-model.png" width="190"> |

## Texnologiyalar

| Qism | Texnologiya |
|---|---|
| Ilova | Flutter 3 / Dart 3 (Android + iOS), Material 3, yorug‘ va qorong‘i mavzu |
| Suzuvchi tugma | Native Kotlin: `TYPE_APPLICATION_OVERLAY` oynalar, `microphone` turidagi foreground service, Canvas animatsiyalar |
| Ovoz yozish | 16 kHz mono, yozish paytida siqiladi: Android 10+ da Opus/OGG 24 kbps, eskilarida va iOS’da AAC/M4A 32 kbps — WAV’dan ~7× kichik, aniqlik o‘zgarmaydi (`AudioRecord` + `MediaCodec`, Flutter’da `record`) |
| Nutqni aniqlash | Google Gemini API (`gemini-3.5-flash`, zaxira: 3.8-flash → 3.5-transcribe → flash-lite) |
| Saqlash | `sqflite` (tarix, native bilan umumiy baza), `shared_preferences` (sozlamalar) |
| Boshqa | `permission_handler`, `http`, `intl`, `flutter_launcher_icons` |

Asosiy fayllar: `lib/` (Flutter UI va mantiq), `android/app/src/main/kotlin/uz/ovoz/ovoz/` (BubbleService, BubbleView,
StageView, ResultCard, WavRecorder, Gemini).

> iOS boshqa ilovalar ustida suzuvchi oyna chiqarishga ruxsat bermaydi, shuning uchun iOS’da ilova ichidagi yozish ishlaydi.

## Ishga tushirish

1. Gemini API kalitini oling: <https://aistudio.google.com/apikey>
2. Kalitni `.env` ga yozing (bu fayl git’ga kirmaydi):
   ```bash
   cp assets/.env.example assets/.env
   # assets/.env ichida: GEMINI_API_KEY=sizning_kalitingiz
   ```
3. Build:
   ```bash
   flutter pub get
   flutter run                      # qurilmada ishga tushirish
   flutter build apk --release      # Android APK
   flutter build ios --release      # iOS (Xcode’da signing kerak)
   ```

`.env` dagi kalit faqat birinchi ishga tushishda standart kalit sifatida qo‘shiladi; keyin kalitlarni ilova sozlamalaridan boshqarasiz.
Birinchi ochilishda bosh sahifadagi **“Suzuvchi tugma”** ni yoqing va mikrofon hamda “boshqa ilovalar ustida ko‘rsatish” ruxsatlarini bering.

# Ovoz — iOS

iOS boshqa ilovalar ustida suzuvchi tugma chiqarishga ruxsat bermaydi, shuning uchun iOS’da ilova ichidagi katta
mikrofon tugmasi, tarix, ulashish va sozlamalar ishlaydi. Tayyor build App Store’da yo‘q — manba koddan yig‘iladi.

## Yig‘ish (Mac + Xcode kerak)

```bash
git clone https://github.com/Saidmirzo/ovoz && cd ovoz
cp assets/.env.example assets/.env
flutter pub get
open ios/Runner.xcworkspace          # Signing & Capabilities → o‘z Apple ID jamoangizni tanlang
flutter run -d <iphone>              # yoki: flutter build ios --release
```

Birinchi ochilishda qo‘llanma API kalitni qo‘shishni ko‘rsatadi ([api-key.md](api-key.md)).
Mikrofon ruxsati birinchi yozishda so‘raladi.

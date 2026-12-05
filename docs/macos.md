# Ovoz — macOS

## O‘rnatish

1. Yuklab oling: **[Ovoz-macos.dmg](https://github.com/Saidmirzo/ovoz/releases/latest/download/Ovoz-macos.dmg)** (Intel va Apple Silicon, macOS 11+).
2. DMG’ni oching va **Ovoz** ni **Applications** papkasiga torting.
3. Birinchi marta ochishda macOS «tasdiqlanmagan dasturchi» deb ogohlantiradi (ilova Apple tomonidan notarizatsiya qilinmagan):
   - Applications’da **Ovoz** ustida **o‘ng tugma → Open (Ochish)** → yana **Open**, yoki
   - **System Settings → Privacy & Security** → pastda «Ovoz was blocked…» → **Open Anyway**.
   - Terminal orqali: `xattr -dr com.apple.quarantine /Applications/Ovoz.app`

## Birinchi ishga tushirish

Qisqa qo‘llanma chiqadi:

1. **Gemini API kaliti** — [qanday olinadi](api-key.md).
2. **Ruxsatlar**
   - **Mikrofon** — «Ruxsat berish» ni bosing.
   - **Accessibility (Universal kirish)** — «Sozlamalarni ochish» → ro‘yxatda **Ovoz** ni yoqing.
     Bu matnni kursor turgan joyga yozish va kursorni topish uchun kerak.
     Ruxsatsiz ham ishlaydi: matn buferga tushadi, ⌘V bilan joylaysiz.
3. **Yorliq** — standart: **⌃⇧Space** (Control + Shift + Space).

## Foydalanish

1. Istalgan dasturda matn yoziladigan joyga kursorni qo‘ying (Telegram, Safari, Notes, Word…).
2. **⌃⇧Space** bosing — kursor yonida animatsiya chiqadi, gapiring.
3. Yana **⌃⇧Space** bosing — matn kursor turgan joyga yoziladi (buferda ham qoladi).

- **Esc** — yozishni bekor qilish.
- **Suzuvchi tugma** (ixtiyoriy, standart holatda o‘chiq — Sozlamalarda yoqiladi): yoqilsa ekran chekkasida doim turadi.
  O‘chiq bo‘lsa oyna faqat yorliq bosilganda chiqadi va ish tugagach yo‘qoladi. Bosing — yozish, bosib turing — gapirib qo‘yib yuboring,
  sudrang — joyini o‘zgartiring, pastki o‘rtaga olib boring — yashiring, o‘ng tugma — ilovani ochish.
- **Menyu satri** (yuqoridagi mikrofon belgisi): ochish, yozish, suzuvchi tugma, chiqish.
- Yorliqni o‘zgartirish: **Sozlamalar → Kompyuterda yozish → Yozish yorlig‘i**.

## Muammolar

- **Matn joylanmayapti** — System Settings → Privacy & Security → Accessibility’da Ovoz yoqilganini tekshiring.
  Yangilangandan keyin ro‘yxatdan Ovoz’ni o‘chirib (−), qayta qo‘shing.
- **Mikrofon ishlamayapti** — Privacy & Security → Microphone → Ovoz.
- **Yorliq ishlamayapti** — boshqa dastur shu birikmani egallagan bo‘lishi mumkin; Sozlamalarda boshqasini tanlang.

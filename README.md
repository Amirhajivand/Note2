# ROSE NOTE

**Your Notes, Your World**

اپلیکیشن یادداشت‌برداری حرفه‌ای، آفلاین و مستقل برای اندروید — ساخته‌شده با Flutter.

## ویژگی‌ها (سطح A — کامل)

- ایجاد، ویرایش و **ذخیره خودکار** یادداشت
- دسته‌بندی (حذف دسته یادداشت‌ها را پاک نمی‌کند)
- جست‌وجوی فارسی با نرمال‌سازی ی/ک و نیم‌فاصله
- سنجاق، آرشیو، سطل زباله (حذف نرم + بازیابی)
- رنگ کارت، نمایش Grid/List، مرتب‌سازی
- تم روشن / تاریک / سیستم + رنگ اصلی
- RTL فارسی و پشتیبانی انگلیسی
- SQLite + Migration نسخه‌بندی‌شده
- Backup / Restore یکپارچه با اعتبارسنجی قبل از جایگزینی داده
- کاملاً آفلاین

## ویژگی‌ها (سطح B — پیاده‌سازی‌شده)

- ویرایشگر ساختاریافته (بلوک‌های JSON نسخه‌بندی‌شده): پاراگراف، بولت، چک‌لیست، تصویر
- برچسب‌ها (مدل و دیتابیس)
- تقویم شمسی (پیش‌فرض) و میلادی + تعطیلات آفلاین ایران
- وظایف با اولویت و وضعیت انجام
- تنظیمات پایدار در دیتابیس

## سطح C — آینده (فعال نیست)

- OCR
- جست‌وجوی هوشمند / AI

## نیازمندی‌ها

- Flutter stable (۳.۲۷+)
- Java 17 برای بیلد اندروید
- Android API 24+ (ویژگی اعلان دقیق روی Android 12+)

## اجرا

```bash
flutter pub get
flutter test
flutter run
```

## ساخت APK

```bash
flutter build apk --release
# خروجی: build/app/outputs/flutter-apk/app-release.apk
```

یا از GitHub Actions روی شاخه `main` / `workflow_dispatch`.

## معماری

```
lib/
  app/           # App shell + AppState
  core/          # database, theme, services, utils
  data/          # models, repositories
  features/      # notes, editor, tasks, calendar, settings, backup
  shared/        # widgets
```

Clean modular architecture، offline-first، بدون سرور برای امکانات اصلی.

## شناسه اپ

`com.rosenote.rose_note`

## مجوزها

حداقلی: اعلان، بوت، خواندن تصویر/حافظه برای افزودن عکس و PDF.

## پشتیبان‌گیری

فرمت `.rnbak` (ZIP) شامل:
- `rose_note.db`
- `note_images/`
- `pdf_files/`
- `manifest.json` (نسخه اسکیما + checksum)

Restore فقط پس از اعتبارسنجی؛ در صورت خطا داده فعلی دست‌نخورده می‌ماند و قبل از جایگزینی نسخه ایمنی گرفته می‌شود.

## تست

```bash
flutter test
flutter analyze
```

## مجوز متن‌باز

کد این پروژه برای مالک پروژه است. فونت Vazirmatn تحت مجوز OFL.

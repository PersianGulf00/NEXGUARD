<p align="center">
  <img src="./dashboard/public/statics/favicon/logo-pwa.png" width="120" alt="نکس‌گارد" />
</p>

<h1 align="center">نکس‌گارد (NEXGUARD)</h1>

<p align="center"><strong>سطح کنترل یکپارچهٔ شبکه برای ارائهٔ امن سرویس پروکسی</strong></p>

<p align="center"><a href="./README.md">English</a> · <a href="./README-ru.md">Русский</a> · <a href="./README-zh-cn.md">简体中文</a></p>

---

نکس‌گارد یک پنل خودمیزبان برای مدیریت زیرساخت پروکسی در مقیاس بزرگ است: مدیریت کاربران و
اشتراک‌ها، هماهنگی چند نودی، محاسبهٔ زندهٔ ترافیک، محدودیت مصرف و یک رابط مدیریتی کامل، همه در
یک سرویس.

## امکانات

- **کاربران و اشتراک‌ها**: سهمیه، انقضا، قفل HWID، لینک اشتراک و QR.
- **چند نودی**: پل gRPC/REST، بررسی سلامت، ری‌استارت چرخشی، همگام‌سازی هر نود.
- **هسته‌ها**: ویرایشگر پیکربندی Xray و WireGuard با اعتبارسنجی پیش از اعمال.
- **محاسبهٔ زنده**: جمع‌آوری پهنای باند، آمار کاربر و نود، شمارنده‌های قابل بازنشانی.
- **کنترل دسترسی**: مالک، ادمین‌ها، نقش‌های دانه‌ای، کلیدهای API و پس‌کی.
- **اتوماسیون**: کارهای زمان‌بندی‌شده، ربات تلگرام، وبهوک، دیسکورد و کارگرهای مبتنی بر NATS.
- **تجربهٔ اپراتور**: تم روشن/تاریک، پشتیبانی RTL، داشبورد نصب‌شدنی (PWA) و مستندات API داخلی.

## شروع سریع (داکر)

```bash
cp .env.example .env          # تنظیم رمزها
docker compose up -d          # اجرای پنل
docker compose exec nexguard nexguard-cli generate-temp-key
```

سپس `http://<host>:8000/dashboard` را باز کنید و با کلید موقت، حساب مالک را بسازید.

## اجرا از سورس

```bash
uv sync
bun install --cwd dashboard
uv run main.py
```

## پیکربندی

همهٔ تنظیمات از طریق متغیرهای محیطی انجام می‌شود (نمونه: `.env.example`).
مهم‌ترین‌ها: `UVICORN_HOST`، `UVICORN_PORT`، `SQLALCHEMY_DATABASE_URL`،
`JWT_ACCESS_TOKEN_SECRET_KEY`، `SUBSCRIPTION_URL_PREFIX` و `NATS_*`.

## تست

```bash
uv run pytest
```

## مجوز

این پروژه تحت **GNU Affero General Public License v3.0** منتشر می‌شود — فایل [LICENSE](./LICENSE).
متن مجوز و اعلان حق نشر نویسندگان اولیه طبق الزام AGPL حفظ شده است.

# Smansera App (Flutter)

Aplikasi Android terpadu **SMAN 1 Seputih Raman** yang mengintegrasikan **SISMIK**, **Delta CBT**, dan **Pustaka** dengan arsitektur **Offline-First + Auto-Sync**.

## Arsitektur
- **Auth Terpadu:** 1× login ke SISMIK (`/api/login`) lalu silent token exchange ke Delta CBT (`/api/auth/sso`) dan Pustaka (`/api/auth/sso`) via `/api/sso/bridge-payload`.
- **Offline-First:** `drift` SQLite untuk cache snapshot lokal (`local_cache_entries`) dan antrean tulis idempoten (`sync_queue_items` ber-`client_uuid`).
- **Auto-Sync:** Dipicu otomatis oleh `connectivity_plus` saat koneksi kembali dan tombol sync manual pada app bar / tab Akun.
- **Build APK:** Menggunakan GitHub Actions (`.github/workflows/build-apk.yml`) tanpa membebani VPS.

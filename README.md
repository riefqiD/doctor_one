# Doctor One (Flutter App)

Aplikasi mobile (Flutter) untuk **doctor-centric medical record** yang terhubung ke Supabase.

## Tech Stack

- Flutter (Dart 3)
- Supabase (PostgreSQL + Auth + RLS)
- `supabase_flutter`
- `flutter_dotenv`
- `google_sign_in` (Supabase Google provider)

## Project Type: Vibe Coding

Project ini dikembangkan dengan pendekatan **vibe coding**: iterasi cepat untuk membangun alur end-to-end yang usable, lalu dirapikan bertahap ke standar produksi.

## Setup

1. Install dependency:

```bash
flutter pub get
```

2. Buat `.env` dari template:

```bash
cp .env.example .env
```

Isi minimal:

```env
SUPABASE_URL=
SUPABASE_ANON_KEY=
GOOGLE_WEB_CLIENT_ID=
GOOGLE_IOS_CLIENT_ID=
```

3. Run app:

```bash
flutter run
```

## Release APK

APK release (testing) tersedia di halaman GitHub Releases repo ini.

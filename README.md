# ClassMU API — 0260_ClassMU_PWS (Swagger + Vercel + Supabase)

Repositori Final Project mata kuliah **Pengembangan Web Service (UCP 3)** yang melanjutkan Backend REST API **ClassMU (Sistem Broadcast Message Info Perkuliahan)** dari mata kuliah Pengembangan Aplikasi Mobile (`0260_API_ClassMU`). Dibangun menggunakan **Node.js (Express.js)**, **PostgreSQL (Supabase)**, **Sequelize ORM**, **JWT (Access + Refresh Token)**, **bcrypt**, **Multer**, dan dokumentasi interaktif **Swagger / OpenAPI 3.0.3**.

---

## 1. Fitur Utama & Pemenuhan Requirement Final Project

- **Authentication**: Register (`POST /api/auth/register`), Login (`POST /api/auth/login`), Access Token & Refresh Token JWT (`POST /api/auth/refresh`), Profil Aktif (`GET /api/auth/me`), serta token FCM (`PUT/DELETE /api/auth/fcm-token`).
- **Authorization (RBAC)**: Pembatasan hak akses berbasis role (`ADMIN`, `DOSEN`, `MAHASISWA`) melalui middleware `authenticateToken` dan `requireRole`.
- **Database Relasional (7 Entitas Utama)**: `users`, `admin`, `dosen`, `mahasiswa`, `matakuliah`, `krs`, dan `infobroadcast` (dikelola dengan Sequelize ORM).
- **CRUDS Lengkap (>= 5 Fitur)**:
  1. Autentikasi & Profil Pengguna (`/api/auth/*`)
  2. Manajemen User oleh Admin (`/api/users/*` + toggle `is_active` + reset password)
  3. Manajemen Mata Kuliah (`/api/courses/*`)
  4. Manajemen KRS (`/api/krs/*`)
  5. Pengumuman Broadcast, Status Baca & Reaksi Emoji (`/api/broadcasts/*`)
  6. Upload & Akses Lampiran Gambar <= 2 MB dengan Multer (`/api/uploads/*`)
  7. Sinkronisasi Real-Time SSE (`/api/events`) & Health Check (`/api/health`)
- **Swagger / OpenAPI 3.0.3**: Tersedia pada `/api-docs` (Swagger UI CDN jsDelivr) dan `/openapi.json` dengan skema request/response dan autentikasi Bearer Token.
- **Deployment Vercel + Supabase**: Mendukung `DATABASE_URL` maupun `POSTGRES_URL` dengan SSL PostgreSQL otomatis dan entrypoint serverless `api/index.js`.

---

## 2. Arsitektur (`Routes -> Middleware -> Controller -> Model / ORM`)

```text
0260_ClassMU_PWS/
├── api/
│   └── index.js                   # Entrypoint Serverless Function Vercel
├── docs/
│   ├── openapi.json               # Spesifikasi OpenAPI 3.0.3 (35 operasi endpoint)
│   ├── swagger.js                 # Router Swagger UI (/api-docs) & JSON (/openapi.json)
│   └── API_ENDPOINTS.md           # Ringkasan kontrak endpoint & query parameters
├── src/
│   ├── config/
│   │   ├── database.js            # Koneksi PostgreSQL Sequelize (DATABASE_URL / POSTGRES_URL + SSL)
│   │   └── ensureSchema.js        # Penyelarasan kolom SRS non-destruktif
│   ├── routes/                    # 1. ROUTES (health, auth, users, courses, krs, broadcasts, uploads, events)
│   ├── middleware/                # 2. MIDDLEWARE (JWT/RBAC, Multer <= 2MB, 404, errorHandler)
│   ├── controllers/               # 3. CONTROLLER (Health, Auth, User, Course, Krs, Broadcast, Upload)
│   ├── models/                    # 4. MODEL / ORM (7 tabel PostgreSQL + asosiasi Sequelize)
│   ├── utils/                     # AppError, srsRules, srsValidators, dtoMapper, JWT, bcrypt, FCM, SSE
│   ├── app.js                     # Perakitan aplikasi Express.js + Swagger UI
│   └── server.js                  # Server lokal (sequelize.authenticate + app.listen)
├── tests/
│   ├── swagger.test.js            # Smoke test Swagger UI, OpenAPI 3.0.3, parity 35 route, & JWT
│   ├── auth_and_detail.test.js    # Unit test AuthController & BroadcastController.detail
│   ├── controllers.test.js        # Unit test CRUDS Controllers & HealthController
│   ├── domain.test.js             # Unit test DTO Mapper & SRS Validators
│   ├── middleware.test.js         # Unit test JWT, RBAC, 404, & ErrorHandler
│   ├── notifications.test.js      # Unit test FCM, reaksi emoji, & SSE RealtimeHub
│   └── sequelize_models.test.js   # Unit test 7 model Sequelize & database config
├── .env.example
├── package.json
└── vercel.json
```

---

## 3. Menjalankan di Lokal

1. Pastikan PostgreSQL lokal atau database Supabase sudah siap.
2. Install dependensi:
   ```bash
   npm ci
   ```
3. Salin `.env.example` menjadi `.env`, lalu isi `DATABASE_URL` (atau `POSTGRES_URL`) dan `JWT_SECRET` milik Anda sendiri.
4. Jalankan pengujian unit & smoke test Swagger:
   ```bash
   npm test
   ```
5. Jalankan server lokal:
   ```bash
   npm start
   ```
6. Buka **Swagger UI** di `http://localhost:8080/api-docs` dan dokumen JSON OpenAPI di `http://localhost:8080/openapi.json`.

---

## 4. Pengujian melalui Swagger UI

1. Buka `/api-docs` (lokal: `http://localhost:8080/api-docs`, atau Vercel: `https://DOMAIN-VERCEL-ANDA/api-docs`).
2. Buka **`POST /auth/register`**, klik **Try it out**, isi `nomor_induk`, `nama_lengkap`, `email` (format UMY, misal `mhs.ft24@mail.umy.ac.id`), `password` (minimal 8 karakter dengan huruf besar, huruf kecil, dan angka), dan `role` (`MAHASISWA` atau `DOSEN`), lalu klik **Execute**.
3. Buka **`POST /auth/login`**, masukkan email dan password yang sama, lalu salin nilai `accessToken` (atau `token`) dari respons.
4. Klik tombol **Authorize** di kanan atas Swagger UI, masukkan nilai token JWT saja (tanpa awalan `Bearer `), klik **Authorize**, lalu **Close**.
5. Uji endpoint terproteksi seperti `GET /auth/me`, `GET /courses`, `GET /krs`, `GET /broadcasts`, atau endpoint Admin (`GET /users`, `POST /courses`).

---

## 5. Deployment Vercel + Supabase

1. Hubungkan repository GitHub `0260_ClassMU_PWS` ke Vercel.
2. Tambahkan Environment Variables di Vercel Project Settings:
   - `DATABASE_URL` atau `POSTGRES_URL`: Connection string PostgreSQL dari Supabase.
   - `JWT_SECRET`: Secret key acak yang kuat untuk penandatanganan token JWT.
   - `JWT_EXPIRES_IN`: `7d` (opsional).
   - `JWT_REFRESH_EXPIRES_IN`: `30d` (opsional).
3. Deploy project; `vercel.json` akan mengarahkan seluruh request ke `api/index.js`.
4. Verifikasi deployment online:
   - `https://DOMAIN-VERCEL-ANDA/api-docs`
   - `https://DOMAIN-VERCEL-ANDA/openapi.json`
   - `https://DOMAIN-VERCEL-ANDA/api/health`

---

## 6. Daftar Endpoint Utama

| Method | Endpoint | Role | Keterangan |
|---|---|---|---|
| `GET` | `/api/health` | Publik | Cek status server & koneksi database |
| `POST` | `/api/auth/register` | Publik | Registrasi akun Mahasiswa/Dosen + Access & Refresh Token |
| `POST` | `/api/auth/login` | Publik | Login email UMY + Access & Refresh Token |
| `POST` | `/api/auth/refresh` | Publik | Perbarui Access Token dengan Refresh Token |
| `GET` | `/api/auth/me` | Semua | Profil pengguna aktif |
| `PUT/DELETE` | `/api/auth/fcm-token` | Semua | Simpan / hapus token FCM perangkat |
| `GET/POST/PUT/PATCH/DELETE` | `/api/users` | Admin | CRUDS user, toggle `is_active`, & reset password |
| `GET/POST/PUT/DELETE` | `/api/courses` | Semua (CRUD Admin) | CRUDS Mata Kuliah & filter |
| `GET/POST/PUT/DELETE` | `/api/krs` | Admin, Mahasiswa (Read Dosen) | CRUDS KRS & filter kelas/MK |
| `GET/POST/PUT/DELETE` | `/api/broadcasts` | Dosen, Mahasiswa | CRUDS pengumuman (+ Multer <= 2 MB) |
| `POST` | `/api/broadcasts/:id/read` | Mahasiswa | Tandai pengumuman sudah dibaca |
| `POST` | `/api/broadcasts/:id/reaction` | Mahasiswa | Toggle reaksi emoji 1-pilihan |
| `POST/GET` | `/api/uploads` | Dosen, Admin (GET Publik) | Upload & akses gambar lampiran <= 2 MB |
| `GET` | `/api/events` | Semua | Stream SSE sinkronisasi real-time |

---

## 7. Progress Pengembangan

- **Minggu 3 (3 Desember 2026)**: Inisialisasi proyek Express, skema PostgreSQL 3NF, middleware JWT/RBAC, dan endpoint dasar (`fa55238` s.d. `4ffeb51`).
- **Minggu 4 (11 Desember 2026)**: Pemisahan domain validators, repository, use cases, notifikasi FCM, serta unit testing awal (`391c198` s.d. `19b57e6`).
- **Minggu 5 (14–18 Desember 2026)**: Pembersihan nilai hardcoded, migrasi ORM Sequelize 7 tabel, dukungan Vercel (`api/index.js`, `vercel.json`), Multer upload, reaksi SSE, dan validasi kelas KRS (`df43c0f` s.d. `75f0508`).
- **Final Project PWS (22 Desember 2026)**: Penambahan dokumentasi **Swagger UI (`/api-docs`) & OpenAPI 3.0.3 (`/openapi.json`)**, dukungan environment `POSTGRES_URL` Supabase/Vercel beserta fallback serverless, smoke test parity 35 route (`tests/swagger.test.js`), serta pembaruan dokumentasi README.

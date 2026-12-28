# ClassMU API (`0260_ClassMU_PWS`) + Swagger

Project Express.js, PostgreSQL (Supabase), dan Sequelize ORM untuk sistem **Broadcast Message Info Perkuliahan (ClassMU)** dengan relasi 7 tabel, autentikasi JWT (Access + Refresh Token), RBAC (`ADMIN`, `DOSEN`, `MAHASISWA`), upload file Multer, dokumentasi Swagger/OpenAPI 3.0.3, serta deployment online Vercel.

- **Repository GitHub**: `https://github.com/dev0062/0260_ClassMU_PWS`
- **Production Vercel**: `https://260pwsclassmu.vercel.app`
- **Swagger UI Online**: `https://260pwsclassmu.vercel.app/api-docs`
- **OpenAPI JSON**: `https://260pwsclassmu.vercel.app/openapi.json`

---

## Menjalankan di Lokal

1. Clone repository `0260_ClassMU_PWS` dan buka di VS Code.
2. Jalankan `npm ci` (atau `npm install`).
3. Salin `.env.example` menjadi `.env`, lalu isi konfigurasi PostgreSQL (`DATABASE_URL` / `POSTGRES_URL` atau `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `DB_HOST`, `DB_PORT`) dan `JWT_SECRET` milik Anda. Pastikan database sudah dibuat dan skema pada `docs/schema_supabase.sql` sudah dijalankan.
4. Jalankan pengujian unit & smoke test:
   ```bash
   npm test
   ```
5. Jalankan server lokal:
   ```bash
   npm start
   ```
6. Buka `http://localhost:8080/api-docs` (atau sesuai `PORT` pada `.env`). JSON OpenAPI tersedia di `/openapi.json`.

---

## Pengujian melalui Swagger UI

1. Buka `https://260pwsclassmu.vercel.app/api-docs` (atau `/api-docs` di lokal).
2. Buka **`POST /auth/register`**, klik **Try it out**, isi data Mahasiswa atau Dosen, kemudian **Execute**. Contoh:
   ```json
   {
     "nomor_induk": "20240140260",
     "nama_lengkap": "Zain Devalldino",
     "email": "zain.ft24@mail.umy.ac.id",
     "password": "PasswordKu123",
     "role": "MAHASISWA"
   }
   ```
3. Buka **`POST /auth/login`**, isi `email` dan `password` yang sama, lalu salin nilai `accessToken` (atau `token`) dari response.
4. Klik tombol **Authorize**, masukkan token saja (tanpa awalan `Bearer `), klik **Authorize**, lalu **Close**.
5. Uji endpoint terproteksi seperti `GET /auth/me`, `GET /courses`, `GET /krs`, `GET /broadcasts`, atau endpoint Admin (`GET /users`, `POST /courses`). Contoh payload membuat broadcast (role `DOSEN`):
   ```json
   {
     "kode_mk": "TI501",
     "kelas": "A",
     "kategori": "RUANGAN",
     "judul": "Pindah Ruangan Kuliah",
     "isi_pesan": "Perkuliahan hari ini dipindahkan ke Lab 302."
   }
   ```
6. Untuk menguji lewat **Postman**, klik **Import** lalu masukkan URL `https://260pwsclassmu.vercel.app/openapi.json` dan pastikan variabel `baseUrl` bernilai `https://260pwsclassmu.vercel.app/api`.

---

## Deployment Vercel + Supabase

1. Hubungkan repository GitHub `0260_ClassMU_PWS` ke Vercel dan sambungkan database PostgreSQL **Supabase** (otomatis mengisi `POSTGRES_URL`) serta tambahkan `JWT_SECRET` pada Environment Variables.
2. Jalankan `docs/schema_supabase.sql` pada **SQL Editor** Supabase untuk membentuk 7 tabel (`users`, `admin`, `dosen`, `mahasiswa`, `matakuliah`, `krs`, `infobroadcast`), 3 View (`v_ringkasan_user`, `v_krs_mahasiswa`, `v_broadcast_lengkap`), 5 Stored Procedure, Function, dan Trigger.
3. Commit/push perubahan ke GitHub lalu redeploy. Express app diekspor sebagai handler fungsi pada `src/app.js` dan `api/index.js`.
4. Akses `https://260pwsclassmu.vercel.app/api-docs` dan `/openapi.json`. Server relatif `/api` membuat Swagger otomatis mengikuti domain yang sedang dibuka. Aset Swagger UI versi 5.36.0 dimuat dari jsDelivr CDN (membutuhkan koneksi internet) tanpa dependensi npm tambahan untuk Swagger.

---

## Fitur & Daftar Endpoint API

- **Authentication**: Register, Login, Access Token & Refresh Token JWT, Profil Aktif, dan FCM Token.
- **Authorization (RBAC)**: Hak akses berbasis role `ADMIN`, `DOSEN`, dan `MAHASISWA`.
- **Database Relasional (7 Entitas)**: `users`, `admin`, `dosen`, `mahasiswa`, `matakuliah`, `krs`, `infobroadcast`.
- **CRUDS Lengkap (>= 5 Fitur)** + File Upload Multer (<= 2 MB) + Real-time SSE:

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

## Requirement

- `docs/openapi.json`: OpenAPI 3.0.3, 35 operasi yang sesuai seluruh router Express, schema request/response, parameter path/query, status code, dan JWT `bearerAuth` security.
- `docs/swagger.js`: menyajikan Swagger UI (`/api-docs`) dan JSON OpenAPI (`/openapi.json`) sebagai route Express.
- `docs/schema_supabase.sql`: skema DDL lengkap 7 tabel PostgreSQL, 3 View, Stored Procedure, Function, dan Trigger untuk Supabase.
- `src/app.js` & `api/index.js`: memasang Swagger UI sebelum API routes, menyediakan fallback agar dokumentasi tetap aktif tanpa koneksi DB, serta mengekspor handler serverless untuk Vercel.
- `src/config/database.js`: mendukung `DATABASE_URL`, `POSTGRES_URL` (Supabase/Vercel) dengan sanitasi `sslmode` dan `dialectModule: pg`.
- `.env.example`: contoh konfigurasi environment tanpa credential asli.
- `tests/swagger.test.js`: smoke test Swagger/OpenAPI, parity 35 route Express, proteksi JWT, dan konfigurasi `POSTGRES_URL`. Jalankan `npm test`.
- `package.json`: mengarahkan `npm test` ke `node --test` untuk seluruh suite unit & smoke test.

---

## Batas Pengujian

- `npm test` menjalankan 19 test (unit test controller, domain validator, middleware JWT/RBAC, notifikasi, model Sequelize, serta smoke test Swagger/OpenAPI).
- Smoke test memeriksa HTTP 200 untuk `/api-docs` dan `/openapi.json`, kesesuaian 35 operasi dengan router Express, validitas `$ref` schema, proteksi JWT tanpa token (`401`), dan validasi login kosong (`400`) tanpa menyentuh database produksi.
- Folder `node_modules`, `.git`, `uploads/`, dan file `.env` asli sengaja tidak disertakan ke GitHub. Jangan mengunggah credential ke GitHub.

---

## Progress Pengembangan

- **Minggu 3 (3 Desember 2026)**: Inisialisasi proyek Express, skema PostgreSQL 3NF, middleware JWT/RBAC, dan endpoint dasar (`fa55238` s.d. `4ffeb51`).
- **Minggu 4 (11 Desember 2026)**: Pemisahan domain validators, repository, use cases, notifikasi FCM, serta unit testing awal (`391c198` s.d. `19b57e6`).
- **Minggu 5 (14–18 Desember 2026)**: Pembersihan nilai hardcoded, migrasi ORM Sequelize 7 tabel, dukungan Vercel (`api/index.js`, `vercel.json`), Multer upload, reaksi SSE, dan validasi kelas KRS (`df43c0f` s.d. `75f0508`).
- **UCP 3 PWS — Dokumentasi & Deployment (22 & 28 Desember 2026)**:
  - Penambahan spesifikasi OpenAPI 3.0.3 (35 operasi) dan Swagger UI (`/api-docs`, `/openapi.json`) serta smoke test parity (`52c8e64` s.d. `735ff83`).
  - Penambahan fallback Swagger lokal/serverless, perbaikan default export handler Vercel Express preset, sanitasi SSL `POSTGRES_URL` Supabase Pooler, ekspor `docs/schema_supabase.sql`, serta verifikasi live deployment di `https://260pwsclassmu.vercel.app` (`a20e38c` s.d. `f7a08eb`).

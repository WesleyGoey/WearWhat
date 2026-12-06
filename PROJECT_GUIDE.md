# WearWhat: Panduan Proyek dan Tugas AI

Dokumen ini untuk anggota tim yang mengerjakan bagian AI. Isinya: aplikasi ini apa, apa yang sudah jadi, apa yang belum, dan titik mana di kode yang harus diganti atau disambung dengan AI.

Terakhir diperbarui: 30 November 2026. Status kode: MVP tanpa AI. `flutter analyze` tanpa error, 6 test lulus.

Legenda: `[x]` sudah selesai, `[ ]` belum selesai, `[~]` sebagian atau belum terverifikasi (alasannya ditulis di sebelahnya).

---

## 1. Apa itu WearWhat

Aplikasi Flutter untuk mengatur lemari baju. Pengguna memotret bajunya, menyusun outfit, lalu menjadwalkan outfit ke kalender. Backend memakai Supabase (Auth, PostgreSQL, Storage). Target platform: Android dan iOS.

Tujuan akhirnya: aplikasi yang bertindak sebagai stylist. Ia mengenali baju dari foto, tahu warna kulit dan cuaca pengguna, lalu menyarankan outfit yang cocok.

### Visi tampilan baju (penting untuk AI)

Pengguna memotret baju, misalnya baju cokelat. Yang tampil di aplikasi **bukan foto aslinya**, tetapi **ilustrasi elemen baju** (vektor) dengan warna yang sama dengan baju itu, yaitu cokelat, dan ilustrasi itu **beranimasi**. Foto asli tetap disimpan sebagai bahan analisis AI, tetapi tidak jadi tampilan utama.

Artinya AI harus menjawab dua hal dari satu foto: **jenis baju** dan **warna baju**. Hasil keduanya dipakai untuk menggambar ilustrasi. Rinciannya ada di bagian 6, tugas AI-1 dan AI-5.

---

## 2. Cara menjalankan

Syarat: Flutter 3.50 atau lebih baru, dan project Supabase milik tim.

```bash
flutter pub get
flutter run --dart-define-from-file=env.json
```

`env.json` tidak masuk git. Salin dari `env.example.json`, isi `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, dan `OPENWEATHER_API_KEY` dari akun OpenWeather. Minta nilai Supabase ke Wesley, atau pakai project sendiri dengan menjalankan `supabase/schema.sql` di SQL Editor.

Pemeriksaan:

```bash
flutter analyze
flutter test
```

`flutter analyze` menampilkan sekitar 43 info `deprecated_member_use` untuk `package:flutter/material.dart`. Itu bukan error dan tidak memblokir build.

Catatan lingkungan Windows: jika proyek ada di drive `D:` dan pub cache di `C:`, build Android gagal dengan `this and base files have different roots`. Karena itu `android/gradle.properties` berisi `kotlin.incremental=false`. Jangan dihapus.

**Penting untuk rahasia:** nilai di `env.json` dibaca lewat `--dart-define` dan ikut terkompilasi ke dalam aplikasi. Publishable key Supabase memang boleh terlihat publik karena dilindungi RLS. Kunci OpenWeather juga dapat diekstrak dari aplikasi, jadi batasi penggunaan dan kuotanya; gunakan proxy server untuk menyembunyikannya di produksi. **Kunci API AI (OpenAI, Anthropic, Google, dan sejenisnya) harus tinggal di server**, misalnya Supabase Edge Function.

---

## 3. Arsitektur singkat

```
lib/
├── main.dart              Init Supabase, muat sesi, jalankan app
├── app/                   routes.dart, app_router.dart, session.dart
├── data/
│   ├── app_state.dart     State global (ChangeNotifier singleton)
│   ├── models.dart        ClothingItem, Outfit, UserProfile, enum
│   ├── mappers.dart       Model <-> baris tabel Supabase
│   ├── *_repository.dart  Akses tabel/Storage (wardrobe, outfit, profile)
│   ├── auth_service.dart  Login, daftar, logout
│   └── dummy_data.dart    Data contoh (hanya dipakai di Welcome screen)
├── screens/               auth, setup, home, wardrobe, add, calendar, profile
├── theme/                 Warna dan tipografi
└── widgets/               Komponen bersama (termasuk clothing_art.dart, live_camera.dart)
supabase/schema.sql        Tabel, RLS, bucket foto
```

Pola data: `AppState` menyimpan daftar baju, outfit, dan jadwal di memori. Perubahan langsung tampil di layar, lalu disimpan ke Supabase di belakang layar lewat `_sync()`. Tambah baju memakai `await` karena harus menunggu upload foto.

### Model data

`ClothingItem` (tabel `clothing_items`):

| Field | Tipe | Keterangan |
| --- | --- | --- |
| `id` | uuid | Dibuat di HP |
| `category` | enum | `top`, `bottom`, `outer`, `shoes`, `hat` |
| `color` | int (ARGB) | Disimpan sebagai `bigint`, dibaca dengan `Color(int)` |
| `seasons` | set enum | `spring`, `summer`, `autumn`, `winter`, `rainy` |
| `worn` | int | Berapa kali dipakai |
| `lastWorn` | DateTime? | Terakhir dipakai |
| `cooldown` | bool | Otomatis `true` setelah Mark as Worn |
| `photoPath` | String? | Lokasi foto di bucket `clothes`: `<user-id>/<id>.jpg` |
| `photoUrl` | String? | Signed URL sementara (7 hari), tidak disimpan di DB |

`Outfit` (tabel `outfits`): `id`, `name`, `items` (peta kategori ke id baju, disimpan sebagai jsonb), `lastWornOn`.

`UserProfile` (tabel `profiles`): `name`, `age`, `gender` (`male`, `female`, `preferNot`), `skinTone` (indeks 0 sampai 5 ke daftar `skinTones`: Fair, Light, Medium, Tan, Brown, Deep).

Jadwal kalender ada di tabel `plans` (user, tanggal, outfit).

Semua tabel dan bucket memakai RLS: tiap pengguna hanya bisa membaca dan mengubah datanya sendiri.

### Peta layar dan file

| Layar | File |
| --- | --- |
| Welcome, Login, Signup | `lib/screens/auth/` |
| Onboarding: Basic Info, Selfie intro, Selfie, Skin tone | `lib/screens/setup/` |
| Home (cuaca, outfit hari ini, outfit terbaru) | `lib/screens/home/home_screen.dart` |
| Wardrobe (Clothes, Outfits), detail baju dan outfit | `lib/screens/wardrobe/` |
| Tambah baju: foto, lalu review | `lib/screens/add/add_clothes_photo_screen.dart`, `add_clothes_review_screen.dart` |
| Buat outfit (kolom prompt AI) | `lib/screens/add/add_outfit_screen.dart` |
| Kalender (Day, Month) | `lib/screens/calendar/` |
| Profil dan edit profil | `lib/screens/profile/` |

---

## 4. Yang sudah selesai

### Akun dan data
- [x] Daftar, masuk, dan keluar dengan email dan password (Supabase Auth)
- [x] Sesi login tersimpan, aplikasi langsung masuk ke Home saat dibuka lagi
- [x] Onboarding: nama, umur, gender, lalu pilih skin tone manual
- [x] Edit profil
- [x] Skema database, RLS, dan bucket `clothes` sudah ada di project Supabase tim

### Fitur inti
- [x] Wardrobe: daftar baju dengan filter kategori, daftar outfit
- [x] Buat outfit manual dari baju yang ada, simpan, hapus
- [x] Kalender: tampilan Day dan Month, jadwalkan outfit ke tanggal
- [x] Mark as Worn: menambah hitungan, mengaktifkan cooldown, ada Undo
- [x] Home: outfit hari ini, outfit terbaru, tutorial pertama kali
- [x] Ilustrasi baju vektor `ClothingArt` dan `OutfitArt` (lihat bagian 5)

### Kamera
- [x] Pratinjau kamera langsung di dalam bingkai (paket `camera`) untuk Add Clothes dan Selfie
- [x] Flip kamera depan dan belakang, senter, ambil dari galeri (`image_picker`)
- [x] Foto baju diunggah ke Supabase Storage (sudah terbukti: file muncul di bucket)

### Lainnya
- [x] Tema gelap dan komponen UI bersama
- [x] Pesan error asli ditampilkan di mode debug saat gagal menyimpan baju

---

## 5. Yang belum selesai, termasuk masalah yang diketahui

### Masalah yang perlu dibereskan dulu
- [ ] **Simpan baju sering menampilkan "Could not save"** padahal foto sudah masuk ke Storage. Langkah setelah upload (membuat signed URL atau insert ke `clothing_items`) gagal, penyebabnya belum diketahui. Cara melacak: jalankan di mode debug, tekan Save, baca pesan merah `Could not save: ...`. Setelah itu cek apakah ada baris baru di `clothing_items`.
- [~] Simpan baju lengkap (foto, baris di tabel, dan tampil di Wardrobe setelah aplikasi dibuka ulang): **belum terverifikasi.** Upload foto ke Storage sudah terbukti, tetapi baris di `clothing_items` dan tampilnya di Wardrobe belum dipastikan.
- [ ] Kegagalan `_sync()` di `AppState` hanya menampilkan snackbar. State lokal tidak dikembalikan, jadi layar bisa berbeda dari server sampai aplikasi dibuka ulang.
- [ ] Signed URL foto berlaku 7 hari. Setelah itu foto tidak tampil sampai aplikasi dibuka ulang.
- [ ] Beberapa perubahan konfigurasi build belum di-commit: AGP 9.1.1 di `android/settings.gradle.kts`, `kotlin.incremental=false` di `android/gradle.properties`, dan folder `web/`. Putuskan bersama tim apakah ikut di-commit.
- [ ] Tombol flash di Add Clothes: senter hanya berfungsi di kamera belakang. Di kamera depan tidak ada efek.
- [ ] Login dan daftar dengan Google: tombolnya ada, tetapi hanya menampilkan "coming soon".

### Semua yang masih berupa data contoh
- [ ] Kartu cuaca di Home berisi nilai tetap: 29°, Sunny, Surabaya, "Light & breathable, linen or cotton today" (`home_screen.dart`, kelas `_WeatherCard`).
- [ ] Rekomendasi outfit hanya memilih acak (`_generate()` di `add_outfit_screen.dart`). Pesannya juga tetap: "Here's a breezy look for a sunny 29° day."
- [ ] Deteksi baju dari foto tidak ada. Pengguna memilih kategori dan warna sendiri di layar Review.
- [ ] Selfie tidak dianalisis dan **tidak disimpan**. Foto dibuang setelah shutter, dan skin tone dipilih manual.
- [ ] Wardrobe dan Item Detail masih menampilkan **foto asli** (`ItemImage`), bukan ilustrasi elemen baju.
- [ ] Ilustrasi baju belum beranimasi.

---

## 6. Tugas AI

Urutan pengerjaan yang disarankan: AI-4 (cuaca, paling mudah dan tidak butuh model), lalu AI-1 dan AI-5 (dikerjakan bersama karena saling bergantung), lalu AI-3, terakhir AI-2.

### Panduan arsitektur untuk semua tugas AI

Rekomendasi: panggil model AI dari **Supabase Edge Function**, bukan langsung dari aplikasi.

```
Aplikasi Flutter  ->  Edge Function (kunci AI ada di sini)  ->  Model AI
                  <-  JSON hasil                            <-
```

Alasannya: kunci API tidak bocor ke dalam aplikasi, dan pengguna wajib sudah login karena fungsi memeriksa token Supabase. Di Flutter, panggil dengan `supabase.functions.invoke('nama-fungsi', body: {...})`. Paket `supabase_flutter` sudah terpasang.

Alternatif untuk AI-1 dan AI-2: model di perangkat (on-device), misalnya TFLite. Keuntungannya gratis dan jalan tanpa internet. Kekurangannya perlu melatih atau mencari model sendiri, dan ukuran aplikasi bertambah. Putuskan bersama tim.

Aturan umum untuk semua tugas AI:
- Jawaban dari AI harus berupa JSON dengan bentuk tetap. Validasi di aplikasi: jika kategori atau warna tidak valid, jatuhkan ke nilai bawaan, jangan crash.
- Ada batas waktu (timeout) dan jalur gagal. Jika AI gagal, pengguna tetap bisa mengisi manual seperti sekarang. Jangan menghapus pemilihan manual.
- Tampilkan keadaan loading di layar yang memanggil AI.
- Jangan simpan foto wajah di server tanpa persetujuan pengguna (lihat AI-2).

---

### AI-1. Mengenali baju dari foto  `[ ]`

**Tujuan.** Setelah pengguna memotret baju, aplikasi menebak kategori, warna, dan musim, lalu mengisi layar Review otomatis.

**Input.** Byte JPEG foto baju. Foto dari kamera sudah dikecilkan: lebar maksimum 1080 piksel untuk galeri, dan resolusi `ResolutionPreset.high` untuk kamera.

**Output (JSON).**

```json
{
  "category": "top",
  "color": "#6B4226",
  "seasons": ["autumn", "winter"],
  "confidence": 0.92
}
```

- `category`: salah satu `top`, `bottom`, `outer`, `shoes`, `hat`. Persis sesuai nama enum `ClothingCategory`.
- `color`: warna dominan **baju saja**, bukan latar. Format hex `#RRGGBB`. Aplikasi mengubahnya menjadi `Color(0xFFRRGGBB)`.
- `seasons`: nol sampai tiga nilai dari `spring`, `summer`, `autumn`, `winter`, `rainy`.
- `confidence`: 0 sampai 1. Jika rendah (misalnya di bawah 0,6), tampilkan pilihan manual dan minta pengguna memeriksa.

**Tempat menyambung di kode.**
- `lib/screens/add/add_clothes_review_screen.dart`: ada komentar `shortcut: deteksi AI belum ada` dan label "AI COMING SOON". State `_category`, `_color`, dan `_seasons` saat ini terisi nilai bawaan. Panggil AI saat layar dibuka (byte foto ada di `ModalRoute.of(context)!.settings.arguments`), lalu isi ketiga state itu.
- Tidak perlu mengubah skema database untuk kategori, warna, dan musim, karena kolomnya sudah ada.

**Catatan teknis.**
- Warna harus dari baju, bukan latar atau tangan. Ada dua pendekatan: minta model menyebutkan warnanya, atau hapus latar dulu lalu hitung warna dominan sendiri dari piksel baju. Pendekatan kedua biasanya lebih akurat untuk warna.
- Cahaya foto memengaruhi warna. Pertimbangkan koreksi sederhana atau minta model memperkirakan warna asli kain.
- Foto asli tetap diunggah ke Storage (sudah jalan) agar bisa dianalisis ulang nanti.

**Kriteria selesai.**
- [ ] Foto baju cokelat menghasilkan kategori benar dan warna cokelat di layar Review tanpa pengguna menyentuh apa pun
- [ ] Pengguna bisa mengubah hasil AI secara manual sebelum Save
- [ ] Jika AI gagal atau lambat lebih dari batas waktu, layar Review tetap bisa dipakai manual
- [ ] Diuji dengan minimal 20 foto berbeda (kaos, kemeja, celana, sepatu, topi, jaket) dan akurasinya dicatat

---

### AI-5. Ilustrasi elemen baju sesuai warna, beranimasi  `[ ]`

**Tujuan.** Baju tampil sebagai ilustrasi vektor berwarna sama dengan baju asli, dan ilustrasi itu bergerak halus. Foto asli tidak lagi jadi tampilan utama.

**Yang sudah ada.**
- `lib/widgets/clothing_art.dart` sudah punya `ClothingArt(category, color, size)` yang menggambar ilustrasi lewat `CustomPainter`, dengan 5 bentuk dasar sesuai kategori, dan `OutfitArt` yang menyusunnya vertikal (topi, atasan atau outer, bawahan, sepatu).
- `ClothingArt` menerima `Color`, jadi hasil AI-1 bisa langsung dipakai.
- `lib/widgets/item_image.dart` (`ItemImage`) saat ini menampilkan **foto asli** bila ada, dan jatuh ke `ClothingArt` bila tidak ada.

**Yang perlu dikerjakan.**
1. **Ubah tampilan utama menjadi ilustrasi.** `ItemImage` dipakai di dua tempat: `wardrobe_screen.dart` (daftar Wardrobe, ukuran 70) dan `item_detail_screen.dart` (ukuran 200). Ubah supaya selalu menampilkan `ClothingArt` dengan `item.category` dan `item.color`. Foto asli boleh ditampilkan di Item Detail lewat tombol terpisah, misalnya "Lihat foto asli".
2. **Perkaya bentuk ilustrasi.** Lima bentuk dasar terlalu sederhana: semua `top` terlihat sama. Tambahkan jenis (subtype) supaya kaos, kemeja, hoodie, celana panjang, celana pendek, rok, sneakers, dan seterusnya punya bentuk berbeda. Ini butuh field baru, misalnya `subtype`, di `ClothingItem`, di `mappers.dart`, dan kolom baru `subtype text` di `clothing_items` (tambahkan lewat migrasi SQL). AI-1 lalu juga mengembalikan `subtype`.
3. **Tambahkan detail yang mengikuti warna.** Bayangan dan highlight dihitung dari warna dasar (lebih gelap dan lebih terang), supaya ilustrasi terlihat berbentuk. Pertimbangkan juga pola (polos, bergaris, kotak) jika AI-1 bisa mendeteksinya.
4. **Animasi.** Ide yang cocok dan murah: muncul dengan fade dan scale saat kartu tampil, warna berubah halus saat berganti (`TweenAnimationBuilder` dengan `ColorTween`), dan gerak ayun atau melayang pelan di Item Detail dan Home. Untuk animasi yang lebih kaya, pertimbangkan paket Rive atau Lottie. Animasi harus ringan: Wardrobe menampilkan banyak baju sekaligus, jadi jangan menjalankan animasi berat di setiap kartu.
5. **Pastikan konsisten.** Outfit (`OutfitArt`) di Home, Kalender, Wardrobe, dan detail outfit sudah memakai `ClothingArt`. Setelah bentuk dan animasi diperbarui, semua layar itu ikut berubah. Cek tiap layar.

**Kriteria selesai.**
- [ ] Foto baju cokelat menghasilkan ilustrasi baju cokelat di Wardrobe, Item Detail, dan outfit
- [ ] Bentuk ilustrasi berbeda untuk tiap jenis baju yang dikenali
- [ ] Ada animasi halus yang tidak membuat daftar Wardrobe patah-patah di HP biasa
- [ ] Baju lama yang belum punya `subtype` tetap tampil (pakai bentuk bawaan kategori)

---

### AI-2. Mendeteksi skin tone dari selfie  `[ ]`

**Tujuan.** Setelah selfie, aplikasi menebak skin tone pengguna dan memilihkannya di layar Skin Tone. Pengguna tetap bisa mengubahnya.

**Input.** Byte JPEG selfie dari kamera depan.

**Output (JSON).**

```json
{ "skinTone": 2, "confidence": 0.8 }
```

`skinTone` adalah indeks 0 sampai 5 ke daftar `skinTones` di `models.dart`: 0 Fair, 1 Light, 2 Medium, 3 Tan, 4 Brown, 5 Deep.

**Tempat menyambung di kode.**
- `lib/screens/setup/selfie_screen.dart`, fungsi `_capture()`. Saat ini `takePicture()` menghasilkan byte lalu langsung dibuang dan app lanjut ke Skin Tone. Kirim byte itu ke AI, lalu teruskan hasilnya ke `skin_tone_screen.dart` (lewat `arguments` rute) agar terpilih otomatis.
- Teks di layar sudah menyebut "AI reads your skin tone", jadi tampilannya sudah sesuai.

**Privasi.** Selfie adalah data wajah. Aturan yang disarankan:
- Hapus foto setelah dianalisis. Jangan simpan di server.
- Jika suatu saat foto ingin disimpan, buat bucket `selfies` yang private dengan policy per pengguna seperti `clothes`, tambah kolom `selfie_path` di `profiles`, dan minta persetujuan pengguna dengan jelas.

**Kriteria selesai.**
- [ ] Selfie menghasilkan skin tone yang terpilih otomatis, dan pengguna bisa mengubahnya
- [ ] Jika AI gagal, layar Skin Tone tetap bisa dipakai manual
- [ ] Selfie tidak tersimpan di server (atau ada persetujuan jelas bila disimpan)
- [ ] Diuji pada beberapa kondisi cahaya, karena cahaya sangat memengaruhi hasil

---

### AI-3. Rekomendasi outfit  `[ ]`

**Tujuan.** Di layar Buat Outfit, pengguna mengetik suasana atau acara (misalnya "kuliah santai", "wawancara"), lalu AI menyusun outfit dari baju yang ada di lemarinya.

**Input.**
- Teks bebas dari pengguna (boleh kosong)
- Daftar baju: `id`, `category`, `color`, `seasons`, `cooldown`, `worn`, `lastWorn` (dan `subtype` jika sudah ada)
- Skin tone pengguna (`UserProfile.skinTone`)
- Cuaca hari itu (dari AI-4)
- Tanggal

**Output (JSON).**

```json
{
  "items": { "top": "<id baju>", "bottom": "<id baju>", "shoes": "<id baju>", "hat": "<id baju>" },
  "message": "Kaos putih dan celana krem, pas untuk cuaca panas."
}
```

`items` adalah peta kategori ke **id baju yang benar-benar ada** di lemari pengguna. Validasi di aplikasi: abaikan id yang tidak ada, jangan pernah menampilkan id karangan.

**Aturan yang harus dipenuhi.**
- Jangan pilih baju yang `cooldown == true` (baru dipakai).
- Cocokkan dengan musim dan cuaca (hujan: hindari kain tipis dan sepatu kanvas, panas: hindari outer tebal).
- Padukan warna yang serasi, dan pertimbangkan skin tone.
- Minimal 2 item, sesuai aturan di `_save()` ("Pick at least 2 items").
- Jika lemari kosong atau item kurang, jawab dengan pesan yang membantu, bukan error.

**Tempat menyambung di kode.**
- `lib/screens/add/add_outfit_screen.dart`, fungsi `_generate()`. Saat ini memilih acak dan memakai pesan tetap. Ganti isinya dengan panggilan AI, isi `_selected` dari `items`, dan isi `_aiMessage` dari `message`. Kolom prompt `_prompt` sudah ada.
- Tombol Regenerate memanggil fungsi yang sama.

**Kriteria selesai.**
- [ ] Prompt kosong dan prompt berisi acara sama-sama menghasilkan outfit yang masuk akal
- [ ] Tidak ada baju cooldown yang terpilih
- [ ] Hanya id baju yang ada di lemari yang dipakai
- [ ] Pesan AI menjelaskan alasan pilihan, bukan teks tetap
- [ ] Jika AI gagal, kembali ke pemilihan manual (atau acak seperti sekarang)

---

### AI-4. Cuaca asli  `[ ]`

Bagian ini tidak butuh model AI, tetapi hasilnya dipakai AI-3 dan perlu dikerjakan lebih dulu.

**Tujuan.** Kartu cuaca di Home menampilkan cuaca sungguhan di lokasi pengguna.

**Saran.** Open-Meteo (gratis, tanpa kunci API) dan paket `geolocator` untuk lokasi. Minta izin lokasi dengan jelas. Jika izin ditolak, sediakan pilihan kota manual.

**Data yang dibutuhkan.** Suhu, kondisi (cerah, berawan, hujan), dan nama kota.

**Tempat menyambung di kode.**
- `lib/screens/home/home_screen.dart`, kelas `_WeatherCard`. Teks `29°`, `Sunny`, `Surabaya`, label musim `Summer`, dan tips pakaian masih nilai tetap.
- Hasil cuaca juga masuk sebagai input AI-3 dan bisa dipakai untuk menentukan musim.
- Simpan hasil di `AppState` (atau layanan terpisah) dan cache beberapa menit agar tidak memanggil API di setiap rebuild.

**Kriteria selesai.**
- [ ] Kartu cuaca menampilkan data nyata dan kota yang benar
- [ ] Jika offline atau izin lokasi ditolak, ada tampilan cadangan yang jelas, bukan angka palsu
- [ ] Tips pakaian mengikuti cuaca nyata

---

## 7. Konvensi kode

- Komentar dalam bahasa Indonesia. Bagian yang sengaja disederhanakan ditandai `shortcut:` diikuti batas dan kapan harus diganti. Cari dengan `grep -rn "shortcut:" lib`.
- Pola data: UI memanggil `AppState`, `AppState` memanggil repository, repository memanggil Supabase. Jangan memanggil Supabase langsung dari layar.
- Nama kolom database sama dengan di `supabase/schema.sql`. Perubahan skema ditulis ulang di file itu dan dijalankan ulang (isinya aman dijalankan berulang).
- Jangan commit `env.json`.
- Sebelum push: `flutter analyze` dan `flutter test` harus bersih dari error.

---

## 8. Hal yang perlu dikonfirmasi tim

Hal-hal ini saya asumsikan saat menulis dokumen. Koreksi bila tidak sesuai:

1. Tampilan baju di aplikasi memang **ilustrasi vektor** (bukan foto), dengan foto asli hanya sebagai bahan analisis. Foto boleh ditampilkan opsional di Item Detail.
2. Animasi dikerjakan dengan Flutter bawaan lebih dulu (tanpa Rive atau Lottie), kecuali tim memutuskan lain.
3. Model AI dipanggil lewat Supabase Edge Function. Model mana yang dipakai (hosted atau on-device) dan siapa yang menanggung biayanya belum ditentukan.
4. Selfie tidak disimpan di server.
5. Cuaca memakai Open-Meteo dan lokasi dari HP.

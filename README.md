# AnstheLabel Mobile App

Aplikasi Flutter resmi untuk **AnstheLabel**, terhubung ke Laravel API yang sudah ada di repo utama (`routes/api.php` → prefix `/api/v1`).

Desain mengikuti bahasa visual website: warna primer `#560024` (marun), aksen `#A65A6A`, latar lembut `#FBE9EB`/`#F4D6CC`, tipografi **Montserrat**.

---

## Fitur

- **Beranda** — hero banner otomatis, best product, new arrival carousel, brand story.
- **Katalog** — pencarian, filter (kategori, bahan, warna, ukuran, rentang harga, stok, best product), sortir, pagination.
- **Detail produk** — galeri foto, pilih warna & ukuran, kuantitas, tombol add-to-cart persisten.
- **Coba Warna** — hijab 3D di wajah pelanggan lewat kamera depan, warnanya bisa diganti langsung (14 produk hijab, Android).
- **Keranjang** — persist ke `SharedPreferences`, edit kuantitas, hapus item.
- **Checkout** — form pengiriman, pilih ekspedisi & metode pembayaran, validasi voucher, ringkasan total realtime.
- **Konfirmasi pesanan** — invoice + instruksi transfer + tombol copy nomor rekening.
- **Detail transaksi** — timeline status, item, upload bukti pembayaran, batalkan pesanan.
- **Riwayat pesanan** — cari via email, atau langsung tempel kode invoice.

## Struktur

```
lib/
├── main.dart
├── theme/          # AppTheme, AppColors (palet brand)
├── models/         # Product, ProductDetail, FilterOptions, CartItem, Checkout, Transaction
├── services/       # ApiClient + ProductService, CheckoutService, TransactionService, TryOnService (DeepAR)
├── providers/      # CartProvider, CustomerProvider (SharedPreferences)
├── screens/        # Home, Collection, ProductDetail, TryOn, Cart, Checkout, OrderSuccess, TransactionDetail, TransactionHistory
├── widgets/        # brand_buttons, product_card, section_header, quantity_selector, color_swatch, size_chip, brand_logo, loading_placeholders
└── utils/          # currency (id_ID Rupiah), env (base URL), hex_color
assets/effects/     # effect DeepAR: satu file per produk hijab, penutup rambut, dan gambar cahaya ruangan
ar_assets/          # model 3D katalog, tidak ikut dibundel
test/               # tes Coba Warna
```

Sisi Android dari Coba Warna ada di `TryOnPlugin.kt` dan `TryOnSession.kt`, di folder yang sama dengan `MainActivity.kt`.

## Menjalankan

Folder `android/` sudah ada di repo (paket `id.my.ansthelabel.ansthelabel`, izin internet untuk build rilis). Platform lain (`ios/`, `web/`, dst.) belum ada; hasilkan dengan `flutter create --platforms=<platform> .` jika diperlukan.

```bash
flutter pub get
flutter run                     # memakai server production https://ansthelabel.my.id
flutter build apk --release     # APK di build/app/outputs/flutter-apk/app-release.apk
```

APK itu berukuran sekitar 130 MB karena memuat pustaka DeepAR untuk semua jenis prosesor. Untuk dibagikan langsung, buat satu APK per jenis prosesor. `app-arm64-v8a-release.apk` (sekitar 65 MB) cocok untuk hampir semua ponsel sekarang, `app-armeabi-v7a-release.apk` untuk ponsel lama 32-bit:

```bash
flutter build apk --release --split-per-abi
```

Untuk Play Store pakai `flutter build appbundle --release`. Play Store sendiri yang mengirim bagian yang cocok ke tiap ponsel.

APK rilis saat ini masih ditandatangani dengan kunci debug: cukup untuk uji coba, belum untuk Play Store.

Secara default aplikasi terhubung ke server production `https://ansthelabel.my.id`. Untuk memakai server lain (misalnya Laravel lokal), tambahkan `API_BASE_URL` saat menjalankan:

```bash
flutter run --dart-define=API_BASE_URL=http://localhost:8000
```

### Konfigurasi API

- Semua endpoint mengarah ke `${API_BASE_URL}/api/v1/...` — dikendalikan di `lib/utils/env.dart`.
- Model & service sudah 1:1 dengan controller Laravel:
  - `GET /products`, `/products/best`, `/products/filters`, `/products/{id}`
  - `GET /checkout-dependencies`; `POST /checkout/validate-voucher`, `/checkout/calculate`, `/checkout`
  - `GET /transactions`, `/transactions/{invoice}`; `POST .../upload-payment`, `.../cancel`

### Dependency

- `provider` (state), `shared_preferences` (persist cart & customer info)
- `http` (REST), `http_parser` (multipart), `image_picker` (bukti bayar)
- `cached_network_image` (foto produk), `google_fonts` (Montserrat), `intl` (format Rupiah)
- Android: DeepAR SDK dan CameraX (Coba Warna), diatur di `android/app/build.gradle.kts`

## Coba Warna (DeepAR)

Di halaman produk hijab ada tombol **Coba Warna**. Kamera depan terbuka, hijab produk itu terpasang di wajah pelanggan, dan warnanya berganti begitu warna lain dipilih. **Pilih Warna Ini** membawa pilihannya kembali ke halaman produk.

Fitur ini memakai [DeepAR](https://www.deepar.ai), SDK berbayar dengan kuota gratis. Tanpa kunci lisensi aplikasi tetap berjalan seperti biasa, hanya tombolnya tidak muncul.

### Memasang kunci lisensi

1. Buat akun di [developer.deepar.ai](https://developer.deepar.ai/signup), buka **Projects → + New Project**, dan biarkan penggeser **Users per month** di 10 untuk paket gratis.
2. Di proyek itu tekan **+ ADD APP** pada baris **Android App**, isi App ID `id.my.ansthelabel.ansthelabel`, tekan **Continue**, lalu **Copy SDK Key**.
3. Salin contoh berkasnya dan isi kuncinya di baris `licenseKey=`:

   ```bash
   cp android/deepar.properties.example android/deepar.properties
   ```

4. Build ulang aplikasinya, hot reload saja tidak cukup.

`android/deepar.properties` sengaja tidak ikut ke GitHub: repo ini publik dan kuncinya rahasia. Simpan salinannya di tempat aman, karena setiap komputer yang membuat APK memerlukannya.

Paket gratis ditujukan untuk uji coba: sampai 10 pengguna aktif per bulan, dengan watermark DeepAR di gambarnya. Paket berbayar mulai dari $25 per bulan untuk 1.000 pengguna, lihat [halaman harga DeepAR](https://docs.deepar.ai/deepar-sdk/pricing).

### Sebelum rilis ke Play Store

Di formulir **Keamanan data**, isi sesuai cara kerja DeepAR: gambar kamera diproses di ponsel dan tidak dikirim ke mana pun, tetapi DeepAR mencatat App ID, resolusi layar, versi Android, sebuah nomor acak, dan tanggal akses untuk menghitung jumlah pengguna ([penjelasan DeepAR](https://docs.deepar.ai/deepar-sdk/specification/info-collection)).

### Menambah warna atau produk

- **Warna baru** tidak perlu apa-apa di aplikasi. Warna diambil dari `kode_hex` di database.
- **Produk hijab baru** memerlukan satu effect dari [DeepAR Studio](https://docs.deepar.ai/deepar-studio/getting-started/install) (gratis, Windows dan Mac), disimpan sebagai `assets/effects/hijab_<id produk, dua angka>.deepar`. Di dalamnya node kain harus bernama `Hijab_<id produk, dua angka>` dan memakai shader **PBR glTF**, karena aplikasi mengganti parameter `u_diffuse` di node itu. Cahaya untuk kainnya diambil dari `assets/effects/room_light.png`, bukan dari effect. Gambar itu hanya boleh berisi hitam dan putih murni ([alasannya](ar_assets/katalog/README.md#hijab-di-deepar-studio)). Paling mudah mulai dari effect yang sudah ada: buka lewat **File → Import Effect**.
- Produk 11, 12, 15, dan 16 di foto katalog dimasukkan ke dalam kerah. DeepAR hanya mengikuti kepala, bukan baju, jadi di kamera keempatnya memakai bentuk yang menutup leher, seperti produk 1, 3, 3, dan 14.

### Kalau ada masalah

| Gejala | Penyebab |
| --- | --- |
| Tombol tidak muncul | Kunci belum diisi (saat `flutter run`, ini tercetak di log), produknya belum punya effect, atau warnanya belum punya `kode_hex`. |
| "Licence check failed" | Kunci salah, atau App ID di DeepAR bukan `id.my.ansthelabel.ansthelabel`. |
| Warna tidak berubah | Nama node atau shader di effect tidak sesuai dengan ketentuan di atas. |
| Rambut masih terlihat di luar hijab | Rambut dicat dengan warna latar di sekitarnya oleh effect kedua, `hair_cover.deepar`. Rambut yang warnanya mirip latar atau jauh dari tepi hijab bisa lolos. Paling rapi di depan dinding polos. |
| Latar di samping hijab tampak buram, atau gambarnya tersendat di ponsel lama | Efek samping penutup rambut itu. Untuk mematikannya, hapus panggilan `coverHair()` di fungsi `onFrame`, `TryOnSession.kt`. |
| Hijab terlalu terang atau gelap dibanding wajah | Sesuaikan `ROOM_LIGHT` (kekuatan cahaya) atau `NORMAL_PIXEL` (terang kamera yang dianggap normal) di `TryOnSession.kt`. |

## Catatan

- Cart tersimpan lokal di device, tidak perlu login.
- Riwayat pesanan diminta by email (endpoint API-nya memang keyed by email).
- Upload bukti bayar pakai `image_picker` dari galeri (2 MB, jpeg/png sesuai validasi backend).

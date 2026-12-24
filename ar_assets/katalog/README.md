# Katalog 3D AnstheLabel

Satu model 3D untuk setiap produk di katalog (18 produk, 65 pilihan warna) untuk fitur "Coba Warna".
Ke-14 hijabnya sudah menjadi effect DeepAR di `assets/effects/` dan dipakai aplikasi. Pakaiannya belum
dipakai. File di folder ini sendiri tidak ikut dibundel oleh Flutter.

![Semua produk](preview_katalog.jpg)

| File | Isi |
|---|---|
| `katalog_viewer.html` | Pratinjau semua produk dan warnanya, buka di browser (tidak perlu internet) |
| `hijab/*.glb` | 14 hijab untuk DeepAR atau Lens Studio, satuan sentimeter |
| `hijab/kepala_occluder.glb` | Kepala tak terlihat supaya sisi belakang hijab tertutup wajah pengguna |
| `pakaian/*.fbx` | 4 pakaian untuk Lens Studio, satuan sentimeter, tekstur sudah di dalam file |
| `pakaian/*.glb` | Pakaian yang sama dalam meter, untuk penampil 3D biasa |
| `manifest.json` | Hubungan `produk_id` ke file, node, material, dan `kode_hex` |

Setiap model paling banyak 7.972 segitiga, dengan satu material dan dua tekstur (warna 1024 atau 2048 px, normal 2048 px).

## Daftar model

Kolom Dasar menunjukkan sumber bentuknya:

- **foto**: gaya pakai mengikuti foto produk di katalog.
- **foto kain**: foto hanya memperlihatkan kain terlipat, jadi cara pakainya contoh.
- **contoh**: foto di katalog belum menampilkan barang aslinya, jadi bentuk dan motif dibuat dari nama dan deskripsi.
  Khusus produk 2, motif garis daunnya mengikuti hijab yang dipakai di foto produk 9.

| ID | Produk | File | Bentuk | Dasar |
|---|---|---|---|---|
| 1 | Scarf Hijab Polos | `01_scarf_hijab_polos` | Ujung disilang ke kedua bahu | contoh |
| 2 | Scarf Hijab Motif | `02_scarf_hijab_motif` | Tertutup di depan, ujung terurai, motif garis daun | contoh |
| 3 | Pashmina Polos | `03_pashmina_polos` | Menutup dada, ujung ke belakang bahu | contoh |
| 4 | Pashmina Motif | `04_pashmina_motif` | Panel depan lebar, disemat di bahu, motif abstrak | contoh |
| 5 | Bergo Polos | `05_bergo_polos` | Bergo dengan pet | contoh |
| 6 | Bergo Motif | `06_bergo_motif` | Bergo dengan pet, motif bunga kecil | contoh |
| 7 | Sleveless Round Neck | `07_sleveless_round_neck` | Tanpa lengan, leher bulat | contoh |
| 8 | Sleveless Turtle Neck | `08_sleveless_turtle_neck` | Tanpa lengan, kerah tinggi dilipat | contoh |
| 9 | Kutton Strip Knitwear | `09_kutton_strip_knitwear` | Lengan panjang, garis tone on tone, manset rib | contoh |
| 10 | Savana Cardigan | `10_savana_cardigan` | Longgar, bukaan depan, saku tempel, 4 kancing | contoh |
| 11 | Hijab Segi Empat Coklat | `11_hijab_segi_empat_coklat` | Dimasukkan ke dalam kerah baju | foto |
| 12 | Pashmina Rayon Bamboo Tencel | `12_pashmina_rayon_bamboo_tencel` | Dimasukkan ke dalam kerah baju | foto |
| 13 | Pashmina Rayon Cooltech | `13_pashmina_rayon_cooltech` | Panel panjang di satu bahu | foto |
| 14 | Pashmina Kaos Oval | `14_pashmina_kaos_oval` | Ujung oval di satu bahu | foto |
| 15 | Pashmina Viscose Modal | `15_pashmina_viscose_modal` | Dimasukkan ke dalam kerah baju | foto |
| 16 | Pashmina Instant Oval Tencel | `16_pashmina_instant_oval_tencel` | Dimasukkan ke dalam kerah baju | foto |
| 17 | Segi Empat Paris Jadul | `17_segi_empat_paris_jadul` | Satu ujung ke bahu, satu di depan | foto kain |
| 18 | Segi Empat Syarifa Basic Square Premium | `18_segi_empat_syarifa_basic_square_premium` | Menutup dada penuh | foto kain |

## Warna

Tekstur dasar berwarna putih dengan bayangan lipatan, jadi satu model cukup untuk semua warna:
kalikan `kode_hex` ke warna dasar material. Motif ikut berubah dalam nada yang sama.

- Hitam murni (`#000000`) menghilangkan lipatan di file `.glb`. Pakai sekitar `#1C1C1C`. Effect DeepAR tidak
  memerlukan ini, karena kainnya tetap memantulkan cahaya.
- `kode_hex` di database perlu dicocokkan dengan kain asli. Contohnya Cokelat Tua `#A52A2A` tampil merah bata.

## Hijab di DeepAR Studio

Effect yang dipakai aplikasi ada di `assets/effects/`, satu file per produk. Isinya:

| Node | Isi |
|---|---|
| `Wajah_Occluder` | Permukaan wajah tak terlihat supaya kain di belakangnya tidak menutup dahi, pipi, dan dagu. Shader Unlit Color, Color Write dan Alpha Write mati |
| `Bayangan_Kiri`, `Bayangan_Kanan` | Bayangan lembut hijab di dahi, pipi, dan dagu. Shader Unlit Texture Color, blend mode alpha. Saat kepala menoleh, skrip `gerak.js` memudarkan bayangan di pipi yang menjauh dari kamera |
| `Rangka` | Lima tulang dari kepala sampai badan. Saat kepala menoleh, skrip `gerak.js` menahan bagian bawah hijab di bahu, lalu sedikit memperbesar dan menggeser hijabnya supaya pipi tetap tertutup |
| `Badan_Occluder` | Leher, badan, dan lengan tak terlihat, menutup sisi belakang hijab. Material sama dengan `Wajah_Occluder` |
| `Hijab_01` dan seterusnya | Kainnya, dengan lapisan teduh di balik tepi wajah dan dagu supaya tidak ada celah saat menoleh. Shader PBR glTF, culling mati |

Kainnya punya tiga tekstur: `motif` (motif atau variasi warna benang, abu-abu supaya bisa diwarnai), `serat`
(serat dan kerutan halus, sesuai jenis kainnya), dan `bayang` (bayangan lipatan dan jahitan tepi). `motif` dan `serat`
memakai koordinat tekstur kedua (`a_texcoord1`), yang mengikuti panjang kain di kepala. Karena itu motifnya tidak melar
di dahi dan tidak memipih di pipi. Motif nomor 4 digeser supaya bagian polosnya jatuh di dahi.

Bentuknya lebih halus daripada `.glb` di folder ini, sampai 28 ribu segitiga, dan tepi wajahnya disesuaikan dengan
pelacakan DeepAR. Bagian kepalanya sekitar 1 cm lebih lebar supaya ada ruang untuk rambut. Lipatan dari pipi ke atas dan
belakang kepala meniru foto produk toko, sedangkan dahinya halus. Lipatan nomor 2, 3, 4, 12, 15, dan 17 di dada dibuat
ulang: kainnya jatuh di atas baju longgar dan terkumpul di jepitan, tidak menempel.

DeepAR hanya mengikuti kepala, bukan baju. Karena itu produk 11, 12, 15, dan 16, yang di katalog dimasukkan ke dalam
kerah, di dalam effect memakai bentuk yang menutup leher: nomor 11 seperti nomor 1, nomor 12 dan 15 mirip nomor 3,
dan nomor 16 seperti nomor 14.

Membuat effect untuk produk baru:

1. Buka effect yang bentuknya paling mirip lewat **File → Import Effect**.
2. Ganti tekstur `motif` kalau motifnya lain. Tekstur ini berulang setiap 40 cm (kain polos: 12 cm).
3. Beri nama node kainnya `Hijab_<id produk, dua angka>`.
4. Ekspor ke `assets/effects/hijab_<id produk, dua angka>.deepar`.

Aplikasi mengganti warna lewat component `MeshRenderer`, parameter `u_diffuse`, dalam nilai linear (bukan sRGB). Cahayanya
`assets/effects/room_light.png`, gambar ruangan 360 derajat buatan sendiri, dengan kekuatan 2,6. Terang tiap arah
ditentukan oleh besar titik putihnya, bukan oleh warna abu-abu. Pakai hanya hitam dan putih murni di gambar ini: DeepAR
di Android menganggap abu-abu jauh lebih terang daripada pratinjau Studio, sehingga kain tampak menyala dan lipatannya
hilang.

### Penutup rambut

`assets/effects/hair_cover.deepar` berjalan bersama effect hijab, di slot `hair`, dan dimuat setelah hijabnya tampil.
Isinya empat pass gambar kecil dan satu bidang di sekitar kepala, semuanya dengan shader buatan sendiri:

1. Warna latar yang jauh dari kepala dikumpulkan dan diburamkan.
2. Bagian di samping dan di atas hijab yang jauh lebih gelap daripada latar itu, atau warnanya sangat berbeda, dianggap
   rambut kalau tersambung sampai ke tepi hijab.
3. Bagian itu dicat dengan warna latar. Hijab dan wajah tidak disentuh.

DeepAR punya pengenal rambut, tetapi hanya untuk iOS. Pengenal orangnya jalan di Android, tetapi terlalu berat untuk
ponsel murah. Kelemahan cara ini: latar yang ramai tepat di samping hijab menjadi sedikit buram.

## Pakaian di Lens Studio

DeepAR hanya melacak wajah, jadi pakaian memakai Lens Studio dan Camera Kit.

1. Tambahkan Full Body Mesh, lalu isi External Mesh dengan file `.fbx`.
2. External Mesh Pose: A-Pose. Matching Mode: Proximity.
3. Untuk sweater dan kardigan (09, 10), naikkan External Mesh Max Distance dan Max Count,
   dan matikan Left/Right Hand Geometry.
4. Hijab juga bisa dipakai di sini. Biarkan "Convert meters to centimeters" mati karena filenya sudah sentimeter.

## Yang sudah dan belum diuji

Sudah: format glTF, ukuran, occluder tidak menembus kain, wajah tidak tertutup kain, dan pakaian tidak menembus
tubuh acuan A-Pose dari Snap. Ke-14 effect hijab juga sudah dilihat di mesin DeepAR (pratinjau Studio) pada manekin
yang menoleh, dan penutup rambutnya pada manekin berambut panjang. Versi sebelumnya sudah dicoba di ponsel (produk 3
dan 4); dari situ cahaya, lipatan, motif, dan rambut di luar hijab diperbaiki.
Belum: versi terakhir ini di ponsel, termasuk kelancaran penutup rambut di ponsel murah, dan pakaian di Lens Studio.

Kepala occluder dan manekin di penampil dibuat dari Human Base Meshes milik Blender (CC0). Tidak ada mesh milik DeepAR
atau Snap di folder ini.

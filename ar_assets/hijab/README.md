# Aset 3D hijab untuk SDK AR

Model contoh pertama: hijab instan/bergo polos. Fitur "Coba Warna" di aplikasi memakai model di
[`ar_assets/katalog/`](../katalog/README.md), bukan yang ini. Tidak ikut dibundel oleh Flutter.

| File | Untuk |
|---|---|
| `deepar/*_cm.glb` | DeepAR Studio (satuan sentimeter) |
| `standard/*.glb` | Lens Studio (satuan meter, nyalakan "Convert meters to centimeters") |
| `standard/*.fbx` + PNG | Alternatif untuk alat yang memakai FBX |
| `source/hijab_source.blend` | Sumber yang bisa diedit di Blender |
| `hijab_viewer.html` | Pratinjau 3D, buka di browser |

- Hijab 6.880 segitiga, occluder 1.800. Tekstur 1024 x 1024.
- Base color putih dengan bayangan lipatan, jadi warna produk (`kode_hex`) cukup dikalikan di material.
- Posisi dan ukuran mengikuti kepala referensi DeepAR. Di SDK lain posisinya perlu disesuaikan.

## Memasang di DeepAR Studio
1. Impor `hijab_cm.glb` dan `head_occluder_cm.glb`, lalu tempatkan keduanya di bawah node yang mengikuti kepala.
2. Material `Occluder`: pakai shader Unlit Color, matikan Color Write dan Alpha Write.
3. Material `HijabFabric`: matikan culling supaya sisi dalam kain terlihat.
4. Uji di preview, lalu ekspor effect.
5. Dari aplikasi, warna diganti lewat component `MeshRenderer`. Dengan shader Unlit Texture Color nama
   parameternya `u_color`.

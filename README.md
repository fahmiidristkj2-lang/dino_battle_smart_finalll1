# Dino Battle Smart (Godot 4.3+)

Menjalankan: Godot 4.3+ -> Import -> `project.godot` -> F5. (Saat pertama dibuka Godot akan meng-import aset baru, tunggu sebentar.)

## Fitur
- **Menu utama**: ikon ≡ (kanan atas) berisi Tutorial & Exit. Gem tampil di atas tengah agak ke kanan.
- **Pause dalam game**: ikon || -> Restart, Lanjut, Exit (ke menu utama). Restart/Lanjut/awal match = hitung mundur 3 detik.
- **Buff & nerf lama dihapus.** Gantinya: sistem elemen (lihat bawah).
- **Stage**: 50 stage x 10 match. Match terbuka berurutan. Stage berikutnya terbuka bila stage sebelumnya punya >= 25 bintang (maks 30).
  - Bintang per menang: 0 salah = 3, 1-3 salah = 2, 4+ salah = 1. Bintang dihitung saat match berakhir; mengulang match hanya menambah bintang yang belum didapat.
  - Gem per menang: (10 + nomor stage) + 6 per bintang baru. Mengulang tanpa bintang baru = separuh.
  - Match ke-10 tiap stage = BOSS. Musuh makin kuat tiap level.
- **Latar**: 50 latar stage (semua berbeda, 10 elemen x 5 stage) + 16 latar shop (basic/special/epic/legend).
- **Skin**: 20 skin (basic/special/epic/legend), tiap skin punya elemen, karisma (pasif) dan ultimate sendiri. Banyak yang seram (mata merah menyala). **Mo Zun - Kultivator Iblis** (tema demonic) sudah dimiliki dari awal. Kultivator lain: Xue Sha, Yin Hun, Hei Long (Kaisar Naga Hitam), Lei Tian.
- **Persiapan**: lihat semua skin & latar (yang belum dibeli tampil gelap + gembok), pakai yang dimiliki. **Shop**: beli pakai gem.
- **Elemen**: skin KUAT (x1.2) di latar elemen sama, LEMAH (x0.8) di latar elemen berlawanan. Pasangan: Api-Air, Tanah-Angin, Petir-Es, Hutan-Racun, Cahaya-Gelap. Di mode Stage, latar mengikuti stage (pilih skin yang cocok!). Latar pilihan dipakai di Multiplayer & Tutorial.
- **Simpan progres** otomatis di `user://dino_battle_save.json` (bintang, gem, skin, latar, nama, waktu login).
- **Multiplayer** 2 perangkat di jaringan yang sama (hotspot HP): satu "BUAT ROOM" (IP ditampilkan), satu "GABUNG ROOM" (room otomatis terdeteksi, atau ketik IP). Port UDP 24680 (game) dan 24681 (penemuan room). Lockstep: kedua perangkat menjalankan simulasi yang sama dari seed yang sama.
- **Tutorial**: pertandingan berpemandu melawan Ziota (lemah).

## Android
Export preset Android: aktifkan izin **Internet** (dan **Access Network State**) agar multiplayer jalan. Orientasi sudah landscape.

## Mengubah isi
- Keseimbangan: konstanta di atas `main.gd`. Skin/latar/harga/stage: `game_data.gd`. Soal: `questions.gd`.
- Sprite skin dibuat dari recolor dino1/dino2 oleh `tools/bake_skins.py`; latar oleh `tools/gen_backgrounds.py` (jalankan ulang bila diubah, butuh Pillow + numpy).

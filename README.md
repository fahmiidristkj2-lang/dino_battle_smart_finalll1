# Dino Battle Smart (Godot 4.x)

Menjalankan: Godot 4.3+ -> Import -> `project.godot` -> F5.

Aturan singkat
- Nama pemain diisi di menu. Musuh selalu bernama Ziota dan memakai dino yang tidak kamu pilih.
- Tiap giliran menyerang: jawab soal (30 dtk). Benar -> pilih Serang Biasa / Terkam / Bertahan / Pulihkan HP.
  Salah atau waktu habis -> bertahan otomatis (MP +8).
- Benar beruntun 4x -> LASER ultimate (MP 10, memulihkan sedikit HP). Salah beruntun 3x -> Ziota langsung menembakkan LASER.
- HP 10.000 untuk kedua dino. Peta acak: Gurun (Mountra BUFF, Tyran NERF), Hutan (Tyran BUFF, Mountra NERF), Rawa netral.
  BUFF: serang, pulih HP, pulih MP x1.25 dan waktu +10 dtk. NERF: x0.75 dan waktu -10 dtk.
- Tombol keyboard 1-4 bisa dipakai untuk menjawab soal dan memilih aksi.

Mengubah keseimbangan: konstanta di bagian atas `main.gd`. Menambah soal: `questions.gd` (jawaban benar selalu ditulis di posisi pertama, diacak otomatis).

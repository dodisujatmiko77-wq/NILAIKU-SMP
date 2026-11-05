# Percobaan Tampilan 2.0 (belum dipakai resmi)

Cabang `percobaan-tampilan` berisi uji coba tampilan baru NilaiKu SMP. Aplikasi resmi tetap
versi 1.83 di cabang `main`.

- `NilaiKu-SMP-Percobaan-2.0.html`: berkas tunggal yang dapat dibuka langsung di peramban.
  Memakai **data contoh** (fiktif) di memori dan tidak terhubung ke database sekolah.
  Masuk lewat tombol "🧪 Percobaan" di pojok kiri bawah (Admin, Guru, Kepala Sekolah).
- `demo-fake.js`: backend tiruan beserta data contoh.
- `demo-bar.js`: bilah mode percobaan.
- `build_demo.py`: merakit berkas percobaan dari `index.html` cabang ini.

Bila tampilan disetujui, perubahan `index.html` di cabang ini dipindahkan ke `main` sebagai versi baru.
Bila tidak disetujui, cabang ini cukup ditinggalkan.

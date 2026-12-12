# NilaiKu SMP

Sistem Penilaian & Rapor Kurikulum Merdeka untuk **UPT SMPN 1 Baradatu**.
Dikembangkan dan dirancang oleh **Dodi Sujatmiko**.

- Aplikasi: https://nilaiku-smpn1baradatu.netlify.app/
- Versi: **2.0.18** (Desember 2026)
- Bantuan: WhatsApp [0853-5749-5414](https://wa.me/6285357495414)

## Isi repositori

| Lokasi | Isi |
|---|---|
| `index.html` | Seluruh aplikasi (HTML + JavaScript satu berkas), terhubung ke Supabase |
| `logo-nilaiku.png`, `favicon.png`, `apple-touch-icon.png` | Logo dan ikon aplikasi |
| `sql/migrasi/` | Migrasi database Supabase per tahap (jalankan berurutan di SQL Editor) |
| `sql/diagnostik/` | Kueri baca-saja untuk memeriksa database (tidak mengubah apa pun) |
| `docs/HANDOFF.md` | Catatan serah terima teknis: riwayat versi, migrasi, dan aturan kerja |
| `docs/panduan/` | Panduan Penggunaan (guru & wali kelas), Panduan Admin, dan Panduan Deskripsi Capaian Kompetensi, PDF interaktif |
| `docs/presentasi/` | Bahan presentasi sosialisasi (PowerPoint) |

## Memasang di Netlify

Berkas aplikasi berada di akar repositori, jadi repositori ini dapat langsung
dihubungkan ke Netlify (tanpa perintah build, folder publikasi: akar).
Cara lama juga tetap bisa: unggah `index.html` beserta ketiga gambar ke Netlify.

## Keamanan

- Kunci Supabase di `index.html` adalah kunci **anon** (publik). Keamanan data dijaga
  oleh Row Level Security di database, bukan oleh kerahasiaan kunci ini.
- **Jangan pernah** menaruh kunci `service_role`/secret di repositori ini atau di frontend.
- Repositori ini publik: jangan mengunggah data siswa, ekspor nilai, atau cadangan database.
- Skrip pengosongan data sengaja tidak disertakan.

## Aturan pengembangan

1. Perubahan database hanya **menambah** (tidak ada `DROP TABLE`), dan setiap tabel baru
   wajib memakai policy `require_active_user` serta policy Kepala Sekolah (`kepsek_*`).
2. Bertahap: analisis → rencana → SQL → konfirmasi → implementasi → uji → verifikasi.
3. Data di database adalah data sekolah yang sungguhan.

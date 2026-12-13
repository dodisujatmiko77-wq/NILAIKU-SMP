# Panduan Migrasi NilaiKu SMP: Supabase Cloud → VPS Hostinger (Supabase self-hosted)

Data di Cloud **tidak pernah diubah** oleh skrip penyalin (hanya dibaca). Cloud baru dikunci
(hanya-baca, bisa dibatalkan) pada malam migrasi final, dan dibiarkan sebagai cadangan.

## Jadwal

| Kapan | Apa | Lama |
|---|---|---|
| **Minggu 13 Des** | Beli VPS, langkah 1–4 (pasang + uji coba salin data) | ±1–2 jam |
| **Minggu/Senin** | Langkah 5: uji aplikasi versi uji ke VPS (semua peran, input nilai, cetak rapor) | ±1 jam |
| **Senin 14 Des malam** (guru tidak input) | Langkah 6: migrasi final | ±1 jam |
| **Selasa 15 Des** | Cadangan waktu, pantau | — |
| **Rabu 16 Des** | Cetak rapor | — |

**Keputusan lanjut/batal** diambil Senin malam di langkah 6. Bila ragu → batal (lihat "Pembatalan"),
aplikasi tetap memakai Cloud seperti sekarang, tidak ada data hilang.

## 1. Beli VPS

- Hostinger **KVM 2** (2 vCPU, 8 GB RAM) atau lebih. KVM 1 (4 GB) terlalu pas-pasan.
- Sistem operasi: **Ubuntu 24.04** (polos, tanpa panel/template).
- Lokasi: terdekat (Indonesia/Singapura bila tersedia).
- Catat **IP VPS** dan buat sandi root yang kuat.

## 2. Domain untuk server

Aplikasi di Netlify memakai HTTPS, jadi server juga harus punya nama domain.

- **Punya domain** (mis. `sekolah.sch.id`): buat **A record** `db` → IP VPS, hasilnya `db.sekolah.sch.id`.
- **Tidak punya domain**: pakai nama bawaan VPS Hostinger (di hPanel, mis. `srv123456.hstgr.cloud`)
  bila nama itu sudah mengarah ke IP VPS.

## 3. Pasang Supabase di VPS

Masuk ke VPS: hPanel → VPS → **Browser terminal**, atau dari Windows PowerShell: `ssh root@IP-VPS`.

Repo GitHub NilaiKu **privat**, jadi `git clone` meminta login. Buat token baca-saja dulu:
GitHub → Settings → Developer settings → Personal access tokens → **Fine-grained tokens** →
Generate new token (Expiration 7 hari, Repository access: *Only select repositories* → NILAIKU-SMP,
Permissions → Contents: **Read-only**). Saat `git clone` meminta *Username* isi nama akun GitHub,
saat meminta *Password* tempel **token** (tidak tampil). Jangan kirim token ke chat.

```bash
git clone https://github.com/dodisujatmiko77-wq/NILAIKU-SMP /opt/nilaiku-kit
bash /opt/nilaiku-kit/migrasi-vps/01-pasang-supabase.sh db.sekolah.sch.id
```

Bila ingin situs uji di Netlify (langkah 5), sertakan alamatnya:
`UJI_URL=https://nilaiku-uji.netlify.app bash /opt/nilaiku-kit/migrasi-vps/01-pasang-supabase.sh db.sekolah.sch.id`

Di akhir muncul **URL** dan **ANON_KEY** → kirim keduanya ke pendamping (aman, memang publik).
**Jangan** kirim isi `.env` lainnya.

Dashboard Studio (seperti dashboard Supabase): buka `https://db.sekolah.sch.id`,
user `nilaiku`, sandi: `grep DASHBOARD_PASSWORD /opt/supabase-project/.env`.

## 4. Uji coba salin data (aplikasi tetap berjalan di Cloud)

1. Di dashboard Supabase **lama**: tombol **Connect** → **Session pooler** → salin URI.
   Ganti `[YOUR-PASSWORD]` dengan sandi database. Lupa sandi? Project Settings → Database →
   *Reset database password* (aman: aplikasi tidak memakai sandi ini).
2. Di VPS:
   ```bash
   bash /opt/nilaiku-kit/migrasi-vps/02-salin-data.sh
   ```
   Tempel URI saat diminta, ketik `YA`. Di akhir tampil tabel perbandingan Cloud vs VPS.
   Saat uji coba, selisih kecil jumlah baris **wajar** (guru masih input di Cloud).
   Struktur (kebijakan RLS, fungsi, trigger, indeks, realtime) harus **cocok**.
3. Kirim tangkapan layar hasilnya ke pendamping.

Skrip ini boleh diulang kapan saja; isi VPS selalu diganti salinan terbaru.

## 5. Uji aplikasi ke VPS

Pendamping membuat **versi uji** (alamat server = VPS). Unggah ke situs Netlify **kedua**
(app.netlify.com/drop), bukan ke situs utama. Uji dengan akun asli (sandi sama seperti biasa):

- Admin, Guru, Wali Kelas, Kepala Sekolah, Petugas Cetak: bisa login, menu sesuai peran.
- Input & simpan nilai, impor nilai, Dasbor/Pantau kelengkapan, Leger, **cetak rapor** 1 murid.

Nilai yang diinput saat uji **akan tertimpa** pada migrasi final (memang dibuang).

## 6. Migrasi final (Senin malam)

1. Umumkan ke guru: aplikasi berhenti sementara ±1 jam, setelahnya **login ulang**.
2. Di SQL Editor Supabase **lama**: jalankan `sql/migrasi/nilaiku-smp-migration-tahap44-kunci-cloud.sql`
   (Cloud jadi hanya-baca).
3. Di VPS: `bash /opt/nilaiku-kit/migrasi-vps/02-salin-data.sh` → harus **HASIL: SEMUA COCOK**.
   Bila ada BEDA → berhenti, kirim ke pendamping.
4. Unggah `NilaiKu-SMP-hosting-v2_1_0.zip` (alamat server = VPS) ke situs Netlify **utama**.
5. Uji cepat: login Admin, buka Dasbor, simpan 1 nilai, pratinjau 1 rapor.
6. Pasang backup harian: `bash /opt/nilaiku-kit/migrasi-vps/04-pasang-backup.sh`
7. Umumkan: aplikasi bisa dipakai lagi.

### Pembatalan

- **Sebelum guru mulai input di VPS**: unggah lagi `NilaiKu-SMP-hosting-v2_0_21.zip` ke Netlify utama,
  lalu jalankan bagian *PEMBATALAN* di file Tahap 44 pada SQL Editor lama. Kembali seperti semula.
- **Setelah guru input di VPS**: jangan kembali sendiri, hubungi pendamping (data baru perlu disalin balik).

## Yang berubah setelah pindah

- Semua pengguna **login ulang sekali** (sandi tetap sama).
- **Lupa sandi lewat email tidak berjalan** (belum ada server email). Admin memakai fitur
  *Atur ulang sandi* di Kelola Pengguna.
- Akun baru tetap menunggu persetujuan Admin seperti biasa.
- Supabase Cloud lama: **jangan dihapus** minimal sebulan. Proyek gratis yang tidak dipakai akan
  di-*pause* otomatis oleh Supabase; datanya tetap ada.
- Perawatan VPS jadi tanggung jawab sekolah: unduh backup ke laptop tiap minggu
  (`/opt/nilaiku-backup`, pakai WinSCP/FileZilla), dan perbarui sistem sebulan sekali:
  `apt update && apt upgrade -y`.

## Perawatan rutin

```bash
git -C /opt/nilaiku-kit pull                          # ambil skrip terbaru
bash /opt/nilaiku-kit/migrasi-vps/05-perawatan.sh --cek       # cek kesehatan saja (kapan pun)
bash /opt/nilaiku-kit/migrasi-vps/05-perawatan.sh             # bulanan, saat aplikasi sepi
bash /opt/nilaiku-kit/migrasi-vps/05-perawatan.sh --supabase  # update Supabase, BUKAN di masa rapor
```
Perawatan bulanan: backup → update Ubuntu → bersih-bersih → cek kesehatan (layanan, API, disk,
umur backup, masa berlaku HTTPS). Bila Ubuntu meminta restart, skrip bertanya dulu.
Sebelum `--supabase`: buat snapshot VPS di hPanel. Catatan: `/opt/nilaiku-backup/perawatan.log`.

## Isi folder ini

| File | Fungsi |
|---|---|
| `01-pasang-supabase.sh` | Pasang Docker + Supabase resmi, kunci acak baru, HTTPS (Caddy), firewall |
| `docker-compose.nilaiku.yml` | Port database/pooler hanya untuk dalam VPS |
| `02-salin-data.sh` | Salin skema public + akun login Cloud → VPS (satu transaksi, bisa diulang) |
| `03-cek-hasil.sh` | Bandingkan jumlah baris tiap tabel + struktur + uji API |
| `04-pasang-backup.sh` | Backup harian 01.30 WIB, simpan 14 hari |
| `06-pulihkan-backup.sh` | Kembalikan database dari file backup (.dump); backup kondisi sekarang dibuat dulu |
| `05-perawatan.sh` | Perawatan rutin: backup, update Ubuntu/Supabase, bersih-bersih, cek kesehatan |
| `lib.sh` | Fungsi bersama |

Diuji di PostgreSQL lokal (tiruan Cloud dengan 50 rb nilai, 5 akun, Tahap 40–42, trigger akun baru,
tipe enum, view, sequence; tiruan VPS dengan kolom tabel auth berbeda): jumlah baris, isi per baris
(md5), hak akses per pengguna (RLS), pemilik objek, trigger, sequence dan daftar Realtime identik;
dijalankan ulang tetap identik; bila terjadi galat di tengah, VPS tidak berubah.

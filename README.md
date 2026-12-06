# Tugas 7 - Subquery, View, dan Indeks | Basis Data Klinik (Oracle APEX)

Proyek skrip SQL murni untuk mata kuliah Sistem Basis Data Relasional (Pertemuan 7, Sub-CPMK-2.2).
Domain: sistem klinik (pasien, dokter, poliklinik, kunjungan, resep, obat, pembayaran).

**Identitas:** [Nama lengkap - NIM]
**DBMS:** Oracle APEX 26.2.2 (apex.oracle.com, workspace gratis). Versi database: [isi dari `SELECT version_full FROM product_component_version;`]

## Isi repositori

| Berkas | Fungsi |
|---|---|
| `00_normalisasi.sql` | Tabel mentah, ketergantungan fungsional, dekomposisi 1NF-3NF, anomali, kardinalitas (komentar) |
| `01_ddl.sql` | DROP (idempotent), CREATE TABLE 9 tabel, PK/FK/CHECK/UNIQUE, ALTER TABLE |
| `02_dml.sql` | Data uji: 6 poli, 100 dokter, 100 pasien, 30 obat, 150 kunjungan, + 10.000 dokter bangkitan, UPDATE dan DELETE |
| `03_query.sql` | Q1-Q5 dengan komentar analisis |
| `04_view.sql` | `v_dokter_publik`, `v_ringkasan_poliklinik`, uji updatable |
| `05_dcl.sql` | Role/user `staf_admin`, GRANT, REVOKE |
| `06_indeks.sql` | Indeks B-tree dan komposit, EXPLAIN PLAN sebelum/sesudah |
| `klinik_semua.sql` | Gabungan 00-06 dalam satu berkas, untuk dijalankan sekali di APEX |
| `output/` | Hasil eksekusi Q1-Q5, rencana eksekusi, hasil uji TC |

## Cara menjalankan (Oracle APEX)
1. SQL Workshop > SQL Scripts > Upload `klinik_semua.sql` > Run.
2. Atau upload dan jalankan berurutan `01_ddl.sql`, `02_dml.sql`, `04_view.sql`, `05_dcl.sql`, `06_indeks.sql` (00 hanya komentar).
3. Jalankan `03_query.sql` di SQL Commands per query, salin hasil ke `output/`.
4. Skrip idempotent: bagian awal `01_ddl.sql` menghapus objek lama.

## Skema (9 tabel, 3NF)
poliklinik 1:N dokter | dokter 1:N kunjungan | pasien 1:N kunjungan | pasien 1:N telepon_pasien |
kunjungan 1:1 pembayaran | kunjungan 1:N resep | resep M:N obat (penghubung `detail_resep`)

## Pemetaan nama terhadap contoh dosen
pegawai -> dokter | departemen -> poliklinik | proyek -> obat | penugasan -> detail_resep |
v_pegawai_publik -> v_dokter_publik | v_ringkasan_departemen -> v_ringkasan_poliklinik | staf_hr -> staf_admin.
Kolom `gaji` pada `dokter` ditambahkan lewat ALTER TABLE (tidak ada pada ERD awal).

## Daftar query
| Q | Kebutuhan informasi | Teknik |
|---|---|---|
| Q1 | Dokter bergaji di atas rata-rata | Single-row subquery di WHERE |
| Q2 | Dokter bergaji melebihi semua dokter Poli Anak | Multiple-row subquery, `> ALL` |
| Q3 | Poliklinik tanpa kunjungan | Correlated subquery, `NOT EXISTS` |
| Q4 | Poli dengan rata-rata gaji di atas rata-rata klinik | Subquery di FROM + JOIN + agregasi |
| Q5 | Dokter beserta jumlah kunjungannya (0 bila tidak ada) | Subquery di SELECT |

## Pemetaan berkas -> rubrik
Kriteria 1 (DDL/DML/DCL, 31%): 01, 02, 05 | Kriteria 2 (Analisis query, 31%): 03, 04, 06 | Kriteria 3 (Normalisasi, 38%): 00, 01

## Status kasus uji
| TC | Isi | Status |
|---|---|---|
| TC-01 | Semua berkas jalan dari DB kosong | [ ] |
| TC-02 | FK menolak INSERT dengan induk tidak ada | [ ] |
| TC-03 | Jumlah baris Q1 = hitung manual | [ ] |
| TC-04 | Q3 memuat poli baru tanpa dokter | [ ] |
| TC-05 | View ringkasan identik dengan query asli | [ ] |
| TC-06 | `staf_admin` baca view OK, tabel ditolak | [ ] (bergantung hak di APEX) |
| TC-07 | Rencana eksekusi memakai indeks | [ ] |

## Ringkasan temuan performa indeks
[3-5 kalimat, isi setelah menjalankan 06_indeks.sql dan melihat rencana eksekusi asli]

## Atribusi & Penggunaan AI
- Alat: Claude (Anthropic).
- Bagian yang dibantu: kerangka skrip 00-06, data uji, dan draf komentar analisis.
- Bentuk bantuan: pembuatan draf dan debugging pesan galat APEX (ORA-03405).
- Komentar analisis telah saya baca, pahami, dan tulis ulang sendiri. [Sesuaikan dengan kenyataan]

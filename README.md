# Tugas 7 - Subquery, View, dan Indeks (Basis Data Klinik Sentosa)

## Identitas

Kelompok 3, Kelas 3A

| Nama | NIM |
| --- | --- |
| Dwi Artika Devi | 105841100125 |
| Priska Amalia Nurfadilah | 105841101725 |
| Maratun Nazilah | 105841100725 |
| Qarimah | 105841101825 |
| Kaka Abdi Syalman | 105841101225 |
| Adriansyah | 105841101925 |

## DBMS dan versi

Oracle Database di Oracle APEX (`apex.oracle.com`, schema `WKSP_PRISKA`).
Versi database: **Oracle Database 23ai / 21c Enterprise Edition (Oracle APEX Cloud — jalankan `SELECT version_full FROM product_component_version;` di SQL Commands untuk mencatat nomor rilis pastinya)**.

## Domain dan padanan istilah

Domain proyek adalah klinik: pasien berkunjung ke poliklinik, diperiksa dokter, membayar, dan menerima resep.
Karena tugas membolehkan proyek berbeda dari contoh kepegawaian, istilah contoh dipetakan sebagai berikut.

| Contoh di tugas | Di proyek ini |
| --- | --- |
| pegawai | `dokter` |
| departemen | `poliklinik` |
| penugasan / proyek | `kunjungan`, `resep`, `detail_resep` |
| `v_pegawai_publik` | `v_dokter_publik` (tanpa kolom gaji) |
| `v_ringkasan_departemen` | `v_ringkasan_poliklinik` |
| `staf_hr` | `staf_admin` |

## Cara menjalankan

Jalankan berkas berurutan pada basis data kosong dengan **Run Script** (F5 di SQL Developer, atau **SQL Workshop > SQL Scripts** di Oracle APEX):

1. `00_normalisasi.sql` (hanya komentar analisis normalisasi dan dekomposisi)
2. `01_ddl.sql`
3. `02_dml.sql`
4. `03_query.sql`
5. `04_view.sql`
6. `05_dcl.sql`
7. `06_indeks.sql`

Catatan:

- Semua skrip bersifat idempotent (objek lama dihapus di awal), sehingga aman dijalankan ulang dari `01_ddl.sql`.
- Di `03_query.sql`, setiap statement memiliki label sendiri (misalnya `S19a` dan `S19b`) sehingga dapat dijalankan satu per satu di SQL Commands. Khusus `S28` harus dijalankan sebagai script karena menggunakan blok PL/SQL.
- Jangan menaruh tanda titik koma (`;`) di dalam komentar karena parser SQL Scripts APEX memecah pernyataan pada titik koma.
- Hasil eksekusi disimpan di folder `output query`.

## Daftar query

| Query | Kebutuhan informasi | Teknik |
| --- | --- | --- |
| Q1 | Dokter dengan gaji di atas rata-rata seluruh dokter | Single-row subquery di WHERE |
| Q2 | Dokter yang gajinya melebihi semua gaji dokter Poli Anak | Multiple-row subquery, `> ALL` |
| Q3 | Poliklinik yang tidak memiliki kunjungan | Correlated subquery, `NOT EXISTS` |
| Q4 | Poliklinik dengan rata-rata gaji di atas rata-rata klinik | Subquery di FROM, agregasi, JOIN |
| Q5 | Nama dokter beserta jumlah kunjungannya (0 bila tidak ada) | Subquery skalar di SELECT |

Selain Q1 sampai Q5, `03_query.sql` memuat query tambahan `S1` sampai `S34` yang melatih variasi subquery lain (`IN`, `NOT IN`, `ANY`, `ALL`, pairwise, `EXISTS`, inline view, `WITH`, `WITH` rekursif, `CROSS APPLY`, subquery dalam DML, `MINUS`, dan `INTERSECT`). Tiap query diawali komentar kebutuhan, dekomposisi, teknik, alternatif, performa, dan hasil yang diharapkan.

## Pemetaan berkas ke kriteria rubrik

| Kriteria | Berkas |
| --- | --- |
| 1. DDL, DML, DCL | `01_ddl.sql`, `02_dml.sql`, `05_dcl.sql` |
| 2. Analisis kebutuhan query | `03_query.sql`, `04_view.sql`, `06_indeks.sql`, folder `output query` |
| 3. Normalisasi dan dekomposisi | `00_normalisasi.sql`, `01_ddl.sql` |

## Kasus uji

| Kasus | Yang diuji | Diharapkan | Bukti |
| --- | --- | --- | --- |
| TC-01 | Semua berkas berjalan berurutan tanpa galat | Tanpa galat | Eksekusi skrip 01–06 |
| TC-02 | INSERT dengan kunci asing tidak ada ditolak | ORA-02291 | Komentar di `02_dml.sql` |
| TC-03 | Jumlah baris Q1 sama dengan hitung manual | `jumlah_q1` sama dengan `jumlah_manual` | Query Q1b |
| TC-04 | Poliklinik baru tanpa dokter muncul di Q3 | P07 muncul | Komentar uji di bawah Q3 |
| TC-05 | View ringkasan identik dengan query agregasi asli | 0 baris selisih | `04_view.sql` |
| TC-06 | Akses staf ke view berhasil, ke tabel ditolak, sesudah REVOKE ditolak | Sesuai (atau tercatat galat hak akses cloud) | `05_dcl.sql`. Status: **Tidak dapat diverifikasi langsung di `apex.oracle.com` karena pembatasan hak DBA `CREATE USER` (`ORA-01031: insufficient privileges`); blok `EXCEPTION` menangkap dan mencatat pesan galat pada komentar `05_dcl.sql`.** |
| TC-07 | Setelah indeks, predikat selektif memakai indeks | INDEX RANGE SCAN | `06_indeks.sql` langkah 5 |

## Ringkasan temuan performa indeks

Sebelum indeks dibuat, pencarian dokter `P01` dengan gaji minimal 20 juta mengeksekusi operasi **`TABLE ACCESS FULL`** pada tabel `DOKTER` dengan **`Cost = [ISI_COST_SEBELUM]`** karena Oracle harus memindai seluruh 10.100 baris tabel. Setelah indeks komposit `idx_dokter_poli_gaji (id_poli, gaji)` dibuat dan statistik histogram dikumpulkan, rencana eksekusi berubah menjadi **`INDEX RANGE SCAN`** pada `IDX_DOKTER_POLI_GAJI` diikuti **`TABLE ACCESS BY INDEX ROWID`** dengan **`Cost = [ISI_COST_SESUDAH]`**. Perubahan rencana ini terjadi karena kombinasi predikat kesamaan `id_poli = 'P01'` dan rentang `gaji >= 20000000` sangat selektif, yakni hanya mengembalikan **1 baris** (`D004`) dari total **10.100 dokter**, sehingga akses lewat indeks jauh lebih murah dibandingkan pemindaian penuh. Sebaliknya, pada predikat tidak selektif (`gaji > AVG(gaji)` yang meloloskan sekitar separuh tabel), optimizer tetap memilih `TABLE ACCESS FULL`, serta keberadaan indeks menimbulkan *trade-off* berupa tambahan biaya pemeliharaan struktur B-tree setiap kali terjadi operasi `INSERT`, `UPDATE` (pada kolom `id_poli` atau `gaji`), dan `DELETE`.

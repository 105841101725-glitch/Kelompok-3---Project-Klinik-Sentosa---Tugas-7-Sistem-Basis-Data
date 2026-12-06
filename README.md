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

Oracle Database di Oracle APEX (apex.oracle.com, schema WKSP_PRISKA).
Versi database: **ISI_VERSI** (jalankan `SELECT version_full FROM product_component_version;`).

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

Jalankan berkas berurutan pada basis data kosong dengan **Run Script** (F5 di SQL Developer, SQL Workshop > SQL Scripts di APEX):

1. `00_normalisasi.sql` (hanya komentar)
2. `01_ddl.sql`
3. `02_dml.sql`
4. `03_query.sql`
5. `04_view.sql`
6. `05_dcl.sql`
7. `06_indeks.sql`

Catatan:

- Semua skrip idempotent (objek lama dihapus di awal), aman dijalankan ulang dari `01`.
- Di `03_query.sql` setiap statement punya label sendiri (misal S19a dan S19b) sehingga dapat dijalankan satu per satu. Hanya S28 yang harus dijalankan sebagai script karena memakai blok PL/SQL.
- Jangan menaruh titik koma di dalam komentar, parser SQL Scripts memecah pernyataan pada titik koma.
- Hasil eksekusi disimpan di folder `output query`.

## Daftar query

| Query | Kebutuhan informasi | Teknik |
| --- | --- | --- |
| Q1 | Dokter dengan gaji di atas rata-rata seluruh dokter | Single-row subquery di WHERE |
| Q2 | Dokter yang gajinya melebihi semua gaji dokter Poli Anak | Multiple-row subquery, `> ALL` |
| Q3 | Poliklinik yang tidak memiliki kunjungan | Correlated subquery, `NOT EXISTS` |
| Q4 | Poliklinik dengan rata-rata gaji di atas rata-rata klinik | Subquery di FROM, agregasi, JOIN |
| Q5 | Nama dokter beserta jumlah kunjungannya (0 bila tidak ada) | Subquery skalar di SELECT |

Selain Q1 sampai Q5, `03_query.sql` memuat query tambahan S1 sampai S34 yang melatih variasi subquery lain
(IN, NOT IN, ANY, ALL, pairwise, EXISTS, inline view, WITH, WITH rekursif, CROSS APPLY, subquery dalam DML, MINUS dan INTERSECT).
Tiap query diawali komentar kebutuhan, dekomposisi, teknik, alternatif, performa, dan hasil yang diharapkan.

## Pemetaan berkas ke kriteria rubrik

| Kriteria | Berkas |
| --- | --- |
| 1. DDL, DML, DCL | `01_ddl.sql`, `02_dml.sql`, `05_dcl.sql` |
| 2. Analisis kebutuhan query | `03_query.sql`, `04_view.sql`, `06_indeks.sql`, folder `output query` |
| 3. Normalisasi dan dekomposisi | `00_normalisasi.sql`, `01_ddl.sql` |

## Kasus uji

| Kasus | Yang diuji | Diharapkan | Bukti |
| --- | --- | --- | --- |
| TC-01 | Semua berkas berjalan berurutan tanpa galat | Tanpa galat | Eksekusi skrip |
| TC-02 | INSERT dengan kunci asing tidak ada ditolak | ORA-02291 | Komentar di `02_dml.sql` |
| TC-03 | Jumlah baris Q1 sama dengan hitung manual | `jumlah_q1` sama dengan `jumlah_manual` | Query Q1b |
| TC-04 | Poliklinik baru tanpa dokter muncul di Q3 | P07 muncul | Komentar uji di bawah Q3 |
| TC-05 | View ringkasan identik dengan query agregasi asli | 0 baris selisih | `04_view.sql` |
| TC-06 | Akses staf ke view berhasil, ke tabel ditolak, sesudah REVOKE ditolak | Sesuai | `05_dcl.sql`. Status: **ISI_STATUS_TC06** |
| TC-07 | Setelah indeks, predikat selektif memakai indeks | INDEX RANGE SCAN | `06_indeks.sql` langkah 5 |

## Ringkasan temuan performa indeks

**ISI_SETELAH_MENJALANKAN_06:** tulis 3 sampai 5 kalimat berdasarkan rencana eksekusi asli, yaitu (1) operasi dan Cost sebelum indeks,
(2) operasi dan Cost sesudah indeks, (3) jumlah baris yang cocok dari 10.100 dokter, (4) apakah rencana berubah dan alasannya,
(5) trade-off biaya INSERT, UPDATE, DELETE. Jangan menyalin angka yang tidak muncul pada keluaran Oracle Anda.

## Atribusi dan penggunaan AI

- **Claude (Anthropic)** dipakai untuk: kerangka skrip SQL 00 sampai 06, data uji, draf komentar analisis, draf README,
  pemeriksaan sintaks, dan debugging (misalnya galat ORA-03405 akibat beberapa statement dijalankan sebagai satu statement,
  serta penambahan histogram statistik pada `06_indeks.sql`).
- **ISI_KONFIRMASI:** sebutkan bagian komentar analisis yang kami tulis ulang dengan kata-kata sendiri, dan hasil yang kami jalankan sendiri di Oracle.
- Dokumentasi resmi Oracle dipakai untuk memeriksa sintaks `FETCH FIRST`, `CROSS APPLY`, `EXPLAIN PLAN`, dan `DBMS_STATS`.

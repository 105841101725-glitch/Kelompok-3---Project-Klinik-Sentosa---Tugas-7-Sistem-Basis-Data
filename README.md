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

-- ============================================================================
-- contoh_analisis.sql | Contoh analisis SQL pada basis data klinik (Oracle)
-- Jalankan SETELAH 01_ddl.sql dan 02_dml.sql. Berkas ini tambahan di luar Q1-Q5.
-- Tanggal acuan data: DATE '2026-12-06'. Dokter manual = D001 sampai D100.
-- Dokter bangkitan (DG...) dipakai untuk uji indeks, maka query tampilan dibatasi ke dokter manual.
-- Catatan: komentar tidak memuat titik koma agar aman untuk parser APEX SQL Scripts.
-- ============================================================================

-- ============================================================================
-- 6.1 ANALISIS OPERASIONAL KLINIK
-- ============================================================================

-- [A1] Kebutuhan: kunjungan yang belum memiliki pembayaran (bahan penagihan)
-- Teknik: LEFT JOIN lalu IS NULL pada sisi kanan, anti-join
SELECT k.id_kunjungan, k.tgl_kunjungan,
       p.nama_depan || ' ' || p.nama_belakang AS pasien,
       d.nama AS dokter, po.nama_poli
FROM   kunjungan k
JOIN   pasien p       ON p.id_rmedis = k.id_rmedis
JOIN   dokter d       ON d.id_dokter = k.id_dokter
JOIN   poliklinik po  ON po.id_poli = d.id_poli
LEFT   JOIN pembayaran pb ON pb.id_kunjungan = k.id_kunjungan
WHERE  pb.id_pembayaran IS NULL
ORDER  BY k.tgl_kunjungan, k.id_kunjungan
FETCH FIRST 15 ROWS ONLY;

-- [A2] Kebutuhan: pendapatan konsultasi per poliklinik
-- Teknik: join empat tabel, agregasi COUNT SUM AVG
SELECT po.nama_poli,
       COUNT(*)                             AS kunjungan_dibayar,
       SUM(pb.biaya_konsultasi)             AS total_pendapatan,
       ROUND(AVG(pb.biaya_konsultasi))      AS rata_biaya
FROM   pembayaran pb
JOIN   kunjungan k   ON k.id_kunjungan = pb.id_kunjungan
JOIN   dokter d      ON d.id_dokter = k.id_dokter
JOIN   poliklinik po ON po.id_poli = d.id_poli
GROUP  BY po.id_poli, po.nama_poli
ORDER  BY total_pendapatan DESC;

-- [A3] Kebutuhan: sepuluh dokter dengan kunjungan terbanyak
-- Teknik: inline view dengan ORDER BY lalu ROWNUM di query luar (pola top-N klasik)
SELECT *
FROM  (SELECT d.id_dokter, d.nama, po.nama_poli, COUNT(*) AS jumlah_kunjungan
       FROM   kunjungan k
       JOIN   dokter d      ON d.id_dokter = k.id_dokter
       JOIN   poliklinik po ON po.id_poli = d.id_poli
       GROUP  BY d.id_dokter, d.nama, po.nama_poli
       ORDER  BY jumlah_kunjungan DESC, d.id_dokter)
WHERE  ROWNUM <= 10;

-- [A4] Kebutuhan: obat yang paling sering diresepkan
-- Teknik: join tabel penghubung detail_resep ke obat lalu agregasi
SELECT o.nama_obat, COUNT(*) AS jumlah_resep, SUM(dr.jumlah) AS total_unit
FROM   detail_resep dr
JOIN   obat o ON o.id_obat = dr.id_obat
GROUP  BY o.id_obat, o.nama_obat
ORDER  BY jumlah_resep DESC, total_unit DESC, o.nama_obat
FETCH FIRST 10 ROWS ONLY;

-- [A5] Kebutuhan: nilai rupiah obat pada setiap resep, sepuluh terbesar
-- Teknik: SUM dari perkalian dua kolom pada tabel berbeda
SELECT r.id_resep,
       p.nama_depan || ' ' || p.nama_belakang AS pasien,
       COUNT(*)                               AS jenis_obat,
       SUM(dr.jumlah * o.harga)               AS nilai_obat
FROM   resep r
JOIN   detail_resep dr ON dr.id_resep = r.id_resep
JOIN   obat o          ON o.id_obat = dr.id_obat
JOIN   kunjungan k     ON k.id_kunjungan = r.id_kunjungan
JOIN   pasien p        ON p.id_rmedis = k.id_rmedis
GROUP  BY r.id_resep, p.nama_depan, p.nama_belakang
ORDER  BY nilai_obat DESC, r.id_resep
FETCH FIRST 10 ROWS ONLY;

-- [A6] Kebutuhan: tren kunjungan per bulan beserta jumlah yang sudah dan belum dibayar
-- Teknik: TO_CHAR sebagai kunci bulan, LEFT JOIN, selisih dua COUNT
SELECT TO_CHAR(k.tgl_kunjungan, 'YYYY-MM')       AS bulan,
       COUNT(*)                                  AS kunjungan,
       COUNT(pb.id_pembayaran)                   AS sudah_dibayar,
       COUNT(*) - COUNT(pb.id_pembayaran)        AS belum_dibayar
FROM   kunjungan k
LEFT   JOIN pembayaran pb ON pb.id_kunjungan = k.id_kunjungan
GROUP  BY TO_CHAR(k.tgl_kunjungan, 'YYYY-MM')
ORDER  BY bulan;

-- [A7] Kebutuhan: dokter manual yang belum pernah menangani kunjungan
-- Teknik: NOT EXISTS (subquery berkorelasi)
SELECT d.id_dokter, d.nama, po.nama_poli, d.gaji
FROM   dokter d
JOIN   poliklinik po ON po.id_poli = d.id_poli
WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
  AND  NOT EXISTS (SELECT 1 FROM kunjungan k WHERE k.id_dokter = d.id_dokter)
ORDER  BY po.nama_poli, d.id_dokter
FETCH FIRST 15 ROWS ONLY;

-- [A8] Kebutuhan: pasien yang memiliki lebih dari satu nomor telepon, nomor digabung dalam satu baris
-- Teknik: LISTAGG WITHIN GROUP untuk meratakan atribut multinilai
SELECT p.id_rmedis,
       p.nama_depan || ' ' || p.nama_belakang AS pasien,
       COUNT(t.no_telepon)                    AS jumlah_nomor,
       LISTAGG(t.no_telepon, ', ') WITHIN GROUP (ORDER BY t.no_telepon) AS daftar_telepon
FROM   pasien p
JOIN   telepon_pasien t ON t.id_rmedis = p.id_rmedis
GROUP  BY p.id_rmedis, p.nama_depan, p.nama_belakang
HAVING COUNT(t.no_telepon) >= 2
ORDER  BY p.id_rmedis
FETCH FIRST 10 ROWS ONLY;

-- [A9] Kebutuhan: diagnosis yang paling sering muncul pada tiap poliklinik
-- Teknik: kolom CLOB tidak boleh di GROUP BY, maka dipotong dengan DBMS_LOB.SUBSTR
SELECT po.nama_poli,
       DBMS_LOB.SUBSTR(k.diagnosis, 100, 1) AS diagnosis,
       COUNT(*)                             AS jumlah
FROM   kunjungan k
JOIN   dokter d      ON d.id_dokter = k.id_dokter
JOIN   poliklinik po ON po.id_poli = d.id_poli
GROUP  BY po.nama_poli, DBMS_LOB.SUBSTR(k.diagnosis, 100, 1)
ORDER  BY po.nama_poli, jumlah DESC, diagnosis;

-- [A10] Kebutuhan: kartu ringkas pasien dengan kunjungan terbanyak
-- Teknik: agregasi COUNT MIN MAX dan COUNT DISTINCT
SELECT p.id_rmedis,
       p.nama_depan || ' ' || p.nama_belakang AS pasien,
       COUNT(*)                               AS kunjungan,
       COUNT(DISTINCT d.id_poli)              AS poli_berbeda,
       MIN(k.tgl_kunjungan)                   AS kunjungan_pertama,
       MAX(k.tgl_kunjungan)                   AS kunjungan_terakhir
FROM   kunjungan k
JOIN   pasien p ON p.id_rmedis = k.id_rmedis
JOIN   dokter d ON d.id_dokter = k.id_dokter
GROUP  BY p.id_rmedis, p.nama_depan, p.nama_belakang
ORDER  BY kunjungan DESC, p.id_rmedis
FETCH FIRST 10 ROWS ONLY;

-- [A11] Kebutuhan: komposisi metode pembayaran beserta persentase dan total nilainya
-- Teknik: SUM(COUNT(*)) OVER () sebagai penyebut persentase
SELECT pb.metode_bayar,
       COUNT(*)                                          AS transaksi,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)  AS persen,
       SUM(pb.biaya_konsultasi)                          AS total_nilai
FROM   pembayaran pb
GROUP  BY pb.metode_bayar
ORDER  BY transaksi DESC, pb.metode_bayar;

-- [A12] Kebutuhan: pasien yang berkunjung tiga kali atau lebih dan berapa dokter berbeda yang menanganinya
-- Teknik: HAVING pada agregat dengan COUNT DISTINCT
SELECT p.id_rmedis,
       p.nama_depan || ' ' || p.nama_belakang AS pasien,
       COUNT(*)                               AS kunjungan,
       COUNT(DISTINCT k.id_dokter)            AS dokter_berbeda
FROM   kunjungan k
JOIN   pasien p ON p.id_rmedis = k.id_rmedis
GROUP  BY p.id_rmedis, p.nama_depan, p.nama_belakang
HAVING COUNT(*) >= 3
ORDER  BY kunjungan DESC, p.id_rmedis;

-- [A13] Kebutuhan: beban kerja per poliklinik, termasuk poli tanpa dokter atau tanpa kunjungan
-- Teknik: dua LEFT JOIN berantai agar poli tanpa pasangan tetap tampil
SELECT po.nama_poli,
       COUNT(DISTINCT d.id_dokter)  AS dokter,
       COUNT(DISTINCT k.id_dokter)  AS dokter_aktif,
       COUNT(k.id_kunjungan)        AS kunjungan,
       CASE WHEN COUNT(d.id_dokter) = 0      THEN 'Tanpa dokter'
            WHEN COUNT(k.id_kunjungan) = 0   THEN 'Tanpa kunjungan'
            ELSE 'Aktif' END                AS status_poli
FROM   poliklinik po
LEFT   JOIN dokter d    ON d.id_poli = po.id_poli
LEFT   JOIN kunjungan k ON k.id_dokter = d.id_dokter
GROUP  BY po.id_poli, po.nama_poli
ORDER  BY po.id_poli;

-- [A14] Kebutuhan: perbandingan kunjungan pasien anak dan dewasa beserta rata-rata biayanya
-- Teknik: MONTHS_BETWEEN untuk usia, CASE sebagai kunci grup
SELECT CASE WHEN MONTHS_BETWEEN(DATE '2026-12-06', p.tgl_lahir) / 12 < 18 THEN 'Anak (di bawah 18)'
            ELSE 'Dewasa' END                     AS kelompok,
       COUNT(*)                                   AS kunjungan,
       COUNT(DISTINCT p.id_rmedis)                AS pasien,
       ROUND(AVG(pb.biaya_konsultasi))            AS rata_biaya
FROM   kunjungan k
JOIN   pasien p ON p.id_rmedis = k.id_rmedis
LEFT   JOIN pembayaran pb ON pb.id_kunjungan = k.id_kunjungan
GROUP  BY CASE WHEN MONTHS_BETWEEN(DATE '2026-12-06', p.tgl_lahir) / 12 < 18 THEN 'Anak (di bawah 18)'
               ELSE 'Dewasa' END
ORDER  BY kelompok;

-- [A15] Kebutuhan: jumlah kunjungan tanpa resep per poliklinik
-- Teknik: NOT EXISTS pada tabel resep
SELECT po.nama_poli, COUNT(*) AS kunjungan_tanpa_resep
FROM   kunjungan k
JOIN   dokter d      ON d.id_dokter = k.id_dokter
JOIN   poliklinik po ON po.id_poli = d.id_poli
WHERE  NOT EXISTS (SELECT 1 FROM resep r WHERE r.id_kunjungan = k.id_kunjungan)
GROUP  BY po.nama_poli
ORDER  BY kunjungan_tanpa_resep DESC, po.nama_poli;

-- ============================================================================
-- 6.2 DASAR SELECT, PENYARINGAN, DAN PENGURUTAN
-- ============================================================================

-- [B1] Kebutuhan: daftar wilayah pasien tanpa duplikat
-- Teknik: alias dengan kutip ganda, konkatenasi, DISTINCT
SELECT DISTINCT p.kota AS "Kota", p.kelurahan AS "Kelurahan",
       'Warga ' || p.kelurahan || ', ' || p.kota AS keterangan
FROM   pasien p
ORDER  BY p.kota, p.kelurahan;

-- [B2] Kebutuhan: menunjukkan penularan NULL pada aritmetika dan prioritas operator
-- Teknik: LEFT JOIN menghasilkan NULL, NVL, kurung
SELECT k.id_kunjungan, pb.biaya_konsultasi,
       pb.biaya_konsultasi * 1.1             AS biaya_plus_10_null,
       NVL(pb.biaya_konsultasi, 0) * 1.1     AS biaya_plus_10_nvl,
       10 + 5 * 2                            AS tanpa_kurung,
       (10 + 5) * 2                          AS dengan_kurung
FROM   kunjungan k
LEFT   JOIN pembayaran pb ON pb.id_kunjungan = k.id_kunjungan
WHERE  k.tgl_kunjungan >= DATE '2026-12-01'
ORDER  BY k.tgl_kunjungan, k.id_kunjungan
FETCH FIRST 10 ROWS ONLY;

-- [B3] Kebutuhan: dokter manual dengan gaji pada rentang tertentu di poli tertentu dengan pola nama
-- Teknik: BETWEEN, IN, LIKE dengan UPPER, AND
SELECT d.id_dokter, d.nama, d.id_poli, d.gaji
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
  AND  d.gaji BETWEEN 10000000 AND 15000000
  AND  d.id_poli IN ('P02', 'P03')
  AND  UPPER(d.nama) LIKE '%AN%'
ORDER  BY d.gaji DESC, d.id_dokter;

-- [B4] Kebutuhan: mengelompokkan obat menurut pola nama
-- Teknik: LIKE dengan wildcard underscore, ESCAPE untuk tanda persen literal
SELECT o.nama_obat,
       CASE WHEN o.nama_obat LIKE '%\%%' ESCAPE '\' THEN 'mengandung tanda persen'
            WHEN o.nama_obat LIKE '%Sirup%'          THEN 'bentuk sirup'
            WHEN o.nama_obat LIKE '___________ %'    THEN 'kata pertama 11 huruf'
            ELSE 'lainnya' END AS pola
FROM   obat o
ORDER  BY pola, o.nama_obat;

-- [B5] Kebutuhan: menunjukkan AND didahulukan daripada OR
-- Teknik: dua kondisi yang tampak mirip tetapi hasilnya berbeda
SELECT 'P01 OR P05 AND gaji tinggi (tanpa kurung)' AS kondisi, COUNT(*) AS dokter
FROM   dokter
WHERE  id_dokter BETWEEN 'D001' AND 'D100'
  AND  (id_poli = 'P01' OR id_poli = 'P05' AND gaji >= 12000000)
UNION ALL
SELECT '(P01 OR P05) AND gaji tinggi (dengan kurung)', COUNT(*)
FROM   dokter
WHERE  id_dokter BETWEEN 'D001' AND 'D100'
  AND  ((id_poli = 'P01' OR id_poli = 'P05') AND gaji >= 12000000);

-- [B6] Kebutuhan: pasien yang belum pernah berkunjung, dengan tiga bentuk anti-join
-- Teknik: NOT IN, NOT EXISTS, LEFT JOIN IS NULL (hasil sama karena id_rmedis tidak pernah NULL)
SELECT 'NOT IN' AS cara, COUNT(*) AS pasien_belum_berkunjung
FROM   pasien p
WHERE  p.id_rmedis NOT IN (SELECT k.id_rmedis FROM kunjungan k)
UNION ALL
SELECT 'NOT EXISTS', COUNT(*)
FROM   pasien p
WHERE  NOT EXISTS (SELECT 1 FROM kunjungan k WHERE k.id_rmedis = p.id_rmedis)
UNION ALL
SELECT 'LEFT JOIN ... IS NULL', COUNT(*)
FROM   pasien p
LEFT   JOIN kunjungan k ON k.id_rmedis = p.id_rmedis
WHERE  k.id_kunjungan IS NULL;

-- [B7] Kebutuhan: urutan majemuk dengan penempatan NULL dan ekspresi di luar daftar SELECT
-- Teknik: ORDER BY DESC NULLS FIRST, posisi kolom, fungsi LENGTH
SELECT k.id_kunjungan, k.tgl_kunjungan, pb.tgl_bayar, pb.biaya_konsultasi
FROM   kunjungan k
LEFT   JOIN pembayaran pb ON pb.id_kunjungan = k.id_kunjungan
WHERE  k.tgl_kunjungan >= DATE '2026-11-20'
ORDER  BY pb.tgl_bayar DESC NULLS FIRST, 2 DESC, LENGTH(k.id_kunjungan)
FETCH FIRST 12 ROWS ONLY;

-- [B8] Kebutuhan: lima obat termahal (termasuk yang harganya seri) dan paginasi halaman ketiga
-- Teknik: FETCH FIRST WITH TIES dan OFFSET FETCH NEXT
SELECT o.nama_obat, o.harga
FROM   obat o
ORDER  BY o.harga DESC
FETCH FIRST 5 ROWS WITH TIES;

SELECT o.nama_obat, o.harga
FROM   obat o
ORDER  BY o.harga DESC, o.nama_obat
OFFSET 10 ROWS FETCH NEXT 10 ROWS ONLY;

## Ringkasan temuan performa indeks
[3-5 kalimat, isi setelah menjalankan 06_indeks.sql dan melihat rencana eksekusi asli]

## Atribusi & Penggunaan AI
- Alat: Claude (Anthropic).
- Bagian yang dibantu: kerangka skrip 00-06, data uji, dan draf komentar analisis.
- Bentuk bantuan: pembuatan draf dan debugging pesan galat APEX (ORA-03405).
- Komentar analisis telah saya baca, pahami, dan tulis ulang sendiri. [Sesuaikan dengan kenyataan]

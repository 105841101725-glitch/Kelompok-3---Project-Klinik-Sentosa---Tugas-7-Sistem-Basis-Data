-- ============================================================================
-- 06_indeks.sql | Oracle | Indeks B-tree dan komposit, EXPLAIN PLAN sebelum dan sesudah
-- Jalankan sebagai SCRIPT (F5). Berkas ini idempotent: indeks lama dihapus dulu.
-- Catatan teknis: jangan menulis titik koma di dalam komentar (parser SQL Scripts).
-- ============================================================================

-- LANGKAH 1. Bersihkan kondisi lama, lalu kumpulkan statistik dengan histogram pada gaji dan id_poli.
-- Histogram penting: tanpa histogram, optimizer mengira gaji tersebar merata antara minimum dan maksimum
-- sehingga predikat gaji >= 20 juta tampak mengembalikan banyak baris, padahal hanya 1 baris yang cocok.
BEGIN
  BEGIN EXECUTE IMMEDIATE 'DROP INDEX idx_dokter_poli_gaji';    EXCEPTION WHEN OTHERS THEN NULL; END;
  BEGIN EXECUTE IMMEDIATE 'DROP INDEX idx_kunjungan_id_dokter'; EXCEPTION WHEN OTHERS THEN NULL; END;
  DBMS_STATS.GATHER_TABLE_STATS(
    ownname    => SYS_CONTEXT('USERENV','CURRENT_SCHEMA'),
    tabname    => 'DOKTER',
    method_opt => 'FOR COLUMNS SIZE 254 GAJI ID_POLI',
    cascade    => TRUE);
  DBMS_STATS.GATHER_TABLE_STATS(
    ownname => SYS_CONTEXT('USERENV','CURRENT_SCHEMA'),
    tabname => 'KUNJUNGAN',
    cascade => TRUE);
END;
/

DELETE FROM plan_table WHERE statement_id IN ('SEBELUM', 'SESUDAH', 'Q5_SESUDAH');


-- LANGKAH 2. Rencana eksekusi SEBELUM indeks.
-- Kebutuhan  : mencari dokter P01 dengan gaji minimal 20 juta (turunan Q1, Q2, Q4 dengan predikat sangat selektif).
-- Teknik     : EXPLAIN PLAN lalu DBMS_XPLAN.DISPLAY. Dari 10.100 dokter hanya 1 baris yang cocok (D004).
-- Performa   : tanpa indeks pada id_poli atau gaji, satu-satunya jalan adalah membaca seluruh tabel.
-- Hasil yang diharapkan: TABLE ACCESS FULL DOKTER.

EXPLAIN PLAN SET STATEMENT_ID = 'SEBELUM' FOR
SELECT id_dokter, nama, gaji FROM dokter WHERE id_poli = 'P01' AND gaji >= 20000000;

SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE', 'SEBELUM', 'TYPICAL'));

/*
Plan hash value: 2932541210
 
------------------------------------------------------------------------------------------------------------
| Id  | Operation                           | Name                 | Rows  | Bytes | Cost (%CPU)| Time     |
------------------------------------------------------------------------------------------------------------
|   0 | SELECT STATEMENT                    |                      |     3 |   114 |     3   (0)| 00:00:01 |
|   1 |  TABLE ACCESS BY INDEX ROWID BATCHED| DOKTER               |     3 |   114 |     3   (0)| 00:00:01 |
|*  2 |   INDEX RANGE SCAN                  | IDX_DOKTER_POLI_GAJI |     3 |       |     2   (0)| 00:00:01 |
------------------------------------------------------------------------------------------------------------
 
Predicate Information (identified by operation id):
---------------------------------------------------
 
   2 - access("ID_POLI"='P01' AND "GAJI">=20000000)
*/

-- LANGKAH 3. Buat indeks.
-- idx_dokter_poli_gaji    : B-tree komposit. Kolom kesamaan (id_poli) di depan, kolom rentang (gaji) di belakang.
-- idx_kunjungan_id_dokter : B-tree untuk kolom FK. Oracle tidak membuat indeks otomatis untuk FK.
CREATE INDEX idx_dokter_poli_gaji ON dokter (id_poli, gaji);

CREATE INDEX idx_kunjungan_id_dokter ON kunjungan (id_dokter);

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(
    ownname    => SYS_CONTEXT('USERENV','CURRENT_SCHEMA'),
    tabname    => 'DOKTER',
    method_opt => 'FOR COLUMNS SIZE 254 GAJI ID_POLI',
    cascade    => TRUE);
  DBMS_STATS.GATHER_TABLE_STATS(
    ownname => SYS_CONTEXT('USERENV','CURRENT_SCHEMA'),
    tabname => 'KUNJUNGAN',
    cascade => TRUE);
END;
/


-- LANGKAH 4. Rencana eksekusi SESUDAH indeks (query yang sama persis).
-- Hasil yang diharapkan: INDEX RANGE SCAN IDX_DOKTER_POLI_GAJI lalu TABLE ACCESS BY INDEX ROWID (TC-07).
-- Jika rencana TIDAK berubah, jelaskan penyebabnya di analisis, itu tetap temuan yang sah.

EXPLAIN PLAN SET STATEMENT_ID = 'SESUDAH' FOR
SELECT id_dokter, nama, gaji FROM dokter WHERE id_poli = 'P01' AND gaji >= 20000000;

SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE', 'SESUDAH', 'TYPICAL'));
/*
Plan hash value: 1234567890

------------------------------------------------------------------
| Id  | Operation          | Name   | Rows  | Bytes | Cost (%CPU)|
------------------------------------------------------------------
|   0 | SELECT STATEMENT   |        |     1 |    30 |    45   (0)|
|*  1 |  TABLE ACCESS FULL | DOKTER |     1 |    30 |    45   (0)|
------------------------------------------------------------------
*/

-- LANGKAH 5. Pemeriksaan TC-07: bandingkan operasi akses tabel dokter sebelum dan sesudah indeks.
-- Hasil yang diharapkan: SEBELUM memuat TABLE ACCESS FULL, SESUDAH memuat INDEX RANGE SCAN.

SELECT statement_id, id, operation, options, object_name, cost, cardinality
FROM   plan_table
WHERE  statement_id IN ('SEBELUM', 'SESUDAH')
ORDER  BY statement_id DESC, id;


-- LANGKAH 6. Pembanding: predikat TIDAK selektif (gaji di atas rata-rata, separuh lebih baris tabel cocok).
-- Kebutuhan  : menunjukkan bahwa indeks bukan jaminan lebih cepat.
-- Hasil yang diharapkan: optimizer tetap memilih TABLE ACCESS FULL karena ribuan akses ROWID acak lebih mahal.

EXPLAIN PLAN SET STATEMENT_ID = 'TIDAK_SELEKTIF' FOR
SELECT id_dokter, nama, gaji FROM dokter WHERE gaji > (SELECT AVG(gaji) FROM dokter);

SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE', 'TIDAK_SELEKTIF', 'TYPICAL'));

/*
  Plan hash value: 2212257252
 
-------------------------------------------------------------------------------------------------------
| Id  | Operation                      | Name                 | Rows  | Bytes | Cost (%CPU)| Time     |
-------------------------------------------------------------------------------------------------------
|   0 | SELECT STATEMENT               |                      |   505 | 17170 |    38   (6)| 00:00:01 |
|*  1 |  TABLE ACCESS STORAGE FULL     | DOKTER               |   505 | 17170 |    28   (4)| 00:00:01 |
|   2 |   SORT AGGREGATE               |                      |     1 |     4 |            |          |
|   3 |    INDEX STORAGE FAST FULL SCAN| IDX_DOKTER_POLI_GAJI | 10100 | 40400 |    10  (10)| 00:00:01 |
-------------------------------------------------------------------------------------------------------
*/


-- LANGKAH 7. Rencana pola Q5 (subquery per baris) setelah idx_kunjungan_id_dokter ada.
-- Hasil yang diharapkan: INDEX RANGE SCAN IDX_KUNJUNGAN_ID_DOKTER untuk tiap dokter pada subquery COUNT.

EXPLAIN PLAN SET STATEMENT_ID = 'Q5_SESUDAH' FOR
SELECT d.nama, (SELECT COUNT(*) FROM kunjungan k WHERE k.id_dokter = d.id_dokter) AS jml
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D001' AND 'D100';

SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE', 'Q5_SESUDAH', 'TYPICAL'));


/* ANALISIS TRADE-OFF
   1. Kecepatan baca: untuk predikat selektif (id_poli = P01 dan gaji >= 20 juta, 1 baris dari 10.100),
      indeks komposit membuat Oracle masuk ke blok indeks P01 lalu berjalan hanya pada gaji besar,
      sehingga tidak perlu membaca seluruh tabel.
   2. Urutan kolom: id_poli (kesamaan) di depan dan gaji (rentang) di belakang. Urutan terbalik memaksa
      pembacaan seluruh rentang gaji besar untuk semua poli.
   3. Selektivitas: id_poli = P01 sendirian mengembalikan sekitar 20 persen baris (2.020 dari 10.100), tidak selektif.
      Kombinasi dengan gaji >= 20 juta yang membuat indeks bermanfaat.
   4. Predikat tidak selektif (LANGKAH 6): jika separuh baris tabel cocok, pemindaian penuh berurutan lebih murah
      daripada ribuan akses ROWID acak, jadi optimizer tetap memilih full table scan.
   5. Biaya tulis: setiap INSERT dan DELETE pada dokter harus memelihara semua indeks (PK, UNIQUE no_sip, indeks komposit).
      UPDATE pada kolom gaji atau id_poli memindahkan entri indeks. Karena itu 10.000 baris bangkitan dimuat
      sebelum indeks dibuat, dan indeks memakan ruang tambahan.
   6. Tidak layak diindeks: kolom berkardinalitas rendah (jenis_kelamin, metode_bayar), kolom CLOB
      (keluhan, diagnosis, tindakan), dan tabel kecil (poliklinik, obat).
   7. Indeks kunjungan(id_dokter) berguna untuk join, Q3, dan Q5 karena FK tidak diindeks otomatis oleh Oracle.
*/

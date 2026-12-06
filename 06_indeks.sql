-- 06_indeks.sql | Oracle: EXPLAIN PLAN + DBMS_XPLAN.DISPLAY. [analisis = DRAFT, lengkapi dengan rencana asli]
BEGIN
  BEGIN EXECUTE IMMEDIATE 'DROP INDEX idx_dokter_poli_gaji'; EXCEPTION WHEN OTHERS THEN NULL; END;
  BEGIN EXECUTE IMMEDIATE 'DROP INDEX idx_kunjungan_id_dokter'; EXCEPTION WHEN OTHERS THEN NULL; END;
  DBMS_STATS.GATHER_TABLE_STATS(SYS_CONTEXT('USERENV','CURRENT_SCHEMA'), 'DOKTER');
  DBMS_STATS.GATHER_TABLE_STATS(SYS_CONTEXT('USERENV','CURRENT_SCHEMA'), 'KUNJUNGAN');
END;
/

-- Predikat selektif (turunan Q1/Q4): dokter P01 bergaji >= 20 juta (sekitar 1 dari ~10.000 baris)
-- SEBELUM indeks
EXPLAIN PLAN FOR
SELECT id_dokter, nama, gaji FROM dokter WHERE id_poli = 'P01' AND gaji >= 20000000;
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY);
/* [SALIN RENCANA ASLI] Diharapkan: TABLE ACCESS FULL DOKTER (id_poli bukan kolom PK, tidak ada indeks yang cocok) */

CREATE INDEX idx_dokter_poli_gaji   ON dokter (id_poli, gaji);
-- indeks komposit B-tree
CREATE INDEX idx_kunjungan_id_dokter ON kunjungan (id_dokter);
-- B-tree untuk FK/join/Q3/Q5
BEGIN DBMS_STATS.GATHER_TABLE_STATS(SYS_CONTEXT('USERENV','CURRENT_SCHEMA'), 'DOKTER'); END;
/

-- SESUDAH indeks
EXPLAIN PLAN FOR
SELECT id_dokter, nama, gaji FROM dokter WHERE id_poli = 'P01' AND gaji >= 20000000;
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY);
/* [SALIN RENCANA ASLI] Diharapkan: INDEX RANGE SCAN IDX_DOKTER_POLI_GAJI + TABLE ACCESS BY INDEX ROWID (TC-07) */

/* ANALISIS (tulis ulang sendiri):
   - Sebelum: full scan membaca ~10.030 baris, sesudah: hanya rentang indeks (id_poli='P01', gaji>=20jt).
   - Jika predikat TIDAK selektif (mis. gaji > rata-rata, separuh baris), optimizer tetap memilih full scan karena
     banyak akses ROWID lebih mahal dari pemindaian penuh, perubahan rencana tidak dijamin.
   - Trade-off: setiap INSERT/UPDATE/DELETE pada dokter harus ikut memelihara dua indeks (PK dan indeks komposit),
     UPDATE kolom gaji/id_poli lebih mahal karena entri indeks dipindah. Indeks juga memakan ruang.
   - Tidak layak diindeks: kolom kardinalitas rendah (jenis_kelamin), kolom CLOB (keluhan, diagnosis, tindakan),
     dan tabel kecil (poliklinik, obat). Oracle sudah membuat indeks otomatis untuk PK dan UNIQUE, tetapi tidak untuk FK. */

-- Rencana untuk Q5-style (subquery per baris) - opsional dibandingkan
EXPLAIN PLAN FOR
SELECT d.nama, (SELECT COUNT(*) FROM kunjungan k WHERE k.id_dokter = d.id_dokter) AS jml
FROM dokter d WHERE d.id_dokter BETWEEN 'D001' AND 'D100';
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY);

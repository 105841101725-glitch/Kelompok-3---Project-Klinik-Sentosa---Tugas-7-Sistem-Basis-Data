-- 04_view.sql

-- v_dokter_publik: KEAMANAN. Tanpa kolom gaji. Updatable: view dari satu tabel, tanpa agregasi/DISTINCT/GROUP BY,
-- sehingga setiap baris view memetakan tepat satu baris tabel dokter.
CREATE OR REPLACE VIEW v_dokter_publik AS
SELECT id_dokter, no_sip, nama, spesialisasi, id_poli
FROM   dokter;

-- v_ringkasan_poliklinik: ABSTRAKSI. Agregasi per poli. TIDAK updatable: memakai JOIN, GROUP BY, dan fungsi agregat,
-- sehingga satu baris view mewakili banyak baris tabel.
CREATE OR REPLACE VIEW v_ringkasan_poliklinik AS
SELECT p.id_poli, p.nama_poli,
       COUNT(d.id_dokter)        AS jumlah_dokter,
       SUM(d.gaji)               AS total_gaji,
       ROUND(AVG(d.gaji), 2)     AS rata_gaji
FROM   poliklinik p LEFT JOIN dokter d ON d.id_poli = p.id_poli
GROUP  BY p.id_poli, p.nama_poli;

-- Bukti updatable: UPDATE melalui v_dokter_publik BERHASIL (1 baris)
UPDATE v_dokter_publik SET spesialisasi = 'Dokter Umum (Senior)' WHERE id_dokter = 'D004';
COMMIT;

-- Bukti non-updatable (jalankan manual di SQL Commands, salin galat asli):
--   UPDATE v_ringkasan_poliklinik SET jumlah_dokter = 99 WHERE id_poli = 'P01',
--   Diharapkan: ORA-01732: data manipulation operation not legal on this view
--   [SALIN GALAT ASLI DI SINI]

-- TC-05: hasil view harus identik dengan query agregasi asli -> hasil 0 baris berarti identik
SELECT * FROM (
  (SELECT id_poli, nama_poli, jumlah_dokter, total_gaji, rata_gaji FROM v_ringkasan_poliklinik
   MINUS
   SELECT p.id_poli, p.nama_poli, COUNT(d.id_dokter), SUM(d.gaji), ROUND(AVG(d.gaji),2)
   FROM poliklinik p LEFT JOIN dokter d ON d.id_poli = p.id_poli GROUP BY p.id_poli, p.nama_poli)
  UNION ALL
  (SELECT p.id_poli, p.nama_poli, COUNT(d.id_dokter), SUM(d.gaji), ROUND(AVG(d.gaji),2)
   FROM poliklinik p LEFT JOIN dokter d ON d.id_poli = p.id_poli GROUP BY p.id_poli, p.nama_poli
   MINUS
   SELECT id_poli, nama_poli, jumlah_dokter, total_gaji, rata_gaji FROM v_ringkasan_poliklinik)
);

SELECT id_poli, nama_poli, jumlah_dokter, total_gaji, rata_gaji FROM v_ringkasan_poliklinik ORDER BY id_poli;

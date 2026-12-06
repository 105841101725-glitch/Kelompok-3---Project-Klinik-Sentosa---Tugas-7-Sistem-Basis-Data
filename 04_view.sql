-- 04_view.sql | Oracle (APEX) | Jalankan SETELAH 01_ddl.sql dan 02_dml.sql
-- Catatan: jangan memakai titik koma atau ampersand di dalam komentar (parser SQL Scripts APEX).

-- ---------------------------------------------------------------------------
-- View 1: v_dokter_publik  (tujuan: KEAMANAN)
-- Kebutuhan  : staf administrasi hanya perlu daftar dokter, kolom gaji (data sensitif) tidak boleh terlihat.
-- Teknik     : view atas satu tabel tanpa kolom gaji.
-- Updatable  : YA. View dari satu tabel, tanpa DISTINCT, GROUP BY, agregasi, atau join, sehingga setiap baris view
--              memetakan tepat satu baris tabel dokter dan Oracle dapat menerjemahkan UPDATE view menjadi UPDATE tabel.
-- Batasan    : INSERT lewat view gagal ORA-01400 karena kolom gaji NOT NULL tidak ada di view.
--              View ini juga tanpa WITH CHECK OPTION, jadi pemegang hak UPDATE dapat memindahkan dokter ke poli lain.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_dokter_publik AS
SELECT id_dokter, no_sip, nama, spesialisasi, id_poli
FROM   dokter;

-- ---------------------------------------------------------------------------
-- View 2: v_ringkasan_poliklinik  (tujuan: ABSTRAKSI)
-- Kebutuhan  : manajemen ingin ringkasan jumlah dokter dan gaji per poli tanpa menulis ulang agregasi tiap kali.
-- Teknik     : LEFT JOIN agar poli tanpa dokter (P06) tetap tampil dengan jumlah_dokter = 0.
--              COUNT(d.id_dokter) menghasilkan 0, sedangkan SUM dan AVG himpunan kosong menghasilkan NULL.
-- Updatable  : TIDAK. Satu baris view mewakili banyak baris dokter (GROUP BY, agregasi, dan join),
--              sehingga Oracle tidak tahu baris tabel mana yang harus diubah.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_ringkasan_poliklinik AS
SELECT p.id_poli, p.nama_poli,
       COUNT(d.id_dokter)        AS jumlah_dokter,
       SUM(d.gaji)               AS total_gaji,
       ROUND(AVG(d.gaji), 2)     AS rata_gaji
FROM   poliklinik p
LEFT   JOIN dokter d ON d.id_poli = p.id_poli
GROUP  BY p.id_poli, p.nama_poli;

-- ---------------------------------------------------------------------------
-- Bukti updatable (KU-5): UPDATE melalui v_dokter_publik BERHASIL, 1 baris terdampak.
-- Dampak data: spesialisasi D004 berubah. Untuk kembali ke kondisi awal jalankan ulang 01_ddl.sql lalu 02_dml.sql.
-- ---------------------------------------------------------------------------
UPDATE v_dokter_publik SET spesialisasi = 'Dokter Umum (Senior)' WHERE id_dokter = 'D004';
COMMIT;

-- Bukti non-updatable (KU-5): jalankan MANUAL di SQL Commands lalu salin galat aslinya ke bawah.
--   UPDATE v_ringkasan_poliklinik SET jumlah_dokter = 99 WHERE id_poli = 'P01'
--   Diharapkan: ORA-01732: data manipulation operation not legal on this view
--   GALAT ASLI: Error at line 1/8: ORA-01732: data manipulation operation not legal on this view
--   Penyebab  : view memuat GROUP BY, fungsi agregat, dan join sehingga tidak ada pemetaan satu baris ke satu baris.

-- ---------------------------------------------------------------------------
-- TC-05: isi view harus identik dengan query agregasi aslinya.
-- Hasil 0 baris berarti identik (selisih simetris kosong). Tanpa SELECT bintang.
-- ---------------------------------------------------------------------------
WITH dari_view AS (
  SELECT id_poli, nama_poli, jumlah_dokter, total_gaji, rata_gaji
  FROM   v_ringkasan_poliklinik),
asli AS (
  SELECT p.id_poli, p.nama_poli,
         COUNT(d.id_dokter)    AS jumlah_dokter,
         SUM(d.gaji)           AS total_gaji,
         ROUND(AVG(d.gaji), 2) AS rata_gaji
  FROM   poliklinik p
  LEFT   JOIN dokter d ON d.id_poli = p.id_poli
  GROUP  BY p.id_poli, p.nama_poli)
SELECT 'hanya di view' AS sumber, x.id_poli, x.nama_poli, x.jumlah_dokter, x.total_gaji, x.rata_gaji
FROM  (SELECT id_poli, nama_poli, jumlah_dokter, total_gaji, rata_gaji FROM dari_view
       MINUS
       SELECT id_poli, nama_poli, jumlah_dokter, total_gaji, rata_gaji FROM asli) x
UNION ALL
SELECT 'hanya di query asli', y.id_poli, y.nama_poli, y.jumlah_dokter, y.total_gaji, y.rata_gaji
FROM  (SELECT id_poli, nama_poli, jumlah_dokter, total_gaji, rata_gaji FROM asli
       MINUS
       SELECT id_poli, nama_poli, jumlah_dokter, total_gaji, rata_gaji FROM dari_view) y;

-- Isi view ringkasan (P06 tampil dengan jumlah_dokter = 0 dan total_gaji, rata_gaji NULL)
SELECT id_poli, nama_poli, jumlah_dokter, total_gaji, rata_gaji
FROM   v_ringkasan_poliklinik
ORDER  BY id_poli;

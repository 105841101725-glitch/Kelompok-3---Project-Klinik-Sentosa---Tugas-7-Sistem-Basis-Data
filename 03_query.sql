-- ============================================================================
-- 03_query.sql | Oracle | Q1-Q5 (wajib) + S1-S34 (tambahan) subquery
-- Cara menjalankan: gunakan RUN SCRIPT (F5 di SQL Developer, SQL Scripts di APEX).
-- Setiap statement di bawah dipisah titik koma dan diberi label sendiri (misal S19a, S19b),
-- jadi jika dijalankan satu per satu di mode Run Statement tidak lagi muncul ORA-03405.
-- Pengecualian: S28 memakai blok PL/SQL dan DDL, jalankan sebagai script.
-- Catatan teknis: jangan menulis titik koma atau tanda ampersand di dalam komentar,
-- karena parser SQL Scripts memecah pernyataan pada titik koma.
-- Hasil eksekusi tiap query disimpan di folder "output query".
-- ============================================================================


-- ############################################################################
-- BAGIAN 1. Q1 - Q5 (query wajib)
-- ############################################################################

-- Q1
-- Kebutuhan  : dokter yang gajinya di atas rata-rata seluruh dokter (10 teratas).
-- Dekomposisi: (1) subquery menghitung AVG(gaji) semua dokter menjadi satu angka,
--              (2) query luar menyaring gaji > angka itu, mengurutkan, lalu memotong 10 baris.
-- Teknik     : single-row subquery di WHERE, independen. Aman memakai > karena AVG tanpa GROUP BY
--              selalu menghasilkan tepat 1 baris. Jika subquery mengembalikan lebih dari 1 baris, muncul ORA-01427.
-- Alternatif : CROSS JOIN ke (SELECT AVG(gaji) ...) atau AVG(gaji) OVER (), tetapi subquery paling ringkas dan nilainya dinamis.
-- Performa   : subquery independen, dievaluasi 1 kali. ORDER BY memakai tie-breaker id_dokter agar urutan deterministik.
-- Hasil yang diharapkan: 10 baris, urut gaji menurun, D070 (25.000.000) di puncak. Jumlah Q1 penuh sekitar 4.750.

SELECT d.id_dokter, d.nama, d.gaji
FROM   dokter d
WHERE  d.gaji > (SELECT AVG(gaji) FROM dokter)
ORDER  BY d.gaji DESC, d.id_dokter
FETCH FIRST 10 ROWS ONLY;


-- Q1b (pemeriksaan TC-03)
-- Kebutuhan  : membuktikan jumlah baris Q1 penuh sama dengan hitung manual lewat join ke nilai rata-rata.
-- Hasil yang diharapkan: kolom jumlah_q1 sama dengan jumlah_manual.

SELECT (SELECT COUNT(*) FROM dokter WHERE gaji > (SELECT AVG(gaji) FROM dokter)) AS jumlah_q1,
       (SELECT COUNT(*) FROM dokter d JOIN (SELECT AVG(gaji) AS rata FROM dokter) r ON d.gaji > r.rata) AS jumlah_manual
FROM   dual;


-- Q2
-- Kebutuhan  : dokter yang gajinya melebihi SEMUA gaji dokter di Poli Anak (P02).
-- Dekomposisi: (1) subquery mengambil seluruh gaji dokter P02 (banyak baris),
--              (2) query luar meloloskan dokter yang gajinya lebih besar dari setiap nilai itu.
-- Teknik     : multiple-row subquery dengan > ALL (setara > MAX). > ANY berarti lebih besar dari minimal salah satu
--              (setara > MIN), hasilnya jauh lebih banyak. Subquery kosong: ALL bernilai TRUE untuk semua baris,
--              ANY bernilai FALSE.
-- Alternatif : gaji > (SELECT MAX(gaji) ...) lebih mudah dibaca optimizer, tetapi ALL menyatakan maksud dengan jelas.
-- Performa   : subquery independen dievaluasi sekali. Indeks komposit (id_poli, gaji) membantu.
-- Hasil yang diharapkan: 21 baris (gaji tertinggi P02 = 18.000.000, yang melebihinya: 20 dokter P04 dan D004), D070 teratas.

SELECT d.id_dokter, d.nama, d.id_poli, d.gaji
FROM   dokter d
WHERE  d.gaji > ALL (SELECT gaji FROM dokter WHERE id_poli = 'P02')
ORDER  BY d.gaji DESC, d.id_dokter;


-- Q3
-- Kebutuhan  : poliklinik yang tidak memiliki kunjungan sama sekali (lewat dokter-dokternya).
-- Dekomposisi: (1) untuk tiap poli, cari pasangan dokter-kunjungan di poli itu,
--              (2) tampilkan poli yang pencariannya kosong.
-- Teknik     : correlated subquery dengan NOT EXISTS. NOT IN berbahaya bila subquery mengandung NULL
--              (hasil menjadi UNKNOWN sehingga tidak ada baris lolos). NOT EXISTS aman terhadap NULL.
-- Alternatif : LEFT JOIN ... WHERE k.id_kunjungan IS NULL dengan rantai poliklinik-dokter-kunjungan, hasil sama tetapi lebih panjang.
-- Performa   : dievaluasi per baris poli (hanya 6 poli). Indeks kunjungan(id_dokter) dan dokter(id_poli) membantu.
-- Hasil yang diharapkan: 2 baris, P05 Poli Mata dan P06 Poli THT.

SELECT p.id_poli, p.nama_poli
FROM   poliklinik p
WHERE  NOT EXISTS (SELECT 1
                   FROM   dokter d JOIN kunjungan k ON k.id_dokter = d.id_dokter
                   WHERE  d.id_poli = p.id_poli)
ORDER  BY p.id_poli;

-- Uji TC-04 (manual): INSERT INTO poliklinik VALUES ('P07','Poli Baru'), jalankan Q3 lagi, P07 harus muncul, lalu ROLLBACK atau DELETE.


-- Q4
-- Kebutuhan  : poliklinik yang rata-rata gaji dokternya di atas rata-rata gaji seluruh klinik.
-- Dekomposisi: (1) inline view menghitung jumlah dan rata-rata gaji per poli,
--              (2) JOIN ke poliklinik untuk nama, (3) subquery di WHERE memberi pembanding global.
-- Teknik     : subquery di FROM (inline view) + agregasi + JOIN, ditambah subquery skalar di WHERE.
--              Rata-rata global adalah rata-rata semua dokter, bukan rata-rata dari rata-rata poli.
-- Alternatif : GROUP BY id_poli HAVING AVG(gaji) > (SELECT AVG(gaji) FROM dokter) lalu JOIN nama. Hasil setara.
-- Performa   : satu kali GROUP BY id_poli atas 10.100 baris. Indeks (id_poli, gaji) dapat dibaca tanpa menyentuh tabel.
-- Hasil yang diharapkan: 2 baris, P05 (rata-rata sekitar 15,0 juta) dan P04 (sekitar 11,8 juta). P06 tidak muncul.

SELECT p.nama_poli, r.jumlah_dokter, ROUND(r.rata_gaji, 2) AS rata_gaji
FROM   (SELECT id_poli, COUNT(*) AS jumlah_dokter, AVG(gaji) AS rata_gaji
        FROM   dokter GROUP BY id_poli) r
JOIN   poliklinik p ON p.id_poli = r.id_poli
WHERE  r.rata_gaji > (SELECT AVG(gaji) FROM dokter)
ORDER  BY r.rata_gaji DESC;


-- Q5
-- Kebutuhan  : nama dokter (100 dokter manual) beserta jumlah kunjungannya, dokter tanpa kunjungan tampil 0.
-- Dekomposisi: (1) untuk tiap dokter, subquery skalar menghitung kunjungannya, (2) urutkan dari yang terbanyak.
-- Teknik     : subquery skalar berkorelasi di SELECT. COUNT(*) pada himpunan kosong menghasilkan 0 (bukan NULL),
--              jadi dokter tanpa kunjungan tampil 0 tanpa LEFT JOIN. Filter BETWEEN D001 dan D100 membatasi ke dokter manual.
-- Alternatif : LEFT JOIN + GROUP BY id_dokter dengan COUNT(k.id_kunjungan) (bukan COUNT(*)). Pada data besar sering lebih efisien.
-- Performa   : subquery dijalankan sekali per baris dokter (100 kali). Indeks idx_kunjungan_id_dokter mengurangi biaya tiap evaluasi.
-- Hasil yang diharapkan: 100 baris, kunjungan maksimum 6 (3 dokter), dan 47 dokter bernilai 0.

SELECT d.nama AS nama_dokter,
       (SELECT COUNT(*) FROM kunjungan k WHERE k.id_dokter = d.id_dokter) AS jumlah_kunjungan
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
ORDER  BY jumlah_kunjungan DESC, d.nama;


-- ############################################################################
-- BAGIAN 2. S1 - S34 (query subquery tambahan)
-- ############################################################################

-- ---------------------------------------------------------------------------
-- A. Subquery baris tunggal
-- ---------------------------------------------------------------------------

-- S1
-- Kebutuhan  : dokter dengan gaji tertinggi di seluruh klinik.
-- Dekomposisi: (1) subquery mencari MAX(gaji), (2) query luar mengambil dokter dengan gaji sama persis.
-- Teknik     : single-row subquery di WHERE. MAX tanpa GROUP BY selalu satu baris, jadi = aman.
-- Alternatif : ORDER BY gaji DESC FETCH FIRST 1 ROW ONLY, tetapi hanya mengambil satu baris walau ada seri.
-- Performa   : subquery independen, dievaluasi sekali.
-- Hasil yang diharapkan: D070 (25.000.000).

SELECT d.id_dokter, d.nama, d.id_poli, d.gaji
FROM   dokter d
WHERE  d.gaji = (SELECT MAX(gaji) FROM dokter);


-- S2
-- Kebutuhan  : selisih gaji dokter P04 terhadap rata-rata gaji klinik.
-- Dekomposisi: (1) subquery skalar menghitung AVG(gaji), (2) kurangkan dari gaji tiap dokter.
-- Teknik     : subquery skalar tak berkorelasi di SELECT, dievaluasi sekali lalu dipakai ulang tiap baris.
-- Alternatif : AVG(gaji) OVER () di fungsi analitik.
-- Performa   : satu kali pembacaan tabel untuk rata-rata.
-- Hasil yang diharapkan: 5 baris dengan selisih positif (gaji P04 manual 18,8 sampai 25 juta).

SELECT d.id_dokter, d.nama, d.gaji,
       ROUND(d.gaji - (SELECT AVG(gaji) FROM dokter), 0) AS selisih_dari_rata_klinik
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D061' AND 'D080'
ORDER  BY selisih_dari_rata_klinik DESC, d.id_dokter
FETCH FIRST 5 ROWS ONLY;


-- S3
-- Kebutuhan  : dokter manual bergaji tertinggi di setiap poli.
-- Dekomposisi: (1) subquery mencari MAX(gaji) per poli, (2) query luar mencocokkan pasangan (id_poli, gaji).
-- Teknik     : subquery multi-kolom (pairwise) dengan IN. Bentuk gaji = (SELECT MAX ... GROUP BY id_poli) gagal ORA-01427.
-- Alternatif : fungsi analitik RANK() OVER (PARTITION BY id_poli ORDER BY gaji DESC).
-- Performa   : indeks (id_poli, gaji) membantu agregasi per poli. Filter D001-D100 mencegah seri dari dokter bangkitan.
-- Hasil yang diharapkan: satu baris per poli P01-P05 kecuali ada seri gaji maksimum.
-- Bentuk berikut GAGAL dengan ORA-01427 karena subquery menghasilkan satu baris per poli:
--   SELECT nama FROM dokter WHERE gaji = (SELECT MAX(gaji) FROM dokter GROUP BY id_poli)

SELECT d.id_poli, d.id_dokter, d.nama, d.gaji
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
  AND  (d.id_poli, d.gaji) IN (SELECT id_poli, MAX(gaji)
                               FROM   dokter
                               WHERE  id_dokter BETWEEN 'D001' AND 'D100'
                               GROUP  BY id_poli)
ORDER  BY d.id_poli;


-- S4
-- Kebutuhan  : poli dengan jumlah kunjungan terbanyak.
-- Dekomposisi: (1) hitung kunjungan per poli, (2) subquery di HAVING mencari nilai terbesarnya.
-- Teknik     : subquery di HAVING dengan fungsi grup bersarang MAX(COUNT(*)). HAVING menyaring setelah pengelompokan.
-- Alternatif : inline view dengan RANK() lalu filter peringkat 1.
-- Performa   : dua kali agregasi atas join kunjungan-dokter, indeks kunjungan(id_dokter) membantu join.
-- Hasil yang diharapkan: P01 dengan 42 kunjungan.

SELECT d.id_poli, COUNT(*) AS jumlah_kunjungan
FROM   kunjungan k
JOIN   dokter d ON d.id_dokter = k.id_dokter
GROUP  BY d.id_poli
HAVING COUNT(*) = (SELECT MAX(COUNT(*))
                   FROM   kunjungan k2
                   JOIN   dokter d2 ON d2.id_dokter = k2.id_dokter
                   GROUP  BY d2.id_poli);


-- S5
-- Kebutuhan  : kunjungan pada tanggal terakhir yang tercatat.
-- Dekomposisi: (1) subquery mencari MAX(tgl_kunjungan), (2) query luar mengambil semua kunjungan pada tanggal itu.
-- Teknik     : single-row subquery di WHERE dengan =, supaya seluruh kunjungan pada tanggal tersebut ikut tampil.
-- Alternatif : FETCH FIRST 1 ROW ONLY hanya akan menampilkan satu baris.
-- Performa   : subquery independen, dievaluasi sekali.
-- Hasil yang diharapkan: kunjungan tanggal 04-12-2026 (KJ2026-0011).

SELECT k.id_kunjungan, k.tgl_kunjungan, k.id_rmedis, k.id_dokter
FROM   kunjungan k
WHERE  k.tgl_kunjungan = (SELECT MAX(tgl_kunjungan) FROM kunjungan)
ORDER  BY k.id_kunjungan;


-- S6
-- Kebutuhan  : pembayaran dengan biaya di atas rata-rata biaya konsultasi.
-- Dekomposisi: (1) subquery menghitung AVG(biaya_konsultasi), (2) query luar menyaring dan mengurutkan.
-- Teknik     : single-row subquery di WHERE, pola sama dengan Q1 pada tabel transaksi.
-- Alternatif : AVG(...) OVER () di inline view.
-- Performa   : subquery independen, dievaluasi sekali. Tarif seragam per poli sehingga banyak seri, tie-breaker id_pembayaran dipakai.
-- Hasil yang diharapkan: 10 baris dengan biaya tertinggi (150.000).

SELECT b.id_pembayaran, b.biaya_konsultasi, b.metode_bayar, b.id_kunjungan
FROM   pembayaran b
WHERE  b.biaya_konsultasi > (SELECT AVG(biaya_konsultasi) FROM pembayaran)
ORDER  BY b.biaya_konsultasi DESC, b.id_pembayaran
FETCH FIRST 10 ROWS ONLY;


-- ---------------------------------------------------------------------------
-- B. Subquery baris jamak (IN, NOT IN, ANY, ALL)
-- ---------------------------------------------------------------------------

-- S7
-- Kebutuhan  : pasien yang pernah berkunjung ke Poli Gigi (P03).
-- Dekomposisi: (1) subquery mengambil id_rmedis dari kunjungan ke dokter P03, (2) query luar mencocokkan dengan IN.
-- Teknik     : multiple-row subquery dengan IN (semi-join), setiap pasien muncul sekali.
-- Alternatif : JOIN dengan DISTINCT, atau EXISTS.
-- Performa   : subquery independen, dievaluasi sekali. Indeks kunjungan(id_dokter) membantu.
-- Hasil yang diharapkan: daftar pasien unik yang pernah ke P03, tanpa duplikat. Angka pasti lihat folder output query.

SELECT ps.id_rmedis, ps.nama_depan || ' ' || ps.nama_belakang AS pasien
FROM   pasien ps
WHERE  ps.id_rmedis IN (SELECT k.id_rmedis
                        FROM   kunjungan k
                        JOIN   dokter d ON d.id_dokter = k.id_dokter
                        WHERE  d.id_poli = 'P03')
ORDER  BY ps.id_rmedis;


-- S8
-- Kebutuhan  : jumlah pasien yang belum pernah berkunjung, dihitung dengan dua cara.
-- Dekomposisi: (1) NOT IN terhadap himpunan id_rmedis di kunjungan, (2) NOT EXISTS berkorelasi.
-- Teknik     : NOT IN aman di sini karena kunjungan.id_rmedis NOT NULL. NOT EXISTS tahan terhadap NULL.
-- Alternatif : LEFT JOIN ... WHERE k.id_rmedis IS NULL.
-- Performa   : keduanya biasanya diubah optimizer menjadi anti-join.
-- Hasil yang diharapkan: dua angka sama (TC-14).

SELECT 'NOT IN' AS cara, COUNT(*) AS pasien_belum_berkunjung
FROM   pasien
WHERE  id_rmedis NOT IN (SELECT id_rmedis FROM kunjungan)
UNION ALL
SELECT 'NOT EXISTS', COUNT(*)
FROM   pasien ps
WHERE  NOT EXISTS (SELECT 1 FROM kunjungan k WHERE k.id_rmedis = ps.id_rmedis);


-- S9
-- Kebutuhan  : obat yang harganya melebihi semua obat berbentuk sachet.
-- Dekomposisi: (1) subquery mengambil harga obat sachet, (2) bandingkan dengan > ALL, > ANY, dan > MAX.
-- Teknik     : multiple-row subquery. Obat sachet hanya OB029 (2.500) dan OB030 (3.000), jadi > ALL berarti di atas 3.000.
--              Subquery kosong membuat > ALL bernilai TRUE untuk semua baris.
-- Alternatif : > (SELECT MAX(harga) ...) memberi hasil sama dengan > ALL.
-- Performa   : subquery independen, dievaluasi sekali.
-- Hasil yang diharapkan: baris pertama dan ketiga sama, baris kedua (> ANY) lebih besar atau sama.

SELECT '> ALL satuan sachet' AS kriteria, COUNT(*) AS jumlah_obat
FROM   obat
WHERE  harga > ALL (SELECT harga FROM obat WHERE satuan = 'sachet')
UNION ALL
SELECT '> ANY satuan sachet', COUNT(*)
FROM   obat
WHERE  harga > ANY (SELECT harga FROM obat WHERE satuan = 'sachet')
UNION ALL
SELECT 'setara > MAX sachet', COUNT(*)
FROM   obat
WHERE  harga > (SELECT MAX(harga) FROM obat WHERE satuan = 'sachet');


-- S10
-- Kebutuhan  : membuktikan jebakan NULL pada NOT IN (poli tanpa dokter).
-- Dekomposisi: (1) NOT IN dengan himpunan yang disuntik NULL, (2) NOT IN dengan NULL disaring, (3) NOT EXISTS.
-- Teknik     : x NOT IN (a, b, NULL) tidak pernah TRUE, hasilnya 0 baris. NULL disuntik lewat UNION ALL SELECT NULL FROM dual
--              karena dokter.id_poli sebenarnya NOT NULL.
-- Alternatif : NOT EXISTS selalu aman.
-- Performa   : ketiganya membaca tabel dokter, bedanya hanya pada ketahanan terhadap NULL.
-- Hasil yang diharapkan: 0, 1, 1 (TC-09).

SELECT 'NOT IN, subquery mengandung NULL' AS cara, COUNT(*) AS poli_tanpa_dokter
FROM   poliklinik
WHERE  id_poli NOT IN (SELECT id_poli FROM dokter UNION ALL SELECT NULL FROM dual)
UNION ALL
SELECT 'NOT IN, NULL disaring', COUNT(*)
FROM   poliklinik
WHERE  id_poli NOT IN (SELECT id_poli FROM dokter WHERE id_poli IS NOT NULL)
UNION ALL
SELECT 'NOT EXISTS (kebal NULL)', COUNT(*)
FROM   poliklinik p
WHERE  NOT EXISTS (SELECT 1 FROM dokter d WHERE d.id_poli = p.id_poli);


-- S11
-- Kebutuhan  : berapa dokter yang pernah menangani kunjungan, dihitung dengan empat cara.
-- Dekomposisi: IN, EXISTS, JOIN dengan DISTINCT, dan JOIN tanpa DISTINCT.
-- Teknik     : IN dan EXISTS adalah semi-join sehingga satu dokter dihitung sekali. JOIN tanpa DISTINCT menggandakan baris.
-- Alternatif : seluruh bentuk di atas adalah alternatif satu sama lain.
-- Performa   : indeks kunjungan(id_dokter) membantu semua bentuk.
-- Hasil yang diharapkan: 53, 53, 53, 150 (TC-08).

SELECT 'IN' AS cara, COUNT(*) AS dokter
FROM   dokter d
WHERE  d.id_dokter IN (SELECT id_dokter FROM kunjungan)
UNION ALL
SELECT 'EXISTS', COUNT(*)
FROM   dokter d
WHERE  EXISTS (SELECT 1 FROM kunjungan k WHERE k.id_dokter = d.id_dokter)
UNION ALL
SELECT 'JOIN + DISTINCT', COUNT(DISTINCT d.id_dokter)
FROM   dokter d
JOIN   kunjungan k ON k.id_dokter = d.id_dokter
UNION ALL
SELECT 'JOIN tanpa DISTINCT (baris ganda)', COUNT(*)
FROM   dokter d
JOIN   kunjungan k ON k.id_dokter = d.id_dokter;


-- ---------------------------------------------------------------------------
-- C. Subquery multi-kolom (pairwise)
-- ---------------------------------------------------------------------------

-- S12
-- Kebutuhan  : kunjungan terakhir tiap pasien.
-- Dekomposisi: (1) subquery mencari MAX(tgl_kunjungan) per pasien, (2) query luar mencocokkan pasangan (id_rmedis, tanggal).
-- Teknik     : subquery multi-kolom dengan IN, kedua kolom harus cocok pada baris subquery yang sama.
-- Alternatif : ROW_NUMBER() OVER (PARTITION BY id_rmedis ORDER BY tgl_kunjungan DESC).
-- Performa   : satu kali agregasi per pasien.
-- Hasil yang diharapkan: 10 baris. Bila satu pasien punya dua kunjungan pada tanggal terakhir yang sama, keduanya tampil.

SELECT ps.nama_depan || ' ' || ps.nama_belakang AS pasien,
       k.tgl_kunjungan, k.id_dokter
FROM   kunjungan k
JOIN   pasien ps ON ps.id_rmedis = k.id_rmedis
WHERE  (k.id_rmedis, k.tgl_kunjungan) IN (SELECT id_rmedis, MAX(tgl_kunjungan)
                                          FROM   kunjungan
                                          GROUP  BY id_rmedis)
ORDER  BY k.tgl_kunjungan DESC, pasien
FETCH FIRST 10 ROWS ONLY;


-- S13
-- Kebutuhan  : membandingkan hasil subquery berpasangan dan tidak berpasangan.
-- Dekomposisi: (1) (id_rmedis, tanggal) IN subquery pasangan, (2) id_rmedis IN dan tanggal IN secara terpisah.
-- Teknik     : bentuk tidak berpasangan mencocokkan kolom terpisah sehingga meloloskan kunjungan pasien lain.
-- Alternatif : tidak ada, ini perbandingan dua bentuk.
-- Performa   : keduanya membaca tabel kunjungan beberapa kali.
-- Hasil yang diharapkan: angka tidak berpasangan lebih besar atau sama dengan angka berpasangan.

SELECT 'Berpasangan: (pasien, tanggal) IN (...)' AS cara, COUNT(*) AS baris
FROM   kunjungan
WHERE  (id_rmedis, tgl_kunjungan) IN (SELECT id_rmedis, MAX(tgl_kunjungan)
                                      FROM   kunjungan
                                      GROUP  BY id_rmedis)
UNION ALL
SELECT 'Tidak berpasangan: pasien IN (...) AND tanggal IN (...)', COUNT(*)
FROM   kunjungan
WHERE  id_rmedis     IN (SELECT id_rmedis FROM kunjungan)
  AND  tgl_kunjungan IN (SELECT MAX(tgl_kunjungan) FROM kunjungan GROUP BY id_rmedis);


-- ---------------------------------------------------------------------------
-- D. Subquery berkorelasi
-- ---------------------------------------------------------------------------

-- S14
-- Kebutuhan  : dokter bergaji di atas rata-rata poli-nya sendiri.
-- Dekomposisi: (1) untuk tiap dokter, subquery menghitung AVG(gaji) poli yang sama, (2) bandingkan.
-- Teknik     : correlated subquery di WHERE, korelasi lewat d.id_poli.
-- Alternatif : AVG(gaji) OVER (PARTITION BY id_poli) di inline view, membaca tabel sekali.
-- Performa   : hanya 5 nilai id_poli berbeda sehingga hasil subquery dapat dipakai ulang (scalar subquery caching).
-- Hasil yang diharapkan: 10 baris dengan gaji tertinggi di atas rata-rata poli masing-masing.

SELECT d.id_poli, d.id_dokter, d.nama, d.gaji
FROM   dokter d
WHERE  d.gaji > (SELECT AVG(d2.gaji) FROM dokter d2 WHERE d2.id_poli = d.id_poli)
ORDER  BY d.gaji DESC, d.id_dokter
FETCH FIRST 10 ROWS ONLY;


-- S15
-- Kebutuhan  : pasien yang kunjungannya di atas rata-rata kunjungan per pasien.
-- Dekomposisi: (1) subquery menghitung kunjungan per pasien lalu merata-ratakannya, (2) HAVING membandingkan.
-- Teknik     : subquery di HAVING dengan AVG(COUNT(*)). Pasien tanpa kunjungan tidak masuk rata-rata.
-- Alternatif : inline view yang menghitung kunjungan per pasien lalu AVG di luar.
-- Performa   : dua kali agregasi atas tabel kunjungan (150 baris).
-- Hasil yang diharapkan: pasien dengan jumlah kunjungan di atas rata-rata, urut menurun. Angka pasti lihat folder output query.

SELECT ps.id_rmedis,
       ps.nama_depan || ' ' || ps.nama_belakang AS pasien,
       COUNT(*) AS jumlah_kunjungan
FROM   kunjungan k
JOIN   pasien ps ON ps.id_rmedis = k.id_rmedis
GROUP  BY ps.id_rmedis, ps.nama_depan, ps.nama_belakang
HAVING COUNT(*) > (SELECT AVG(COUNT(*)) FROM kunjungan GROUP BY id_rmedis)
ORDER  BY jumlah_kunjungan DESC, ps.id_rmedis;


-- S16
-- Kebutuhan  : peringkat dokter manual menurut jumlah kunjungan.
-- Dekomposisi: (1) WITH menghitung kunjungan per dokter, (2) peringkat = jumlah dokter yang kunjungannya lebih banyak + 1,
--              (3) bandingkan dengan RANK().
-- Teknik     : subquery skalar berkorelasi + WITH. COUNT(k.id_kunjungan) agar dokter tanpa kunjungan bernilai 0.
-- Alternatif : RANK() OVER (ORDER BY kunjungan DESC) lebih efisien karena sekali baca.
-- Performa   : subquery berkorelasi dievaluasi per dokter (100 kali), RANK() hanya satu kali.
-- Hasil yang diharapkan: tiga dokter dengan 6 kunjungan (D022, D058, D059) berperingkat 1, kedua kolom peringkat identik.

WITH per_dokter AS (
  SELECT d.id_dokter, d.nama, COUNT(k.id_kunjungan) AS kunjungan
  FROM   dokter d
  LEFT   JOIN kunjungan k ON k.id_dokter = d.id_dokter
  WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
  GROUP  BY d.id_dokter, d.nama)
SELECT pd.nama,
       pd.kunjungan,
       (SELECT COUNT(*) + 1 FROM per_dokter x WHERE x.kunjungan > pd.kunjungan) AS peringkat_subquery,
       RANK() OVER (ORDER BY pd.kunjungan DESC)                                 AS peringkat_rank
FROM   per_dokter pd
ORDER  BY pd.kunjungan DESC, pd.nama
FETCH FIRST 10 ROWS ONLY;


-- S17
-- Kebutuhan  : profil tiap poliklinik (jumlah dokter, jumlah kunjungan, pendapatan konsultasi).
-- Dekomposisi: tiga subquery skalar berkorelasi pada p.id_poli.
-- Teknik     : subquery skalar di SELECT. COUNT himpunan kosong bernilai 0, SUM himpunan kosong NULL sehingga dibungkus NVL.
-- Alternatif : LEFT JOIN berantai dengan GROUP BY, tetapi tiga agregat dari tabel berbeda mudah menggandakan baris.
-- Performa   : tiga subquery dievaluasi per poli (hanya 6 baris).
-- Hasil yang diharapkan: P05 dan P06 tetap tampil. Kunjungan P01-P04 = 42, 32, 38, 38.

SELECT p.id_poli, p.nama_poli,
       (SELECT COUNT(*) FROM dokter d WHERE d.id_poli = p.id_poli)               AS jumlah_dokter,
       (SELECT COUNT(*)
        FROM   kunjungan k JOIN dokter d ON d.id_dokter = k.id_dokter
        WHERE  d.id_poli = p.id_poli)                                            AS jumlah_kunjungan,
       (SELECT NVL(SUM(b.biaya_konsultasi), 0)
        FROM   pembayaran b
        JOIN   kunjungan k ON k.id_kunjungan = b.id_kunjungan
        JOIN   dokter d    ON d.id_dokter = k.id_dokter
        WHERE  d.id_poli = p.id_poli)                                            AS pendapatan_konsultasi
FROM   poliklinik p
ORDER  BY p.id_poli;


-- ---------------------------------------------------------------------------
-- E. EXISTS, NOT EXISTS, pembagian relasional
-- ---------------------------------------------------------------------------

-- S18
-- Kebutuhan  : dokter manual yang pernah menangani resep berisi obat mahal (harga di atas 20.000).
-- Dekomposisi: (1) subquery menelusuri kunjungan-resep-detail-obat milik dokter itu, (2) EXISTS menguji ada atau tidak.
-- Teknik     : correlated subquery dengan EXISTS, berhenti begitu menemukan satu baris cocok.
-- Alternatif : IN dengan subquery daftar id_dokter, atau JOIN dengan DISTINCT.
-- Performa   : dievaluasi per dokter (100 kali), indeks kunjungan(id_dokter) membantu.
-- Hasil yang diharapkan: daftar dokter manual yang pernah meresepkan obat berharga di atas 20.000. Angka pasti lihat folder output query.

SELECT d.id_dokter, d.nama
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
  AND  EXISTS (SELECT 1
               FROM   kunjungan k
               JOIN   resep r         ON r.id_kunjungan = k.id_kunjungan
               JOIN   detail_resep dr ON dr.id_resep = r.id_resep
               JOIN   obat o          ON o.id_obat = dr.id_obat
               WHERE  k.id_dokter = d.id_dokter
                 AND  o.harga > 20000)
ORDER  BY d.id_dokter;


-- S19a
-- Kebutuhan  : jumlah kunjungan yang tidak punya pembayaran dan yang tidak punya resep.
-- Dekomposisi: (1) NOT EXISTS ke pembayaran, (2) NOT EXISTS ke resep, digabung UNION ALL.
-- Teknik     : correlated subquery dengan NOT EXISTS (anti-join), mengaudit relasi 1:0..1 kunjungan-pembayaran.
-- Alternatif : LEFT JOIN ... IS NULL, atau NOT IN karena kolom NOT NULL.
-- Performa   : UNIQUE pada pembayaran.id_kunjungan sudah berindeks sehingga pencarian cepat.
-- Hasil yang diharapkan: 27 dan 41 (150 dikurangi 123 pembayaran, dikurangi 109 resep) (TC-12).

SELECT 'Kunjungan tanpa pembayaran' AS kondisi, COUNT(*) AS jumlah
FROM   kunjungan k
WHERE  NOT EXISTS (SELECT 1 FROM pembayaran b WHERE b.id_kunjungan = k.id_kunjungan)
UNION ALL
SELECT 'Kunjungan tanpa resep', COUNT(*)
FROM   kunjungan k
WHERE  NOT EXISTS (SELECT 1 FROM resep r WHERE r.id_kunjungan = k.id_kunjungan);


-- S19b
-- Kebutuhan  : 10 kunjungan tertua yang belum tercatat pembayarannya.
-- Dekomposisi: NOT EXISTS ke pembayaran, urutkan menurut tanggal lalu id.
-- Teknik     : correlated subquery dengan NOT EXISTS.
-- Alternatif : LEFT JOIN ... IS NULL.
-- Performa   : sama dengan S19a.
-- Hasil yang diharapkan: 10 baris kunjungan tanpa pembayaran.

SELECT k.id_kunjungan, k.tgl_kunjungan, k.id_dokter
FROM   kunjungan k
WHERE  NOT EXISTS (SELECT 1 FROM pembayaran b WHERE b.id_kunjungan = k.id_kunjungan)
ORDER  BY k.tgl_kunjungan, k.id_kunjungan
FETCH FIRST 10 ROWS ONLY;


-- S20
-- Kebutuhan  : pasien yang pernah berkunjung ke semua poli yang punya kunjungan (pembagian relasional).
-- Dekomposisi: tidak ada poli aktif yang belum pernah dikunjungi pasien ini.
-- Teknik     : NOT EXISTS bersarang, subquery terdalam merujuk ps.id_rmedis dan p.id_poli dari dua tingkat di atasnya.
-- Alternatif : GROUP BY id_rmedis HAVING COUNT(DISTINCT id_poli) = jumlah poli aktif.
-- Performa   : dievaluasi per pasien dan per poli, tabel kecil sehingga murah.
-- Hasil yang diharapkan: mungkin kosong karena pasien anak hanya ke Poli Anak. Hasil kosong sah, jelaskan apa adanya.

SELECT ps.id_rmedis, ps.nama_depan || ' ' || ps.nama_belakang AS pasien
FROM   pasien ps
WHERE  NOT EXISTS (
         SELECT 1
         FROM   poliklinik p
         WHERE  EXISTS (SELECT 1
                        FROM   dokter d JOIN kunjungan k ON k.id_dokter = d.id_dokter
                        WHERE  d.id_poli = p.id_poli)
           AND  NOT EXISTS (SELECT 1
                            FROM   kunjungan k2
                            JOIN   dokter d2 ON d2.id_dokter = k2.id_dokter
                            WHERE  k2.id_rmedis = ps.id_rmedis
                              AND  d2.id_poli = p.id_poli))
ORDER  BY ps.id_rmedis;


-- S21
-- Kebutuhan  : obat yang tidak pernah diresepkan (kandidat evaluasi stok).
-- Dekomposisi: (1) subquery mencari baris detail_resep untuk obat itu, (2) NOT EXISTS meloloskan yang kosong.
-- Teknik     : correlated subquery dengan NOT EXISTS, tahan terhadap NULL.
-- Alternatif : NOT IN (aman karena detail_resep.id_obat NOT NULL) atau LEFT JOIN ... IS NULL.
-- Performa   : PK komposit detail_resep (id_obat, id_resep) melayani pencarian lewat id_obat.
-- Hasil yang diharapkan: daftar obat yang tidak pernah muncul di detail_resep. Angka pasti lihat folder output query.

SELECT o.id_obat, o.nama_obat, o.harga
FROM   obat o
WHERE  NOT EXISTS (SELECT 1 FROM detail_resep dr WHERE dr.id_obat = o.id_obat)
ORDER  BY o.id_obat;


-- ---------------------------------------------------------------------------
-- F. Inline view (subquery di FROM)
-- ---------------------------------------------------------------------------

-- S22
-- Kebutuhan  : rata-rata kunjungan per dokter di tiap poli (dokter manual).
-- Dekomposisi: (1) inline view menghitung kunjungan per dokter, (2) query luar merangkum per poli.
-- Teknik     : subquery di FROM untuk agregasi dua tingkat, LEFT JOIN agar dokter tanpa kunjungan tetap dihitung 0.
-- Alternatif : fungsi grup bersarang tidak bisa dipakai karena yang diinginkan lebih dari satu agregat luar.
-- Performa   : satu kali join dan dua kali GROUP BY atas 100 dokter.
-- Hasil yang diharapkan: 20 dokter per poli, total kunjungan 42, 32, 38, 38, 0 (jumlah 150), rata-rata 2,1 1,6 1,9 1,9 0 (TC-11).

SELECT t.id_poli,
       COUNT(*)                AS dokter,
       SUM(t.jml)              AS total_kunjungan,
       ROUND(AVG(t.jml), 2)    AS rata_per_dokter,
       MAX(t.jml)              AS maks_satu_dokter
FROM  (SELECT d.id_poli, d.id_dokter, COUNT(k.id_kunjungan) AS jml
       FROM   dokter d
       LEFT   JOIN kunjungan k ON k.id_dokter = d.id_dokter
       WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
       GROUP  BY d.id_poli, d.id_dokter) t
GROUP  BY t.id_poli
ORDER  BY t.id_poli;


-- S23
-- Kebutuhan  : tiga dokter manual bergaji tertinggi di tiap poli.
-- Dekomposisi: (1) inline view memberi nomor urut per poli dengan ROW_NUMBER, (2) query luar menyaring urutan <= 3.
-- Teknik     : subquery di FROM, karena fungsi analitik tidak boleh langsung di WHERE.
-- Alternatif : correlated subquery penghitung peringkat (lebih lambat).
-- Performa   : satu kali pembacaan dan pengurutan per partisi.
-- Hasil yang diharapkan: 15 baris (5 poli x 3).

SELECT id_poli, nama, gaji, urutan
FROM  (SELECT d.id_poli, d.nama, d.gaji,
              ROW_NUMBER() OVER (PARTITION BY d.id_poli
                                 ORDER BY d.gaji DESC, d.id_dokter) AS urutan
       FROM   dokter d
       WHERE  d.id_dokter BETWEEN 'D001' AND 'D100')
WHERE  urutan <= 3
ORDER  BY id_poli, urutan;


-- S24
-- Kebutuhan  : pendapatan konsultasi per metode bayar beserta persentasenya.
-- Dekomposisi: (1) GROUP BY metode_bayar, (2) subquery skalar menghitung total keseluruhan sebagai penyebut.
-- Teknik     : subquery skalar tak berkorelasi di SELECT, dievaluasi sekali.
-- Alternatif : SUM(SUM(biaya_konsultasi)) OVER () tanpa subquery.
-- Performa   : dua kali pembacaan tabel pembayaran (123 baris), murah.
-- Hasil yang diharapkan: jumlah transaksi empat metode = 123 dan jumlah persen sekitar 100.

SELECT b.metode_bayar,
       COUNT(*)                     AS transaksi,
       SUM(b.biaya_konsultasi)      AS total,
       ROUND(100 * SUM(b.biaya_konsultasi)
                 / (SELECT SUM(biaya_konsultasi) FROM pembayaran), 1) AS persen
FROM   pembayaran b
GROUP  BY b.metode_bayar
ORDER  BY total DESC;


-- ---------------------------------------------------------------------------
-- G. WITH, WITH rekursif, CROSS APPLY
-- ---------------------------------------------------------------------------

-- S25
-- Kebutuhan  : kunjungan dengan tagihan obat di atas rata-rata.
-- Dekomposisi: (1) CTE biaya_obat menghitung jumlah x harga per kunjungan, (2) CTE pembanding menghitung rata-ratanya,
--              (3) query utama menyaring.
-- Teknik     : WITH berantai, CTE kedua merujuk CTE pertama. Harga memakai harga obat saat ini (tidak ada harga historis).
-- Alternatif : inline view bersarang, tetapi lebih sulit dibaca.
-- Performa   : CTE biaya_obat dipakai dua kali, optimizer dapat mematerialkannya.
-- Hasil yang diharapkan: sampai 10 kunjungan dengan total obat di atas rata-rata. Angka pasti lihat folder output query.

WITH biaya_obat AS (
  SELECT r.id_kunjungan, SUM(dr.jumlah * o.harga) AS total_obat
  FROM   resep r
  JOIN   detail_resep dr ON dr.id_resep = r.id_resep
  JOIN   obat o          ON o.id_obat = dr.id_obat
  GROUP  BY r.id_kunjungan),
pembanding AS (
  SELECT AVG(total_obat) AS rata_obat FROM biaya_obat)
SELECT bo.id_kunjungan, bo.total_obat, ROUND(pb.rata_obat, 0) AS rata_semua_kunjungan
FROM   biaya_obat bo
CROSS  JOIN pembanding pb
WHERE  bo.total_obat > pb.rata_obat
ORDER  BY bo.total_obat DESC, bo.id_kunjungan
FETCH FIRST 10 ROWS ONLY;


-- S26
-- Kebutuhan  : jumlah kunjungan per bulan Agustus sampai Desember 2026, bulan kosong tetap tampil 0.
-- Dekomposisi: (1) WITH rekursif membangkitkan deret bulan, (2) LEFT JOIN ke rekap kunjungan per bulan.
-- Teknik     : subquery factoring rekursif, bagian jangkar 1 Agustus 2026 dan bagian rekursif ADD_MONTHS.
-- Alternatif : CONNECT BY LEVEL pada dual.
-- Performa   : deret hanya 5 baris, rekap bulanan satu kali GROUP BY.
-- Hasil yang diharapkan: Agustus = 0 dan jumlah empat bulan lain (September sampai Desember) = 150 (TC-13).

WITH bulan (awal_bulan) AS (
  SELECT DATE '2026-08-01' FROM dual
  UNION ALL
  SELECT ADD_MONTHS(awal_bulan, 1) FROM bulan WHERE awal_bulan < DATE '2026-12-01')
SELECT TO_CHAR(b.awal_bulan, 'YYYY-MM') AS bulan,
       NVL(m.jumlah, 0)                 AS kunjungan
FROM   bulan b
LEFT   JOIN (SELECT TRUNC(tgl_kunjungan, 'MM') AS awal_bulan, COUNT(*) AS jumlah
             FROM   kunjungan
             GROUP  BY TRUNC(tgl_kunjungan, 'MM')) m
       ON m.awal_bulan = b.awal_bulan
ORDER  BY b.awal_bulan;


-- S27
-- Kebutuhan  : tiga kunjungan terakhir untuk empat pasien yang paling sering berkunjung.
-- Dekomposisi: (1) inline view memilih 4 pasien teratas, (2) CROSS APPLY mengambil 3 kunjungan terakhir per pasien.
-- Teknik     : CROSS APPLY (Oracle 12c ke atas), inline view di sisi kanan boleh merujuk kolom sisi kiri sehingga
--              FETCH FIRST 3 berlaku per pasien.
-- Alternatif : ROW_NUMBER() OVER (PARTITION BY id_rmedis ...) lalu filter nomor <= 3.
-- Performa   : subquery sisi kanan dievaluasi 4 kali saja.
-- Hasil yang diharapkan: sampai 12 baris (4 pasien x 3).

SELECT t.id_rmedis, t.pasien, x.tgl_kunjungan, x.dokter, x.id_poli
FROM  (SELECT ps.id_rmedis,
              ps.nama_depan || ' ' || ps.nama_belakang AS pasien
       FROM   pasien ps
       JOIN   kunjungan k ON k.id_rmedis = ps.id_rmedis
       GROUP  BY ps.id_rmedis, ps.nama_depan, ps.nama_belakang
       ORDER  BY COUNT(*) DESC, ps.id_rmedis
       FETCH FIRST 4 ROWS ONLY) t
CROSS  APPLY (SELECT k.tgl_kunjungan, d.nama AS dokter, d.id_poli
              FROM   kunjungan k
              JOIN   dokter d ON d.id_dokter = k.id_dokter
              WHERE  k.id_rmedis = t.id_rmedis
              ORDER  BY k.tgl_kunjungan DESC, k.id_kunjungan
              FETCH FIRST 3 ROWS ONLY) x
ORDER  BY t.pasien, x.tgl_kunjungan DESC;


-- ---------------------------------------------------------------------------
-- H. Subquery dalam DML
-- ---------------------------------------------------------------------------

-- S28 (jalankan sebagai SCRIPT karena berisi blok PL/SQL dan DDL)
-- Kebutuhan  : mengisi dan membersihkan tabel rekap dokter memakai subquery, tanpa menyentuh data utama.
-- Dekomposisi: (1) hapus tabel kerja lama, (2) CREATE TABLE AS SELECT, (3) UPDATE dua kolom dari satu subquery berkorelasi,
--              (4) DELETE dokter tanpa kunjungan dengan NOT IN, (5) cek hasil, (6) hapus tabel kerja.
-- Teknik     : subquery di DDL (CTAS), UPDATE SET (a, b) = (SELECT ...), dan DELETE ... NOT IN (SELECT ...).
--              NOT IN aman karena kunjungan.id_dokter NOT NULL.
-- Alternatif : MERGE INTO untuk pembaruan, atau CTAS langsung dengan LEFT JOIN dan GROUP BY.
-- Performa   : subquery UPDATE dievaluasi per baris tabel kerja (100 baris).
-- Hasil yang diharapkan: 53 dokter tersisa dengan total 150 kunjungan (TC-10).

BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE dokter_rekap PURGE';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE <> -942 THEN RAISE; END IF;
END;
/

CREATE TABLE dokter_rekap AS
SELECT id_dokter, nama, id_poli, 0 AS jumlah_kunjungan, CAST(NULL AS DATE) AS kunjungan_terakhir
FROM   dokter
WHERE  id_dokter BETWEEN 'D001' AND 'D100';

UPDATE dokter_rekap r
SET    (jumlah_kunjungan, kunjungan_terakhir) = (SELECT COUNT(*), MAX(k.tgl_kunjungan)
                                                 FROM   kunjungan k
                                                 WHERE  k.id_dokter = r.id_dokter);

DELETE FROM dokter_rekap
WHERE  id_dokter NOT IN (SELECT id_dokter FROM kunjungan);

SELECT COUNT(*) AS dokter_tersisa, SUM(jumlah_kunjungan) AS total_kunjungan
FROM   dokter_rekap;

DROP TABLE dokter_rekap PURGE;


-- ---------------------------------------------------------------------------
-- I. Subquery dengan operator himpunan dan bersarang
-- ---------------------------------------------------------------------------

-- S29a
-- Kebutuhan  : pasien yang pernah ke P03 tetapi tidak pernah ke P01.
-- Dekomposisi: subquery berisi dua himpunan id_rmedis yang digabung MINUS, hasilnya dipakai sebagai daftar IN.
-- Teknik     : operator himpunan di dalam subquery. MINUS otomatis membuang duplikat.
-- Alternatif : NOT EXISTS untuk bagian tidak pernah ke P01.
-- Performa   : tiap cabang membaca join kunjungan-dokter, tabel kecil.
-- Hasil yang diharapkan: pasien yang hanya ke P03 dan tidak ke P01. Angka pasti lihat folder output query.

SELECT ps.id_rmedis, ps.nama_depan || ' ' || ps.nama_belakang AS pasien
FROM   pasien ps
WHERE  ps.id_rmedis IN (SELECT k.id_rmedis FROM kunjungan k
                        JOIN dokter d ON d.id_dokter = k.id_dokter WHERE d.id_poli = 'P03'
                        MINUS
                        SELECT k.id_rmedis FROM kunjungan k
                        JOIN dokter d ON d.id_dokter = k.id_dokter WHERE d.id_poli = 'P01')
ORDER  BY ps.id_rmedis;


-- S29b
-- Kebutuhan  : pasien yang pernah ke P01 dan juga ke P02.
-- Dekomposisi: dua himpunan id_rmedis yang digabung INTERSECT, hasilnya dipakai sebagai daftar IN.
-- Teknik     : INTERSECT di dalam subquery, otomatis membuang duplikat.
-- Alternatif : dua EXISTS.
-- Performa   : tiap cabang membaca join kunjungan-dokter, tabel kecil.
-- Hasil yang diharapkan: mungkin kosong bila pasien dewasa dan anak tidak pernah tumpang tindih.

SELECT ps.id_rmedis, ps.nama_depan || ' ' || ps.nama_belakang AS pasien
FROM   pasien ps
WHERE  ps.id_rmedis IN (SELECT k.id_rmedis FROM kunjungan k
                        JOIN dokter d ON d.id_dokter = k.id_dokter WHERE d.id_poli = 'P01'
                        INTERSECT
                        SELECT k.id_rmedis FROM kunjungan k
                        JOIN dokter d ON d.id_dokter = k.id_dokter WHERE d.id_poli = 'P02')
ORDER  BY ps.id_rmedis;


-- S30
-- Kebutuhan  : obat yang pernah diresepkan untuk pasien yang paling sering berkunjung.
-- Dekomposisi: dari dalam ke luar: pasien tersering, kunjungannya, resepnya, rincian obatnya, lalu nama obat.
-- Teknik     : subquery bersarang beberapa tingkat. Tingkat terdalam single-row dengan ORDER BY dan FETCH FIRST 1 ROW ONLY
--              (di klausa WHERE, ORDER BY hanya sah bila disertai pembatas baris, jika tidak muncul ORA-00907).
-- Alternatif : rantai JOIN dengan filter id_rmedis dari subquery.
-- Performa   : setiap tingkat independen, dievaluasi sekali.
-- Hasil yang diharapkan: daftar obat dari resep pasien tersering berkunjung. Angka pasti lihat folder output query.

SELECT o.id_obat, o.nama_obat
FROM   obat o
WHERE  o.id_obat IN (SELECT dr.id_obat
                     FROM   detail_resep dr
                     WHERE  dr.id_resep IN (SELECT r.id_resep
                                            FROM   resep r
                                            WHERE  r.id_kunjungan IN
                                                   (SELECT k.id_kunjungan
                                                    FROM   kunjungan k
                                                    WHERE  k.id_rmedis =
                                                           (SELECT id_rmedis
                                                            FROM   kunjungan
                                                            GROUP  BY id_rmedis
                                                            ORDER  BY COUNT(*) DESC, id_rmedis
                                                            FETCH FIRST 1 ROW ONLY))))
ORDER  BY o.id_obat;


-- ---------------------------------------------------------------------------
-- J. Subquery skalar bernilai NULL dan lain-lain
-- ---------------------------------------------------------------------------

-- S31
-- Kebutuhan  : lima dokter manual dengan kunjungan terbanyak, diurutkan tanpa menampilkan jumlahnya.
-- Dekomposisi: kunci urut berupa subquery skalar berkorelasi.
-- Teknik     : subquery di ORDER BY, boleh berupa ekspresi yang tidak ada di daftar SELECT.
-- Alternatif : LEFT JOIN + GROUP BY lalu ORDER BY COUNT(...).
-- Performa   : subquery dievaluasi per baris dokter.
-- Hasil yang diharapkan: 5 baris, dokter dengan kunjungan terbanyak lebih dulu.

SELECT d.id_dokter, d.nama
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
ORDER  BY (SELECT COUNT(*) FROM kunjungan k WHERE k.id_dokter = d.id_dokter) DESC,
          d.id_dokter
FETCH FIRST 5 ROWS ONLY;


-- S32a
-- Kebutuhan  : membuktikan subquery skalar yang kosong menghasilkan NULL (bukan galat).
-- Dekomposisi: subquery untuk poli P99 yang tidak ada, dibungkus NVL dan NVL2.
-- Teknik     : subquery skalar kosong menjadi NULL, berbeda dengan subquery yang mengembalikan lebih dari satu baris (ORA-01427).
-- Alternatif : LEFT JOIN dengan MAX dan GROUP BY.
-- Performa   : subquery sederhana pada tabel kecil.
-- Hasil yang diharapkan: poli_p99 kosong (NULL), dengan_nvl berisi (tidak ada), poli_p01 berisi ada.

SELECT (SELECT nama_poli FROM poliklinik WHERE id_poli = 'P99')                    AS poli_p99,
       NVL((SELECT nama_poli FROM poliklinik WHERE id_poli = 'P99'), '(tidak ada)') AS dengan_nvl,
       NVL2((SELECT nama_poli FROM poliklinik WHERE id_poli = 'P01'), 'ada', 'tidak ada') AS poli_p01
FROM   dual;


-- S32b
-- Kebutuhan  : tanggal kunjungan terakhir tiap poli, poli tanpa kunjungan diberi keterangan.
-- Dekomposisi: subquery skalar berkorelasi mencari MAX tanggal, dibungkus NVL dan TO_CHAR.
-- Teknik     : subquery skalar berkorelasi di SELECT.
-- Alternatif : LEFT JOIN dengan MAX(tgl_kunjungan) dan GROUP BY.
-- Performa   : subquery dievaluasi per poli (6 baris).
-- Hasil yang diharapkan: P05 dan P06 tampil belum ada kunjungan, P01-P04 menampilkan tanggal.

SELECT p.id_poli, p.nama_poli,
       NVL(TO_CHAR((SELECT MAX(k.tgl_kunjungan)
                    FROM   kunjungan k JOIN dokter d ON d.id_dokter = k.id_dokter
                    WHERE  d.id_poli = p.id_poli), 'DD/MM/YYYY'),
           'belum ada kunjungan') AS kunjungan_terakhir
FROM   poliklinik p
ORDER  BY p.id_poli;


-- S33
-- Kebutuhan  : lima obat dengan jumlah resep terbanyak.
-- Dekomposisi: (1) inline view mengagregasi detail_resep per obat dan memotong 5 teratas, (2) JOIN ke obat untuk nama.
-- Teknik     : ORDER BY dan FETCH FIRST di dalam inline view sehingga pemotongan terjadi sebelum join.
-- Alternatif : JOIN dulu lalu agregasi, tetapi memproses lebih banyak baris sebelum dipotong.
-- Performa   : satu kali agregasi atas detail_resep (sekitar 223 baris).
-- Hasil yang diharapkan: 5 baris obat dengan total jumlah terbanyak. Angka pasti lihat folder output query.

SELECT o.nama_obat, t.total_jumlah, t.kali_diresepkan
FROM  (SELECT dr.id_obat,
              SUM(dr.jumlah) AS total_jumlah,
              COUNT(*)       AS kali_diresepkan
       FROM   detail_resep dr
       GROUP  BY dr.id_obat
       ORDER  BY total_jumlah DESC, dr.id_obat
       FETCH FIRST 5 ROWS ONLY) t
JOIN   obat o ON o.id_obat = t.id_obat
ORDER  BY t.total_jumlah DESC, o.id_obat;


-- S34
-- Kebutuhan  : jumlah dokter bergaji di atas median poli-nya, per poli.
-- Dekomposisi: (1) subquery menghitung MEDIAN(gaji) poli yang sama, (2) hitung dokter yang melampauinya.
-- Teknik     : correlated subquery dengan MEDIAN, lebih tahan terhadap pencilan daripada rata-rata (bandingkan S14).
-- Alternatif : PERCENTILE_CONT(0.5) WITHIN GROUP atau MEDIAN() OVER (PARTITION BY id_poli).
-- Performa   : hanya 5 nilai id_poli, hasil dapat dipakai ulang. Gaji bangkitan hanya 6 nilai per poli sehingga banyak seri.
-- Hasil yang diharapkan: jumlah per poli jauh dari separuh akibat banyaknya seri pada data bangkitan.

SELECT d.id_poli, COUNT(*) AS dokter_di_atas_median
FROM   dokter d
WHERE  d.gaji > (SELECT MEDIAN(d2.gaji) FROM dokter d2 WHERE d2.id_poli = d.id_poli)
GROUP  BY d.id_poli
ORDER  BY d.id_poli;

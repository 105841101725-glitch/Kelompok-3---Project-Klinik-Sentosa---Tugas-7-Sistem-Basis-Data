-- 03_query.sql  [komentar analisis = DRAFT, tulis ulang dengan kata-katamu dan sesuaikan angka dengan hasil asli]

-- Q1
-- Kebutuhan  : dokter yang gajinya di atas rata-rata seluruh dokter (10 teratas).
-- Dekomposisi: (1) subquery menghitung AVG(gaji) semua dokter, (2) query luar menyaring gaji > nilai itu.
-- Teknik     : single-row subquery di WHERE, independen. Aman memakai > karena AVG tanpa GROUP BY
--              selalu menghasilkan tepat 1 baris. Jika subquery mengembalikan >1 baris -> ORA-01427.
-- Performa   : subquery independen, dievaluasi 1 kali. Indeks pada gaji membantu bila predikat selektif.
-- Hasil yang diharapkan: 10 baris (jumlah_q1 sekitar 4750), urut gaji menurun (D070 dengan gaji 25.000.000 di puncak).
SELECT d.id_dokter, d.nama, d.gaji
FROM   dokter d
WHERE  d.gaji > (SELECT AVG(gaji) FROM dokter)
ORDER  BY d.gaji DESC, d.id_dokter
FETCH FIRST 10 ROWS ONLY;

-- Q1 (pemeriksaan TC-03): jumlah baris Q1 penuh harus sama dengan hitung manual (join ke AVG)
SELECT (SELECT COUNT(*) FROM dokter WHERE gaji > (SELECT AVG(gaji) FROM dokter)) AS jumlah_q1,
       (SELECT COUNT(*) FROM dokter d JOIN (SELECT AVG(gaji) AS rata FROM dokter) r ON d.gaji > r.rata) AS jumlah_manual
FROM dual;

-- Q2
-- Kebutuhan  : dokter yang gajinya melebihi SEMUA gaji dokter di Poli Anak (P02).
-- Dekomposisi: (1) subquery mengambil seluruh gaji dokter P02 (banyak baris), (2) query luar membandingkan.
-- Teknik     : multiple-row subquery dengan > ALL (lebih besar dari nilai maksimum). > ANY berarti
--              lebih besar dari minimal salah satu (nilai minimum), hasil jauh lebih banyak.
--              Jika subquery kosong: ALL bernilai TRUE untuk semua baris, ANY bernilai FALSE.
-- Performa   : subquery independen dievaluasi sekali, kolom gaji dan id_poli cocok untuk indeks komposit.
-- Hasil yang diharapkan: 21 baris (gaji tertinggi P02 = 18.000.000, yang melebihinya: dokter P04 dan D004), D070 teratas.
--              (angka dari simulasi saya, cocokkan dengan hasil asli)
SELECT d.id_dokter, d.nama, d.id_poli, d.gaji
FROM   dokter d
WHERE  d.gaji > ALL (SELECT gaji FROM dokter WHERE id_poli = 'P02')
ORDER  BY d.gaji DESC;

-- Q3
-- Kebutuhan  : poliklinik yang tidak memiliki kunjungan sama sekali (lewat dokter-dokternya).
-- Dekomposisi: (1) untuk tiap poli, cari apakah ada pasangan dokter-kunjungan, (2) tampilkan poli yang tidak ada.
-- Teknik     : correlated subquery dengan NOT EXISTS. NOT IN berbahaya bila subquery mengandung NULL
--              (hasil NOT IN menjadi UNKNOWN sehingga tidak ada baris yang lolos), NOT EXISTS aman terhadap NULL.
-- Performa   : subquery dievaluasi per baris poli (hanya sedikit poli). Indeks kunjungan(id_dokter) dan dokter(id_poli) membantu.
-- Hasil yang diharapkan: 2 baris, P05 Poli Mata dan P06 Poli THT. (TC-04: poli baru tanpa dokter ikut muncul)
SELECT p.id_poli, p.nama_poli
FROM   poliklinik p
WHERE  NOT EXISTS (SELECT 1
                   FROM   dokter d JOIN kunjungan k ON k.id_dokter = d.id_dokter
                   WHERE  d.id_poli = p.id_poli)
ORDER  BY p.id_poli;
-- Uji TC-04 (manual): INSERT INTO poliklinik VALUES ('P07','Poli Baru'), jalankan Q3 lagi, P07 harus muncul, lalu ROLLBACK/DELETE.

-- Q4
-- Kebutuhan  : poliklinik yang rata-rata gaji dokternya di atas rata-rata gaji seluruh klinik.
-- Dekomposisi: (1) subquery di FROM: rata-rata gaji per poli, (2) JOIN ke poliklinik untuk nama,
--              (3) filter dengan subquery di WHERE: rata-rata keseluruhan.
-- Teknik     : subquery di FROM (inline view) + agregasi + JOIN. Lebih jelas daripada beberapa query terpisah
--              karena satu pernyataan, tanpa menyalin nilai rata-rata secara manual.
-- Performa   : satu kali agregasi GROUP BY id_poli, indeks komposit (id_poli, gaji) memungkinkan membaca dari indeks saja.
-- Hasil yang diharapkan: 2 baris, P04 dan P05 (rata-rata di atas rata-rata klinik sekitar 10,19 juta), P01-P03 tidak muncul.
SELECT p.nama_poli, r.jumlah_dokter, ROUND(r.rata_gaji,2) AS rata_gaji
FROM   (SELECT id_poli, COUNT(*) AS jumlah_dokter, AVG(gaji) AS rata_gaji
        FROM   dokter GROUP BY id_poli) r
JOIN   poliklinik p ON p.id_poli = r.id_poli
WHERE  r.rata_gaji > (SELECT AVG(gaji) FROM dokter)
ORDER  BY r.rata_gaji DESC;

-- Q5
-- Kebutuhan  : nama dokter (100 dokter manual) beserta jumlah kunjungannya, dokter tanpa kunjungan tampil 0.
-- Dekomposisi: (1) untuk tiap dokter, subquery scalar COUNT kunjungan, (2) tampilkan.
-- Teknik     : subquery di SELECT (scalar, correlated). COUNT(*) pada himpunan kosong menghasilkan 0 (bukan NULL),
--              sehingga dokter tanpa kunjungan tetap tampil 0 tanpa LEFT JOIN.
-- Performa   : subquery dievaluasi sekali untuk setiap baris dokter, tanpa indeks, tiap evaluasi memindai kunjungan.
--              Indeks idx_kunjungan_id_dokter mengurangi biaya tersebut. Alternatif: LEFT JOIN + GROUP BY.
-- Hasil yang diharapkan: 100 baris, jumlah kunjungan maksimum sekitar 6, dan sekitar 47 dokter bernilai 0.
SELECT d.nama AS nama_dokter,
       (SELECT COUNT(*) FROM kunjungan k WHERE k.id_dokter = d.id_dokter) AS jumlah_kunjungan
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
ORDER  BY jumlah_kunjungan DESC, d.nama;

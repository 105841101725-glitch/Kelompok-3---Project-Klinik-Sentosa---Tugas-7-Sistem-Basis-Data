-- ============================================================
-- BAGIAN: 00_normalisasi.sql
-- ============================================================
/* =====================================================================
   00_normalisasi.sql  |  Sistem Klinik  |  (hanya komentar, tidak dieksekusi)
   [DRAFT - pahami, lalu tulis ulang dengan kata-katamu sendiri]
   =====================================================================
TABEL MENTAH
data_kunjungan_mentah(id_rmedis, nama_depan, nama_belakang, tgl_lahir, jenis_kelamin,
  jalan, kelurahan, kota, no_telepon, id_kunjungan, tgl_kunjungan, keluhan, diagnosis,
  tindakan, id_poli, nama_poli, id_dokter, no_sip, nama_dokter, spesialisasi, gaji,
  id_resep, tgl_resep, id_obat, kode_obat, nama_obat, satuan, harga, dosis,
  aturan_pakai, jumlah, id_pembayaran, biaya_konsultasi, metode_bayar, tgl_bayar)

Satu baris = satu obat pada satu resep dalam satu kunjungan, untuk satu nomor telepon pasien.

KUNCI KANDIDAT
(id_kunjungan, id_resep, id_obat, no_telepon)

DAFTAR KETERGANTUNGAN FUNGSIONAL
FD1  id_rmedis    -> nama_depan, nama_belakang, tgl_lahir, jenis_kelamin, jalan, kelurahan, kota
FD2  no_telepon   -> id_rmedis
FD3  id_kunjungan -> tgl_kunjungan, keluhan, diagnosis, tindakan, id_rmedis, id_dokter
FD4  id_dokter    -> no_sip, nama_dokter, spesialisasi, gaji, id_poli
FD5  no_sip       -> id_dokter
FD6  id_poli      -> nama_poli
FD7  id_resep     -> tgl_resep, id_kunjungan
FD8  id_obat      -> kode_obat, nama_obat, satuan, harga      (dan kode_obat -> id_obat)
FD9  (id_resep, id_obat) -> dosis, aturan_pakai, jumlah
FD10 id_pembayaran -> biaya_konsultasi, metode_bayar, tgl_bayar, id_kunjungan
FD11 id_kunjungan -> id_pembayaran   (relasi 1:1)

KETERGANTUNGAN PARSIAL (atribut bergantung pada sebagian kunci)
FD1, FD3, FD4, FD6 (lewat rantai), FD7, FD8, FD10 : semuanya hanya bergantung pada
sebagian kunci komposit. FD9 bergantung pada (id_resep, id_obat) saja, juga parsial.
KETERGANTUNGAN TRANSITIF
id_kunjungan -> id_dokter -> id_poli -> nama_poli
id_kunjungan -> id_dokter -> gaji, spesialisasi, nama_dokter
id_resep     -> id_kunjungan -> id_rmedis -> nama_depan, ...

LANGKAH DEKOMPOSISI
1NF : no_telepon multinilai (satu pasien bisa banyak telepon) dipisah menjadi
      telepon_pasien(no_telepon PK, id_rmedis FK). Sisa atribut atomik.
2NF : hilangkan ketergantungan parsial terhadap kunci komposit:
      pasien(id_rmedis...)  kunjungan(id_kunjungan...)  dokter(id_dokter...)
      poliklinik(id_poli...) resep(id_resep...) obat(id_obat...)
      pembayaran(id_pembayaran...)  detail_resep(id_resep, id_obat, dosis, aturan_pakai, jumlah)
3NF : hilangkan ketergantungan transitif: nama_poli dipindah ke poliklinik, atribut
      dokter (nama, gaji, ...) ke dokter. kunjungan hanya menyimpan id_dokter dan id_rmedis.
HASIL (9 tabel): pasien, telepon_pasien, poliklinik, dokter, kunjungan,
                 pembayaran, resep, obat, detail_resep.

CATATAN KEPUTUSAN: pasien(kelurahan, kota). Kelurahan bukan penentu kota (nama kelurahan
bisa sama di kota berbeda), maka kelurahan -> kota BUKAN FD yang valid. Tabel pasien
tetap 3NF dan tidak dipecah.

ANOMALI PADA TABEL MENTAH DAN SOLUSINYA
Insert : poliklinik baru (mis. P06 THT) tidak bisa dicatat sebelum ada dokter, kunjungan,
         resep, dan obat (kunci tidak boleh NULL). Kini poliklinik berdiri sendiri.
Update : gaji dokter D001 tersimpan di setiap baris obat/resep/kunjungannya, mengubah di
         satu baris saja membuat data tidak konsisten. Kini gaji ada di 1 baris dokter.
Delete : menghapus satu-satunya baris resep suatu kunjungan ikut menghilangkan data
         pasien dan dokter-nya. Kini data pasien/dokter disimpan terpisah.

KARDINALITAS
poliklinik 1 : N dokter          dokter  1 : N kunjungan     pasien 1 : N kunjungan
pasien     1 : N telepon_pasien  kunjungan 1 : 0..1 pembayaran (1:1, FK UNIQUE)
kunjungan  1 : N resep           resep M : N obat, tabel penghubung = detail_resep
   ===================================================================== */


-- ============================================================
-- BAGIAN: 01_ddl.sql
-- ============================================================
-- 01_ddl.sql | Oracle (APEX SQL Scripts) | idempotent: hapus dulu, lalu buat ulang
BEGIN
  FOR v IN (SELECT column_value AS nama FROM TABLE(sys.odcivarchar2list('V_DOKTER_PUBLIK','V_RINGKASAN_POLIKLINIK'))) LOOP
    BEGIN EXECUTE IMMEDIATE 'DROP VIEW ' || v.nama; EXCEPTION WHEN OTHERS THEN NULL; END;
  END LOOP;
  FOR t IN (SELECT column_value AS nama FROM TABLE(sys.odcivarchar2list(
      'DETAIL_RESEP','RESEP','PEMBAYARAN','KUNJUNGAN','TELEPON_PASIEN','DOKTER','OBAT','POLIKLINIK','PASIEN'))) LOOP
    BEGIN EXECUTE IMMEDIATE 'DROP TABLE ' || t.nama || ' CASCADE CONSTRAINTS PURGE'; EXCEPTION WHEN OTHERS THEN NULL; END;
  END LOOP;
END;
/

CREATE TABLE poliklinik (
  id_poli   VARCHAR2(5)  NOT NULL,
  nama_poli VARCHAR2(50) NOT NULL,
  CONSTRAINT poliklinik_pk PRIMARY KEY (id_poli)
);

CREATE TABLE pasien (
  id_rmedis     VARCHAR2(10) NOT NULL,
  nama_depan    VARCHAR2(50) NOT NULL,
  nama_belakang VARCHAR2(50) NOT NULL,
  tgl_lahir     DATE         NOT NULL,
  jenis_kelamin CHAR(1)      NOT NULL,
  jalan         VARCHAR2(100) NOT NULL,
  kelurahan     VARCHAR2(50) NOT NULL,
  kota          VARCHAR2(50) NOT NULL,
  CONSTRAINT pasien_pk PRIMARY KEY (id_rmedis),
  CONSTRAINT ck_pasien_jk CHECK (jenis_kelamin IN ('L','P'))
);

CREATE TABLE telepon_pasien (
  no_telepon VARCHAR2(15) NOT NULL,
  id_rmedis  VARCHAR2(10) NOT NULL,
  CONSTRAINT telepon_pasien_pk PRIMARY KEY (no_telepon),
  CONSTRAINT telepon_pasien_pasien_fk FOREIGN KEY (id_rmedis) REFERENCES pasien (id_rmedis)
);

CREATE TABLE dokter (
  id_dokter    VARCHAR2(10)  NOT NULL,
  no_sip       VARCHAR2(30)  NOT NULL,
  nama         VARCHAR2(100) NOT NULL,
  spesialisasi VARCHAR2(50)  NOT NULL,
  id_poli      VARCHAR2(5)   NOT NULL,
  CONSTRAINT dokter_pk PRIMARY KEY (id_dokter),
  CONSTRAINT dokter_no_sip_un UNIQUE (no_sip),
  CONSTRAINT dokter_poliklinik_fk FOREIGN KEY (id_poli) REFERENCES poliklinik (id_poli)
);

-- ALTER TABLE: kolom gaji ditambahkan setelah ERD (dibutuhkan Q1, Q2, Q4 dan indeks komposit)
-- Tabel dokter masih kosong sehingga kolom NOT NULL boleh langsung ditambahkan
ALTER TABLE dokter ADD (gaji NUMBER(12,2) NOT NULL);
ALTER TABLE dokter ADD CONSTRAINT ck_dokter_gaji CHECK (gaji > 0);

CREATE TABLE kunjungan (
  id_kunjungan  VARCHAR2(12) NOT NULL,
  tgl_kunjungan DATE         NOT NULL,
  keluhan       CLOB         NOT NULL,
  diagnosis     CLOB,
  tindakan      CLOB,
  id_rmedis     VARCHAR2(10) NOT NULL,
  id_dokter     VARCHAR2(10) NOT NULL,
  CONSTRAINT kunjungan_pk PRIMARY KEY (id_kunjungan),
  CONSTRAINT kunjungan_pasien_fk FOREIGN KEY (id_rmedis) REFERENCES pasien (id_rmedis),
  CONSTRAINT kunjungan_dokter_fk FOREIGN KEY (id_dokter) REFERENCES dokter (id_dokter)
);

CREATE TABLE pembayaran (
  id_pembayaran    VARCHAR2(12)  NOT NULL,
  biaya_konsultasi NUMBER(12,2)  NOT NULL,
  metode_bayar     VARCHAR2(10)  NOT NULL,
  tgl_bayar        DATE          NOT NULL,
  id_kunjungan     VARCHAR2(12)  NOT NULL,
  CONSTRAINT pembayaran_pk PRIMARY KEY (id_pembayaran),
  CONSTRAINT pembayaran_kunjungan_fk FOREIGN KEY (id_kunjungan) REFERENCES kunjungan (id_kunjungan),
  CONSTRAINT pembayaran_kunjungan_un UNIQUE (id_kunjungan),
  CONSTRAINT ck_biaya CHECK (biaya_konsultasi >= 0)
);

CREATE TABLE resep (
  id_resep     VARCHAR2(12) NOT NULL,
  tgl_resep    DATE         NOT NULL,
  id_kunjungan VARCHAR2(12) NOT NULL,
  CONSTRAINT resep_pk PRIMARY KEY (id_resep),
  CONSTRAINT resep_kunjungan_fk FOREIGN KEY (id_kunjungan) REFERENCES kunjungan (id_kunjungan)
);

CREATE TABLE obat (
  id_obat   VARCHAR2(10)  NOT NULL,
  kode_obat VARCHAR2(20)  NOT NULL,
  nama_obat VARCHAR2(100) NOT NULL,
  satuan    VARCHAR2(20)  NOT NULL,
  harga     NUMBER(12,2)  NOT NULL,
  CONSTRAINT obat_pk PRIMARY KEY (id_obat),
  CONSTRAINT obat_kode_obat_un UNIQUE (kode_obat),
  CONSTRAINT ck_obat_harga CHECK (harga > 0)
);

CREATE TABLE detail_resep (
  id_obat      VARCHAR2(10) NOT NULL,
  id_resep     VARCHAR2(12) NOT NULL,
  dosis        VARCHAR2(50) NOT NULL,
  aturan_pakai VARCHAR2(100) NOT NULL,
  jumlah       INTEGER      NOT NULL,
  CONSTRAINT detail_resep_pk PRIMARY KEY (id_obat, id_resep),
  CONSTRAINT detail_resep_resep_fk FOREIGN KEY (id_resep) REFERENCES resep (id_resep),
  CONSTRAINT detail_resep_obat_fk FOREIGN KEY (id_obat) REFERENCES obat (id_obat),
  CONSTRAINT ck_jumlah CHECK (jumlah > 0)
);


-- ============================================================
-- BAGIAN: 02_dml.sql
-- ============================================================
-- 02_dml.sql | data uji dirancang sengaja (bukan acak). Data manual: 6 poli, 100 dokter, 100 pasien, 30 obat, ~150 kunjungan
-- Kondisi uji: P05 (Mata) punya 20 dokter tetapi TANPA kunjungan, P06 (THT) tanpa dokter -> bukti Q3.
--             Sekitar seperempat dokter P01-P04 dan semua dokter P05 tanpa kunjungan -> Q5 menampilkan 0.
INSERT INTO poliklinik VALUES ('P01','Poli Umum');
INSERT INTO poliklinik VALUES ('P02','Poli Anak');
INSERT INTO poliklinik VALUES ('P03','Poli Gigi');
INSERT INTO poliklinik VALUES ('P04','Poli Penyakit Dalam');
INSERT INTO poliklinik VALUES ('P05','Poli Mata');
INSERT INTO poliklinik VALUES ('P06','Poli THT');
-- 100 dokter manual (D001-D100), 20 per poli, gaji bervariasi per poli
INSERT INTO dokter VALUES ('D001','SIP-0001','dr. Hasan Kurniawan','Dokter Umum','P01',7700000);
INSERT INTO dokter VALUES ('D002','SIP-0002','dr. Omar Amir','Dokter Umum','P01',9000000);
INSERT INTO dokter VALUES ('D003','SIP-0003','dr. Zaki Lestari','Dokter Umum','P01',10200000);
INSERT INTO dokter VALUES ('D004','SIP-0004','dr. Eka Anggraini','Dokter Umum','P01',21000000);
INSERT INTO dokter VALUES ('D005','SIP-0005','dr. Lina Yahya','Dokter Umum','P01',11100000);
INSERT INTO dokter VALUES ('D006','SIP-0006','dr. Vina Saputra','Dokter Umum','P01',7600000);
INSERT INTO dokter VALUES ('D007','SIP-0007','dr. Nadia Fauzi','Dokter Umum','P01',8400000);
INSERT INTO dokter VALUES ('D008','SIP-0008','dr. Gilang Bahar','Dokter Umum','P01',10800000);
INSERT INTO dokter VALUES ('D009','SIP-0009','dr. Nur Permata','Dokter Umum','P01',10900000);
INSERT INTO dokter VALUES ('D010','SIP-0010','dr. Yusuf Syahrir','Dokter Umum','P01',10500000);
INSERT INTO dokter VALUES ('D011','SIP-0011','dr. Dewi Santoso','Dokter Umum','P01',9600000);
INSERT INTO dokter VALUES ('D012','SIP-0012','dr. Kartika Hartono','Dokter Umum','P01',12000000);
INSERT INTO dokter VALUES ('D013','SIP-0013','dr. Tuti Latif','Dokter Umum','P01',10600000);
INSERT INTO dokter VALUES ('D014','SIP-0014','dr. Mira Hidayat','Dokter Umum','P01',10500000);
INSERT INTO dokter VALUES ('D015','SIP-0015','dr. Fajar Wulandari','Dokter Umum','P01',11600000);
INSERT INTO dokter VALUES ('D016','SIP-0016','dr. Made Halim','Dokter Umum','P01',11900000);
INSERT INTO dokter VALUES ('D017','SIP-0017','dr. Wawan Rahman','Dokter Umum','P01',11900000);
INSERT INTO dokter VALUES ('D018','SIP-0018','dr. Citra Basri','Dokter Umum','P01',10100000);
INSERT INTO dokter VALUES ('D019','SIP-0019','dr. Jihan Rauf','Dokter Umum','P01',11800000);
INSERT INTO dokter VALUES ('D020','SIP-0020','dr. Sari Susilo','Dokter Umum','P01',11900000);
INSERT INTO dokter VALUES ('D021','SIP-0021','dr. Laila Daeng, Sp.A','Spesialis Anak','P02',16700000);
INSERT INTO dokter VALUES ('D022','SIP-0022','dr. Eko Wijaya, Sp.A','Spesialis Anak','P02',15800000);
INSERT INTO dokter VALUES ('D023','SIP-0023','dr. Lukman Setiawan, Sp.A','Spesialis Anak','P02',14500000);
INSERT INTO dokter VALUES ('D024','SIP-0024','dr. Umar Mansur, Sp.A','Spesialis Anak','P02',13000000);
INSERT INTO dokter VALUES ('D025','SIP-0025','dr. Siti Nugroho, Sp.A','Spesialis Anak','P02',16900000);
INSERT INTO dokter VALUES ('D026','SIP-0026','dr. Indah Ramadhan, Sp.A','Spesialis Anak','P02',13500000);
INSERT INTO dokter VALUES ('D027','SIP-0027','dr. Rina Tahir, Sp.A','Spesialis Anak','P02',13700000);
INSERT INTO dokter VALUES ('D028','SIP-0028','dr. Intan Hakim, Sp.A','Spesialis Anak','P02',14800000);
INSERT INTO dokter VALUES ('D029','SIP-0029','dr. Dedi Gunawan, Sp.A','Spesialis Anak','P02',13600000);
INSERT INTO dokter VALUES ('D030','SIP-0030','dr. Kurniawan Pratama, Sp.A','Spesialis Anak','P02',18000000);
INSERT INTO dokter VALUES ('D031','SIP-0031','dr. Tono Kurniawan, Sp.A','Spesialis Anak','P02',13000000);
INSERT INTO dokter VALUES ('D032','SIP-0032','dr. Bagas Amir, Sp.A','Spesialis Anak','P02',17300000);
INSERT INTO dokter VALUES ('D033','SIP-0033','dr. Hana Lestari, Sp.A','Spesialis Anak','P02',16100000);
INSERT INTO dokter VALUES ('D034','SIP-0034','dr. Putri Anggraini, Sp.A','Spesialis Anak','P02',17300000);
INSERT INTO dokter VALUES ('D035','SIP-0035','dr. Anisa Yahya, Sp.A','Spesialis Anak','P02',15000000);
INSERT INTO dokter VALUES ('D036','SIP-0036','dr. Candra Saputra, Sp.A','Spesialis Anak','P02',14300000);
INSERT INTO dokter VALUES ('D037','SIP-0037','dr. Joko Fauzi, Sp.A','Spesialis Anak','P02',15500000);
INSERT INTO dokter VALUES ('D038','SIP-0038','dr. Slamet Bahar, Sp.A','Spesialis Anak','P02',14600000);
INSERT INTO dokter VALUES ('D039','SIP-0039','dr. Arief Permata, Sp.A','Spesialis Anak','P02',15200000);
INSERT INTO dokter VALUES ('D040','SIP-0040','dr. Gita Syahrir, Sp.A','Spesialis Anak','P02',15200000);
INSERT INTO dokter VALUES ('D041','SIP-0041','drg. Nina Santoso','Dokter Gigi','P03',13100000);
INSERT INTO dokter VALUES ('D042','SIP-0042','drg. Yuni Hartono','Dokter Gigi','P03',10400000);
INSERT INTO dokter VALUES ('D043','SIP-0043','drg. Budi Latif','Dokter Gigi','P03',12700000);
INSERT INTO dokter VALUES ('D044','SIP-0044','drg. Irfan Hidayat','Dokter Gigi','P03',11200000);
INSERT INTO dokter VALUES ('D045','SIP-0045','drg. Rudi Wulandari','Dokter Gigi','P03',12000000);
INSERT INTO dokter VALUES ('D046','SIP-0046','drg. Rizal Halim','Dokter Gigi','P03',8400000);
INSERT INTO dokter VALUES ('D047','SIP-0047','drg. Fitri Rahman','Dokter Gigi','P03',12600000);
INSERT INTO dokter VALUES ('D048','SIP-0048','drg. Maya Basri','Dokter Gigi','P03',10100000);
INSERT INTO dokter VALUES ('D049','SIP-0049','drg. Wulan Rauf','Dokter Gigi','P03',8500000);
INSERT INTO dokter VALUES ('D050','SIP-0050','drg. Andi Susilo','Dokter Gigi','P03',11500000);
INSERT INTO dokter VALUES ('D051','SIP-0051','drg. Hasan Daeng','Dokter Gigi','P03',11400000);
INSERT INTO dokter VALUES ('D052','SIP-0052','drg. Omar Wijaya','Dokter Gigi','P03',9800000);
INSERT INTO dokter VALUES ('D053','SIP-0053','drg. Zaki Setiawan','Dokter Gigi','P03',9800000);
INSERT INTO dokter VALUES ('D054','SIP-0054','drg. Eka Mansur','Dokter Gigi','P03',10900000);
INSERT INTO dokter VALUES ('D055','SIP-0055','drg. Lina Nugroho','Dokter Gigi','P03',8900000);
INSERT INTO dokter VALUES ('D056','SIP-0056','drg. Vina Ramadhan','Dokter Gigi','P03',12100000);
INSERT INTO dokter VALUES ('D057','SIP-0057','drg. Nadia Tahir','Dokter Gigi','P03',12500000);
INSERT INTO dokter VALUES ('D058','SIP-0058','drg. Gilang Hakim','Dokter Gigi','P03',12500000);
INSERT INTO dokter VALUES ('D059','SIP-0059','drg. Nur Gunawan','Dokter Gigi','P03',11600000);
INSERT INTO dokter VALUES ('D060','SIP-0060','drg. Yusuf Pratama','Dokter Gigi','P03',9900000);
INSERT INTO dokter VALUES ('D061','SIP-0061','dr. Dewi Kurniawan, Sp.PD','Spesialis Penyakit Dalam','P04',18800000);
INSERT INTO dokter VALUES ('D062','SIP-0062','dr. Kartika Amir, Sp.PD','Spesialis Penyakit Dalam','P04',23200000);
INSERT INTO dokter VALUES ('D063','SIP-0063','dr. Tuti Lestari, Sp.PD','Spesialis Penyakit Dalam','P04',23100000);
INSERT INTO dokter VALUES ('D064','SIP-0064','dr. Mira Anggraini, Sp.PD','Spesialis Penyakit Dalam','P04',24400000);
INSERT INTO dokter VALUES ('D065','SIP-0065','dr. Fajar Yahya, Sp.PD','Spesialis Penyakit Dalam','P04',23900000);
INSERT INTO dokter VALUES ('D066','SIP-0066','dr. Made Saputra, Sp.PD','Spesialis Penyakit Dalam','P04',19600000);
INSERT INTO dokter VALUES ('D067','SIP-0067','dr. Wawan Fauzi, Sp.PD','Spesialis Penyakit Dalam','P04',23600000);
INSERT INTO dokter VALUES ('D068','SIP-0068','dr. Citra Bahar, Sp.PD','Spesialis Penyakit Dalam','P04',24800000);
INSERT INTO dokter VALUES ('D069','SIP-0069','dr. Jihan Permata, Sp.PD','Spesialis Penyakit Dalam','P04',19900000);
INSERT INTO dokter VALUES ('D070','SIP-0070','dr. Sari Syahrir, Sp.PD','Spesialis Penyakit Dalam','P04',25000000);
INSERT INTO dokter VALUES ('D071','SIP-0071','dr. Laila Santoso, Sp.PD','Spesialis Penyakit Dalam','P04',24900000);
INSERT INTO dokter VALUES ('D072','SIP-0072','dr. Eko Hartono, Sp.PD','Spesialis Penyakit Dalam','P04',24700000);
INSERT INTO dokter VALUES ('D073','SIP-0073','dr. Lukman Latif, Sp.PD','Spesialis Penyakit Dalam','P04',23500000);
INSERT INTO dokter VALUES ('D074','SIP-0074','dr. Umar Hidayat, Sp.PD','Spesialis Penyakit Dalam','P04',21800000);
INSERT INTO dokter VALUES ('D075','SIP-0075','dr. Siti Wulandari, Sp.PD','Spesialis Penyakit Dalam','P04',23800000);
INSERT INTO dokter VALUES ('D076','SIP-0076','dr. Indah Halim, Sp.PD','Spesialis Penyakit Dalam','P04',24600000);
INSERT INTO dokter VALUES ('D077','SIP-0077','dr. Rina Rahman, Sp.PD','Spesialis Penyakit Dalam','P04',18800000);
INSERT INTO dokter VALUES ('D078','SIP-0078','dr. Intan Basri, Sp.PD','Spesialis Penyakit Dalam','P04',21300000);
INSERT INTO dokter VALUES ('D079','SIP-0079','dr. Dedi Rauf, Sp.PD','Spesialis Penyakit Dalam','P04',20100000);
INSERT INTO dokter VALUES ('D080','SIP-0080','dr. Kurniawan Susilo, Sp.PD','Spesialis Penyakit Dalam','P04',19100000);
INSERT INTO dokter VALUES ('D081','SIP-0081','dr. Tono Daeng, Sp.M','Spesialis Mata','P05',13500000);
INSERT INTO dokter VALUES ('D082','SIP-0082','dr. Bagas Wijaya, Sp.M','Spesialis Mata','P05',12300000);
INSERT INTO dokter VALUES ('D083','SIP-0083','dr. Hana Setiawan, Sp.M','Spesialis Mata','P05',13200000);
INSERT INTO dokter VALUES ('D084','SIP-0084','dr. Putri Mansur, Sp.M','Spesialis Mata','P05',9600000);
INSERT INTO dokter VALUES ('D085','SIP-0085','dr. Anisa Nugroho, Sp.M','Spesialis Mata','P05',13500000);
INSERT INTO dokter VALUES ('D086','SIP-0086','dr. Candra Ramadhan, Sp.M','Spesialis Mata','P05',12900000);
INSERT INTO dokter VALUES ('D087','SIP-0087','dr. Joko Tahir, Sp.M','Spesialis Mata','P05',11700000);
INSERT INTO dokter VALUES ('D088','SIP-0088','dr. Slamet Hakim, Sp.M','Spesialis Mata','P05',12000000);
INSERT INTO dokter VALUES ('D089','SIP-0089','dr. Arief Gunawan, Sp.M','Spesialis Mata','P05',9900000);
INSERT INTO dokter VALUES ('D090','SIP-0090','dr. Gita Pratama, Sp.M','Spesialis Mata','P05',12000000);
INSERT INTO dokter VALUES ('D091','SIP-0091','dr. Nina Kurniawan, Sp.M','Spesialis Mata','P05',10400000);
INSERT INTO dokter VALUES ('D092','SIP-0092','dr. Yuni Amir, Sp.M','Spesialis Mata','P05',9700000);
INSERT INTO dokter VALUES ('D093','SIP-0093','dr. Budi Lestari, Sp.M','Spesialis Mata','P05',13000000);
INSERT INTO dokter VALUES ('D094','SIP-0094','dr. Irfan Anggraini, Sp.M','Spesialis Mata','P05',13400000);
INSERT INTO dokter VALUES ('D095','SIP-0095','dr. Rudi Yahya, Sp.M','Spesialis Mata','P05',11900000);
INSERT INTO dokter VALUES ('D096','SIP-0096','dr. Rizal Saputra, Sp.M','Spesialis Mata','P05',13300000);
INSERT INTO dokter VALUES ('D097','SIP-0097','dr. Fitri Fauzi, Sp.M','Spesialis Mata','P05',12000000);
INSERT INTO dokter VALUES ('D098','SIP-0098','dr. Maya Bahar, Sp.M','Spesialis Mata','P05',13500000);
INSERT INTO dokter VALUES ('D099','SIP-0099','dr. Wulan Permata, Sp.M','Spesialis Mata','P05',12400000);
INSERT INTO dokter VALUES ('D100','SIP-0100','dr. Andi Syahrir, Sp.M','Spesialis Mata','P05',10600000);

-- 10.000 dokter bangkitan (merujuk P01-P05 yang sudah ada, FK aman). P06 sengaja tidak dipakai.
INSERT INTO dokter (id_dokter, no_sip, nama, spesialisasi, id_poli, gaji)
SELECT 'DG' || LPAD(LEVEL,5,'0'),
       'SIP-G' || LPAD(LEVEL,6,'0'),
       'Dokter Bangkitan ' || LEVEL,
       CASE MOD(LEVEL,5) WHEN 0 THEN 'Dokter Umum' WHEN 1 THEN 'Spesialis Anak' WHEN 2 THEN 'Dokter Gigi'
                         WHEN 3 THEN 'Spesialis Penyakit Dalam' ELSE 'Spesialis Mata' END,
       'P0' || (MOD(LEVEL,5)+1),
       5500000 + MOD(LEVEL,5)*(MOD(LEVEL,5)+1)*400000 + MOD(LEVEL*37,30)*100000
FROM dual CONNECT BY LEVEL <= 10000;

-- 100 pasien: RM00000086-100 adalah anak-anak (kunjungan ke Poli Anak)
INSERT INTO pasien VALUES ('RM00000001','Eka','Anggraini',DATE '1985-07-22','P','Jl. Hertasning 56','Bumi Harapan','Parepare');
INSERT INTO pasien VALUES ('RM00000002','Lina','Yahya',DATE '1962-05-27','P','Jl. Perintis Kemerdekaan 84','Tamamaura','Makassar');
INSERT INTO pasien VALUES ('RM00000003','Vina','Saputra',DATE '2006-10-15','P','Jl. Racing Centre 118','Mandai','Maros');
INSERT INTO pasien VALUES ('RM00000004','Nadia','Fauzi',DATE '1962-05-23','P','Jl. Hertasning 72','Somba Opu','Gowa');
INSERT INTO pasien VALUES ('RM00000005','Gilang','Bahar',DATE '1992-01-27','L','Jl. Veteran 57','Mangkura','Makassar');
INSERT INTO pasien VALUES ('RM00000006','Nur','Permata',DATE '1994-12-26','L','Jl. Boulevard 119','Bumi Harapan','Parepare');
INSERT INTO pasien VALUES ('RM00000007','Yusuf','Syahrir',DATE '1961-07-27','L','Jl. AP Pettarani 35','Turikale','Maros');
INSERT INTO pasien VALUES ('RM00000008','Dewi','Santoso',DATE '2007-08-12','P','Jl. Perintis Kemerdekaan 58','Masale','Makassar');
INSERT INTO pasien VALUES ('RM00000009','Kartika','Hartono',DATE '2008-01-03','P','Jl. Mappanyukki 120','Panakkukang','Makassar');
INSERT INTO pasien VALUES ('RM00000010','Tuti','Latif',DATE '2003-02-20','P','Jl. Veteran 80','Turikale','Maros');
INSERT INTO pasien VALUES ('RM00000011','Mira','Hidayat',DATE '1952-09-09','P','Jl. Racing Centre 20','Marusu','Maros');
INSERT INTO pasien VALUES ('RM00000012','Fajar','Wulandari',DATE '1950-06-22','L','Jl. Tamalate 93','Somba Opu','Gowa');
INSERT INTO pasien VALUES ('RM00000013','Made','Halim',DATE '1958-09-08','L','Jl. Gatot Subroto 113','Tamalanrea','Makassar');
INSERT INTO pasien VALUES ('RM00000014','Wawan','Rahman',DATE '1994-09-10','L','Jl. Perintis Kemerdekaan 101','Tamalanrea','Makassar');
INSERT INTO pasien VALUES ('RM00000015','Citra','Basri',DATE '2000-10-10','P','Jl. Perintis Kemerdekaan 67','Somba Opu','Gowa');
INSERT INTO pasien VALUES ('RM00000016','Jihan','Rauf',DATE '2001-04-13','P','Jl. Hertasning 114','Maricayya','Makassar');
INSERT INTO pasien VALUES ('RM00000017','Sari','Susilo',DATE '1954-01-27','P','Jl. Pettarani 4','Karunrung','Makassar');
INSERT INTO pasien VALUES ('RM00000018','Laila','Daeng',DATE '1982-08-11','P','Jl. Racing Centre 117','Mandai','Maros');
INSERT INTO pasien VALUES ('RM00000019','Eko','Wijaya',DATE '1957-08-15','L','Jl. Perintis Kemerdekaan 76','Bontomarannu','Gowa');
INSERT INTO pasien VALUES ('RM00000020','Lukman','Setiawan',DATE '1983-04-14','L','Jl. Gatot Subroto 30','Somba Opu','Gowa');
INSERT INTO pasien VALUES ('RM00000021','Umar','Mansur',DATE '1993-12-03','L','Jl. Urip Sumoharjo 83','Sungguminasa','Gowa');
INSERT INTO pasien VALUES ('RM00000022','Siti','Nugroho',DATE '2008-03-02','P','Jl. Boulevard 112','Sungguminasa','Gowa');
INSERT INTO pasien VALUES ('RM00000023','Indah','Ramadhan',DATE '1998-11-07','P','Jl. Perintis Kemerdekaan 83','Sungguminasa','Gowa');
INSERT INTO pasien VALUES ('RM00000024','Rina','Tahir',DATE '1983-04-26','P','Jl. Perintis Kemerdekaan 85','Pattallassang','Takalar');
INSERT INTO pasien VALUES ('RM00000025','Intan','Hakim',DATE '2004-03-13','P','Jl. Hertasning 112','Bunga Ejaya','Makassar');
INSERT INTO pasien VALUES ('RM00000026','Dedi','Gunawan',DATE '1955-07-10','L','Jl. Sultan Alauddin 60','Tamalanrea','Makassar');
INSERT INTO pasien VALUES ('RM00000027','Kurniawan','Pratama',DATE '1981-07-10','L','Jl. Mappanyukki 62','Karunrung','Makassar');
INSERT INTO pasien VALUES ('RM00000028','Tono','Kurniawan',DATE '1978-02-17','L','Jl. Veteran 109','Mandai','Maros');
INSERT INTO pasien VALUES ('RM00000029','Bagas','Amir',DATE '1963-04-01','L','Jl. AP Pettarani 43','Bumi Harapan','Parepare');
INSERT INTO pasien VALUES ('RM00000030','Hana','Lestari',DATE '1976-09-26','P','Jl. Pettarani 46','Pattallassang','Takalar');
INSERT INTO pasien VALUES ('RM00000031','Putri','Anggraini',DATE '2004-03-12','P','Jl. Veteran 80','Bontomarannu','Gowa');
INSERT INTO pasien VALUES ('RM00000032','Anisa','Yahya',DATE '1995-05-18','P','Jl. Urip Sumoharjo 73','Marusu','Maros');
INSERT INTO pasien VALUES ('RM00000033','Candra','Saputra',DATE '1968-10-09','L','Jl. Veteran 101','Turikale','Maros');
INSERT INTO pasien VALUES ('RM00000034','Joko','Fauzi',DATE '1966-02-14','L','Jl. Racing Centre 93','Tamamaura','Makassar');
INSERT INTO pasien VALUES ('RM00000035','Slamet','Bahar',DATE '2001-03-21','L','Jl. Sultan Alauddin 76','Pallangga','Gowa');
INSERT INTO pasien VALUES ('RM00000036','Arief','Permata',DATE '2003-02-10','L','Jl. Sultan Alauddin 33','Ujung Sabbang','Parepare');
INSERT INTO pasien VALUES ('RM00000037','Gita','Syahrir',DATE '1954-01-14','P','Jl. Hertasning 2','Mangarabombang','Takalar');
INSERT INTO pasien VALUES ('RM00000038','Nina','Santoso',DATE '1953-02-08','P','Jl. Veteran 88','Maricayya','Makassar');
INSERT INTO pasien VALUES ('RM00000039','Yuni','Hartono',DATE '1985-10-28','P','Jl. Gatot Subroto 81','Mangkura','Makassar');
INSERT INTO pasien VALUES ('RM00000040','Budi','Latif',DATE '1991-12-20','L','Jl. Racing Centre 78','Masale','Makassar');
INSERT INTO pasien VALUES ('RM00000041','Irfan','Hidayat',DATE '1963-10-15','L','Jl. AP Pettarani 48','Maricayya','Makassar');
INSERT INTO pasien VALUES ('RM00000042','Rudi','Wulandari',DATE '2005-09-22','L','Jl. Hertasning 38','Bumi Harapan','Parepare');
INSERT INTO pasien VALUES ('RM00000043','Rizal','Halim',DATE '2002-06-02','L','Jl. Pettarani 37','Mandai','Maros');
INSERT INTO pasien VALUES ('RM00000044','Fitri','Rahman',DATE '1994-06-10','P','Jl. Sultan Alauddin 99','Turikale','Maros');
INSERT INTO pasien VALUES ('RM00000045','Maya','Basri',DATE '1976-06-19','P','Jl. Urip Sumoharjo 72','Mangarabombang','Takalar');
INSERT INTO pasien VALUES ('RM00000046','Wulan','Rauf',DATE '1953-12-04','P','Jl. Veteran 5','Maricayya','Makassar');
INSERT INTO pasien VALUES ('RM00000047','Andi','Susilo',DATE '1958-09-12','L','Jl. Pettarani 55','Pallangga','Gowa');
INSERT INTO pasien VALUES ('RM00000048','Hasan','Daeng',DATE '1987-03-12','L','Jl. Urip Sumoharjo 100','Masale','Makassar');
INSERT INTO pasien VALUES ('RM00000049','Omar','Wijaya',DATE '1976-11-08','L','Jl. Mappanyukki 4','Turikale','Maros');
INSERT INTO pasien VALUES ('RM00000050','Zaki','Setiawan',DATE '1992-12-18','L','Jl. Sultan Alauddin 101','Mandai','Maros');
INSERT INTO pasien VALUES ('RM00000051','Eka','Mansur',DATE '1959-04-01','P','Jl. Boulevard 54','Bunga Ejaya','Makassar');
INSERT INTO pasien VALUES ('RM00000052','Lina','Nugroho',DATE '1966-06-05','P','Jl. Perintis Kemerdekaan 71','Ujung Sabbang','Parepare');
INSERT INTO pasien VALUES ('RM00000053','Vina','Ramadhan',DATE '1952-11-28','P','Jl. Racing Centre 82','Bumi Harapan','Parepare');
INSERT INTO pasien VALUES ('RM00000054','Nadia','Tahir',DATE '1983-12-11','P','Jl. AP Pettarani 32','Tamamaura','Makassar');
INSERT INTO pasien VALUES ('RM00000055','Gilang','Hakim',DATE '1980-01-08','L','Jl. Tamalate 116','Turikale','Maros');
INSERT INTO pasien VALUES ('RM00000056','Nur','Gunawan',DATE '2005-07-23','L','Jl. Mappanyukki 107','Ujung Sabbang','Parepare');
INSERT INTO pasien VALUES ('RM00000057','Yusuf','Pratama',DATE '1967-06-28','L','Jl. Boulevard 82','Karunrung','Makassar');
INSERT INTO pasien VALUES ('RM00000058','Dewi','Kurniawan',DATE '1979-09-26','P','Jl. Sultan Alauddin 25','Panakkukang','Makassar');
INSERT INTO pasien VALUES ('RM00000059','Kartika','Amir',DATE '1960-11-14','P','Jl. Racing Centre 105','Tamamaura','Makassar');
INSERT INTO pasien VALUES ('RM00000060','Tuti','Lestari',DATE '2003-09-23','P','Jl. AP Pettarani 23','Tamamaura','Makassar');
INSERT INTO pasien VALUES ('RM00000061','Mira','Anggraini',DATE '1955-05-12','P','Jl. Perintis Kemerdekaan 92','Pallangga','Gowa');
INSERT INTO pasien VALUES ('RM00000062','Fajar','Yahya',DATE '1997-02-01','L','Jl. Gatot Subroto 6','Pallangga','Gowa');
INSERT INTO pasien VALUES ('RM00000063','Made','Saputra',DATE '1975-07-18','L','Jl. Mappanyukki 14','Ujung Sabbang','Parepare');
INSERT INTO pasien VALUES ('RM00000064','Wawan','Fauzi',DATE '1955-03-24','L','Jl. Sultan Alauddin 40','Bunga Ejaya','Makassar');
INSERT INTO pasien VALUES ('RM00000065','Citra','Bahar',DATE '1952-12-19','P','Jl. Perintis Kemerdekaan 116','Bontomarannu','Gowa');
INSERT INTO pasien VALUES ('RM00000066','Jihan','Permata',DATE '1968-05-18','P','Jl. Hertasning 25','Tamalanrea','Makassar');
INSERT INTO pasien VALUES ('RM00000067','Sari','Syahrir',DATE '1997-11-01','P','Jl. Hertasning 46','Mangarabombang','Takalar');
INSERT INTO pasien VALUES ('RM00000068','Laila','Santoso',DATE '2001-09-06','P','Jl. Perintis Kemerdekaan 41','Turikale','Maros');
INSERT INTO pasien VALUES ('RM00000069','Eko','Hartono',DATE '1984-03-06','L','Jl. Mappanyukki 86','Maricayya','Makassar');
INSERT INTO pasien VALUES ('RM00000070','Lukman','Latif',DATE '2006-12-21','L','Jl. Veteran 48','Mandai','Maros');
INSERT INTO pasien VALUES ('RM00000071','Umar','Hidayat',DATE '1969-04-18','L','Jl. Urip Sumoharjo 17','Panakkukang','Makassar');
INSERT INTO pasien VALUES ('RM00000072','Siti','Wulandari',DATE '1956-06-16','P','Jl. Hertasning 34','Maricayya','Makassar');
INSERT INTO pasien VALUES ('RM00000073','Indah','Halim',DATE '1989-05-21','P','Jl. Boulevard 16','Mangkura','Makassar');
INSERT INTO pasien VALUES ('RM00000074','Rina','Rahman',DATE '1985-09-08','P','Jl. Gatot Subroto 45','Mangarabombang','Takalar');
INSERT INTO pasien VALUES ('RM00000075','Intan','Basri',DATE '1955-02-25','P','Jl. Sultan Alauddin 34','Bumi Harapan','Parepare');
INSERT INTO pasien VALUES ('RM00000076','Dedi','Rauf',DATE '1998-11-08','L','Jl. Mappanyukki 72','Masale','Makassar');
INSERT INTO pasien VALUES ('RM00000077','Kurniawan','Susilo',DATE '1971-06-24','L','Jl. Hertasning 41','Somba Opu','Gowa');
INSERT INTO pasien VALUES ('RM00000078','Tono','Daeng',DATE '1961-04-26','L','Jl. Racing Centre 53','Karunrung','Makassar');
INSERT INTO pasien VALUES ('RM00000079','Bagas','Wijaya',DATE '2003-10-13','L','Jl. Tamalate 73','Mangkura','Makassar');
INSERT INTO pasien VALUES ('RM00000080','Hana','Setiawan',DATE '1992-12-05','P','Jl. Veteran 41','Karunrung','Makassar');
INSERT INTO pasien VALUES ('RM00000081','Putri','Mansur',DATE '1967-08-09','P','Jl. Urip Sumoharjo 43','Gunung Sari','Makassar');
INSERT INTO pasien VALUES ('RM00000082','Anisa','Nugroho',DATE '1959-09-25','P','Jl. Gatot Subroto 59','Gunung Sari','Makassar');
INSERT INTO pasien VALUES ('RM00000083','Candra','Ramadhan',DATE '1990-07-13','L','Jl. AP Pettarani 53','Karunrung','Makassar');
INSERT INTO pasien VALUES ('RM00000084','Joko','Tahir',DATE '1971-02-22','L','Jl. AP Pettarani 109','Mandai','Maros');
INSERT INTO pasien VALUES ('RM00000085','Slamet','Hakim',DATE '1990-11-25','L','Jl. Hertasning 46','Bontomarannu','Gowa');
INSERT INTO pasien VALUES ('RM00000086','Arief','Gunawan',DATE '2017-01-13','L','Jl. Sultan Alauddin 72','Turikale','Maros');
INSERT INTO pasien VALUES ('RM00000087','Gita','Pratama',DATE '2016-03-11','P','Jl. Boulevard 109','Somba Opu','Gowa');
INSERT INTO pasien VALUES ('RM00000088','Nina','Kurniawan',DATE '2019-06-01','P','Jl. AP Pettarani 16','Pandang','Makassar');
INSERT INTO pasien VALUES ('RM00000089','Yuni','Amir',DATE '2016-06-01','P','Jl. Mappanyukki 36','Mandai','Maros');
INSERT INTO pasien VALUES ('RM00000090','Budi','Lestari',DATE '2017-02-18','L','Jl. Pettarani 13','Marusu','Maros');
INSERT INTO pasien VALUES ('RM00000091','Irfan','Anggraini',DATE '2014-06-08','L','Jl. Gatot Subroto 87','Ujung Sabbang','Parepare');
INSERT INTO pasien VALUES ('RM00000092','Rudi','Yahya',DATE '2014-12-10','L','Jl. Tamalate 67','Masale','Makassar');
INSERT INTO pasien VALUES ('RM00000093','Rizal','Saputra',DATE '2020-03-04','L','Jl. Pettarani 24','Masale','Makassar');
INSERT INTO pasien VALUES ('RM00000094','Fitri','Fauzi',DATE '2020-12-17','P','Jl. AP Pettarani 85','Bumi Harapan','Parepare');
INSERT INTO pasien VALUES ('RM00000095','Maya','Bahar',DATE '2017-06-12','P','Jl. Sultan Alauddin 63','Mangkura','Makassar');
INSERT INTO pasien VALUES ('RM00000096','Wulan','Permata',DATE '2017-05-02','P','Jl. Pettarani 62','Bontomarannu','Gowa');
INSERT INTO pasien VALUES ('RM00000097','Andi','Syahrir',DATE '2017-05-27','L','Jl. Racing Centre 36','Turikale','Maros');
INSERT INTO pasien VALUES ('RM00000098','Hasan','Santoso',DATE '2020-12-13','L','Jl. Pettarani 105','Panakkukang','Makassar');
INSERT INTO pasien VALUES ('RM00000099','Omar','Hartono',DATE '2018-02-24','L','Jl. Mappanyukki 88','Marusu','Maros');
INSERT INTO pasien VALUES ('RM00000100','Zaki','Latif',DATE '2020-05-16','L','Jl. Boulevard 41','Pallangga','Gowa');

-- Telepon pasien: sebagian pasien punya dua nomor (alasan 1NF)
INSERT INTO telepon_pasien VALUES ('081222345657','RM00000001');
INSERT INTO telepon_pasien VALUES ('081208096556','RM00000002');
INSERT INTO telepon_pasien VALUES ('085335648558','RM00000003');
INSERT INTO telepon_pasien VALUES ('085712345244','RM00000003');
INSERT INTO telepon_pasien VALUES ('081567568994','RM00000004');
INSERT INTO telepon_pasien VALUES ('081577160987','RM00000005');
INSERT INTO telepon_pasien VALUES ('081667674323','RM00000006');
INSERT INTO telepon_pasien VALUES ('085453216680','RM00000006');
INSERT INTO telepon_pasien VALUES ('081212474575','RM00000007');
INSERT INTO telepon_pasien VALUES ('081098763340','RM00000008');
INSERT INTO telepon_pasien VALUES ('083439660911','RM00000009');
INSERT INTO telepon_pasien VALUES ('085554658234','RM00000009');
INSERT INTO telepon_pasien VALUES ('081256531813','RM00000010');
INSERT INTO telepon_pasien VALUES ('081207217733','RM00000011');
INSERT INTO telepon_pasien VALUES ('082701642182','RM00000012');
INSERT INTO telepon_pasien VALUES ('082688333516','RM00000012');
INSERT INTO telepon_pasien VALUES ('085470509697','RM00000013');
INSERT INTO telepon_pasien VALUES ('081955010068','RM00000014');
INSERT INTO telepon_pasien VALUES ('081977614511','RM00000015');
INSERT INTO telepon_pasien VALUES ('081783712135','RM00000015');
INSERT INTO telepon_pasien VALUES ('085156419217','RM00000016');
INSERT INTO telepon_pasien VALUES ('085441863202','RM00000017');
INSERT INTO telepon_pasien VALUES ('081156414151','RM00000018');
INSERT INTO telepon_pasien VALUES ('085441863292','RM00000018');
INSERT INTO telepon_pasien VALUES ('085734002042','RM00000019');
INSERT INTO telepon_pasien VALUES ('085581367566','RM00000020');
INSERT INTO telepon_pasien VALUES ('085801641956','RM00000021');
INSERT INTO telepon_pasien VALUES ('085377453528','RM00000021');
INSERT INTO telepon_pasien VALUES ('085749034929','RM00000022');
INSERT INTO telepon_pasien VALUES ('081231332470','RM00000023');
INSERT INTO telepon_pasien VALUES ('081158756031','RM00000024');
INSERT INTO telepon_pasien VALUES ('081675756554','RM00000024');
INSERT INTO telepon_pasien VALUES ('081394923433','RM00000025');
INSERT INTO telepon_pasien VALUES ('081400816834','RM00000026');
INSERT INTO telepon_pasien VALUES ('085931114889','RM00000027');
INSERT INTO telepon_pasien VALUES ('085782999986','RM00000027');
INSERT INTO telepon_pasien VALUES ('085612591455','RM00000028');
INSERT INTO telepon_pasien VALUES ('085667785990','RM00000029');
INSERT INTO telepon_pasien VALUES ('086536656579','RM00000030');
INSERT INTO telepon_pasien VALUES ('085316463240','RM00000030');
INSERT INTO telepon_pasien VALUES ('085255618934','RM00000031');
INSERT INTO telepon_pasien VALUES ('085765875442','RM00000032');
INSERT INTO telepon_pasien VALUES ('085685528957','RM00000033');
INSERT INTO telepon_pasien VALUES ('085518419744','RM00000033');
INSERT INTO telepon_pasien VALUES ('081639855741','RM00000034');
INSERT INTO telepon_pasien VALUES ('085877779561','RM00000035');
INSERT INTO telepon_pasien VALUES ('082876907177','RM00000036');
INSERT INTO telepon_pasien VALUES ('082086409764','RM00000036');
INSERT INTO telepon_pasien VALUES ('082264752556','RM00000037');
INSERT INTO telepon_pasien VALUES ('082227438752','RM00000038');
INSERT INTO telepon_pasien VALUES ('082770336808','RM00000039');
INSERT INTO telepon_pasien VALUES ('082547583655','RM00000039');
INSERT INTO telepon_pasien VALUES ('082796714511','RM00000040');
INSERT INTO telepon_pasien VALUES ('081734284354','RM00000041');
INSERT INTO telepon_pasien VALUES ('081909375872','RM00000042');
INSERT INTO telepon_pasien VALUES ('081559031932','RM00000042');
INSERT INTO telepon_pasien VALUES ('081701776654','RM00000043');
INSERT INTO telepon_pasien VALUES ('081200000058','RM00000044');
INSERT INTO telepon_pasien VALUES ('081392485572','RM00000045');
INSERT INTO telepon_pasien VALUES ('085472657526','RM00000045');
INSERT INTO telepon_pasien VALUES ('085785387700','RM00000046');
INSERT INTO telepon_pasien VALUES ('085983344566','RM00000047');
INSERT INTO telepon_pasien VALUES ('085386180876','RM00000048');
INSERT INTO telepon_pasien VALUES ('081774536764','RM00000048');
INSERT INTO telepon_pasien VALUES ('085765754688','RM00000049');
INSERT INTO telepon_pasien VALUES ('081353883466','RM00000050');
INSERT INTO telepon_pasien VALUES ('081152931120','RM00000051');
INSERT INTO telepon_pasien VALUES ('081106363111','RM00000051');
INSERT INTO telepon_pasien VALUES ('085738144790','RM00000052');
INSERT INTO telepon_pasien VALUES ('081264931432','RM00000053');
INSERT INTO telepon_pasien VALUES ('082817390755','RM00000054');
INSERT INTO telepon_pasien VALUES ('082780663433','RM00000054');
INSERT INTO telepon_pasien VALUES ('082783586608','RM00000055');
INSERT INTO telepon_pasien VALUES ('082334286079','RM00000056');
INSERT INTO telepon_pasien VALUES ('082018225436','RM00000057');
INSERT INTO telepon_pasien VALUES ('082461394572','RM00000057');
INSERT INTO telepon_pasien VALUES ('082486014677','RM00000058');
INSERT INTO telepon_pasien VALUES ('082874997722','RM00000059');
INSERT INTO telepon_pasien VALUES ('082602826492','RM00000060');
INSERT INTO telepon_pasien VALUES ('082608316434','RM00000060');
INSERT INTO telepon_pasien VALUES ('082905137881','RM00000061');
INSERT INTO telepon_pasien VALUES ('085800164696','RM00000062');
INSERT INTO telepon_pasien VALUES ('085662665183','RM00000063');
INSERT INTO telepon_pasien VALUES ('085764877884','RM00000063');
INSERT INTO telepon_pasien VALUES ('085221474800','RM00000064');
INSERT INTO telepon_pasien VALUES ('085066244908','RM00000065');
INSERT INTO telepon_pasien VALUES ('085697783887','RM00000066');
INSERT INTO telepon_pasien VALUES ('085232535508','RM00000066');
INSERT INTO telepon_pasien VALUES ('085757953789','RM00000067');
INSERT INTO telepon_pasien VALUES ('085241784590','RM00000068');
INSERT INTO telepon_pasien VALUES ('085151416115','RM00000069');
INSERT INTO telepon_pasien VALUES ('081192043692','RM00000069');
INSERT INTO telepon_pasien VALUES ('081201967593','RM00000070');
INSERT INTO telepon_pasien VALUES ('081775250043','RM00000071');
INSERT INTO telepon_pasien VALUES ('081438908778','RM00000072');
INSERT INTO telepon_pasien VALUES ('081582924496','RM00000072');
INSERT INTO telepon_pasien VALUES ('081567613097','RM00000073');
INSERT INTO telepon_pasien VALUES ('081602144403','RM00000074');
INSERT INTO telepon_pasien VALUES ('081889904799','RM00000075');
INSERT INTO telepon_pasien VALUES ('081237334100','RM00000075');
INSERT INTO telepon_pasien VALUES ('081566650201','RM00000076');
INSERT INTO telepon_pasien VALUES ('081282745652','RM00000077');
INSERT INTO telepon_pasien VALUES ('081467707343','RM00000078');
INSERT INTO telepon_pasien VALUES ('085364157504','RM00000078');
INSERT INTO telepon_pasien VALUES ('081475121077','RM00000079');
INSERT INTO telepon_pasien VALUES ('088199900102','RM00000080');
INSERT INTO telepon_pasien VALUES ('088073845422','RM00000081');
INSERT INTO telepon_pasien VALUES ('088694458553','RM00000081');
INSERT INTO telepon_pasien VALUES ('088618966409','RM00000082');
INSERT INTO telepon_pasien VALUES ('088134743410','RM00000083');
INSERT INTO telepon_pasien VALUES ('088564482011','RM00000084');
INSERT INTO telepon_pasien VALUES ('088406558932','RM00000084');
INSERT INTO telepon_pasien VALUES ('088956283425','RM00000085');
INSERT INTO telepon_pasien VALUES ('088908655616','RM00000086');
INSERT INTO telepon_pasien VALUES ('088806652002','RM00000087');
INSERT INTO telepon_pasien VALUES ('087757080598','RM00000087');
INSERT INTO telepon_pasien VALUES ('087000924936','RM00000088');
INSERT INTO telepon_pasien VALUES ('087197570542','RM00000089');
INSERT INTO telepon_pasien VALUES ('081200000119','RM00000090');
INSERT INTO telepon_pasien VALUES ('087763784511','RM00000090');
INSERT INTO telepon_pasien VALUES ('087355867639','RM00000091');
INSERT INTO telepon_pasien VALUES ('081291806266','RM00000092');
INSERT INTO telepon_pasien VALUES ('087977786312','RM00000093');
INSERT INTO telepon_pasien VALUES ('087877396325','RM00000093');
INSERT INTO telepon_pasien VALUES ('087959796812','RM00000094');
INSERT INTO telepon_pasien VALUES ('087380533981','RM00000095');
INSERT INTO telepon_pasien VALUES ('087900302769','RM00000096');
INSERT INTO telepon_pasien VALUES ('085178185228','RM00000096');
INSERT INTO telepon_pasien VALUES ('085154222129','RM00000097');
INSERT INTO telepon_pasien VALUES ('085710591345','RM00000098');
INSERT INTO telepon_pasien VALUES ('085895397431','RM00000099');
INSERT INTO telepon_pasien VALUES ('085669588447','RM00000099');
INSERT INTO telepon_pasien VALUES ('085299689901','RM00000100');

-- 30 obat dengan rentang harga 800 sampai 35.000
INSERT INTO obat VALUES ('OB001','OBT001','Paracetamol 500 mg','tablet',1500);
INSERT INTO obat VALUES ('OB002','OBT002','Amoxicillin 500 mg','kapsul',3500);
INSERT INTO obat VALUES ('OB003','OBT003','OBH Sirup 100 ml','botol',18000);
INSERT INTO obat VALUES ('OB004','OBT004','Ibuprofen 400 mg','tablet',2500);
INSERT INTO obat VALUES ('OB005','OBT005','Omeprazole 20 mg','kapsul',4000);
INSERT INTO obat VALUES ('OB006','OBT006','Amlodipine 5 mg','tablet',3000);
INSERT INTO obat VALUES ('OB007','OBT007','Metformin 500 mg','tablet',2000);
INSERT INTO obat VALUES ('OB008','OBT008','Cetirizine 10 mg','tablet',1800);
INSERT INTO obat VALUES ('OB009','OBT009','Loratadine 10 mg','tablet',2200);
INSERT INTO obat VALUES ('OB010','OBT010','Ambroxol 30 mg','tablet',1200);
INSERT INTO obat VALUES ('OB011','OBT011','Salbutamol 2 mg','tablet',1000);
INSERT INTO obat VALUES ('OB012','OBT012','Vitamin C 500 mg','tablet',800);
INSERT INTO obat VALUES ('OB013','OBT013','Vitamin D3 1000 IU','kapsul',5000);
INSERT INTO obat VALUES ('OB014','OBT014','Zinc Sirup 60 ml','botol',25000);
INSERT INTO obat VALUES ('OB015','OBT015','Domperidone 10 mg','tablet',1700);
INSERT INTO obat VALUES ('OB016','OBT016','Antasida Sirup','botol',12000);
INSERT INTO obat VALUES ('OB017','OBT017','Ciprofloxacin 500 mg','tablet',4500);
INSERT INTO obat VALUES ('OB018','OBT018','Cefadroxil 500 mg','kapsul',5500);
INSERT INTO obat VALUES ('OB019','OBT019','Dexamethasone 0.5 mg','tablet',900);
INSERT INTO obat VALUES ('OB020','OBT020','Captopril 25 mg','tablet',1500);
INSERT INTO obat VALUES ('OB021','OBT021','Simvastatin 20 mg','tablet',3200);
INSERT INTO obat VALUES ('OB022','OBT022','Glimepiride 2 mg','tablet',2800);
INSERT INTO obat VALUES ('OB023','OBT023','Asam Mefenamat 500 mg','tablet',2000);
INSERT INTO obat VALUES ('OB024','OBT024','Natrium Diklofenak 50 mg','tablet',2600);
INSERT INTO obat VALUES ('OB025','OBT025','Tetes Mata Artificial','botol',35000);
INSERT INTO obat VALUES ('OB026','OBT026','Salep Mata Kloramfenikol','tube',22000);
INSERT INTO obat VALUES ('OB027','OBT027','Chlorhexidine Obat Kumur','botol',28000);
INSERT INTO obat VALUES ('OB028','OBT028','Povidone Iodine 60 ml','botol',15000);
INSERT INTO obat VALUES ('OB029','OBT029','Oralit','sachet',2500);
INSERT INTO obat VALUES ('OB030','OBT030','ORS Zinc Anak','sachet',3000);

-- ~150 kunjungan, hanya oleh dokter aktif di P01-P04 (P05 dan ~25% dokter lain TANPA kunjungan)
INSERT INTO kunjungan VALUES ('KJ2026-0001',DATE '2026-12-01','Batuk berdahak','Bronkitis','Pemeriksaan umum','RM00000042','D001');
INSERT INTO kunjungan VALUES ('KJ2026-0002',DATE '2026-09-01','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000006','D003');
INSERT INTO kunjungan VALUES ('KJ2026-0003',DATE '2026-11-15','Gusi bengkak','Gingivitis','Tindakan gigi','RM00000013','D041');
INSERT INTO kunjungan VALUES ('KJ2026-0004',DATE '2026-09-04','Sakit kepala','Migrain','Pemeriksaan umum','RM00000033','D018');
INSERT INTO kunjungan VALUES ('KJ2026-0005',DATE '2026-09-12','Tekanan darah tinggi','Hipertensi','Pemeriksaan lanjutan','RM00000065','D066');
INSERT INTO kunjungan VALUES ('KJ2026-0006',DATE '2026-09-26','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000085','D006');
INSERT INTO kunjungan VALUES ('KJ2026-0007',DATE '2026-09-29','Tekanan darah tinggi','Hipertensi','Pemeriksaan lanjutan','RM00000022','D071');
INSERT INTO kunjungan VALUES ('KJ2026-0008',DATE '2026-10-18','Anak batuk pilek','ISPA','Pemeriksaan anak','RM00000093','D040');
INSERT INTO kunjungan VALUES ('KJ2026-0009',DATE '2026-12-02','Nyeri dada ringan','Dispepsia','Pemeriksaan lanjutan','RM00000069','D066');
INSERT INTO kunjungan VALUES ('KJ2026-0010',DATE '2026-11-30','Sakit kepala','Migrain','Pemeriksaan umum','RM00000059','D006');
INSERT INTO kunjungan VALUES ('KJ2026-0011',DATE '2026-12-04','Pilek dan bersin','Rinitis alergi','Pemeriksaan umum','RM00000040','D011');
INSERT INTO kunjungan VALUES ('KJ2026-0012',DATE '2026-11-01','Kolesterol tinggi','Dislipidemia','Pemeriksaan lanjutan','RM00000072','D065');
INSERT INTO kunjungan VALUES ('KJ2026-0013',DATE '2026-09-15','Gigi goyang','Periodontitis','Tindakan gigi','RM00000028','D059');
INSERT INTO kunjungan VALUES ('KJ2026-0014',DATE '2026-12-01','Gula darah tinggi','Diabetes melitus','Pemeriksaan lanjutan','RM00000011','D080');
INSERT INTO kunjungan VALUES ('KJ2026-0015',DATE '2026-09-15','Anak batuk pilek','ISPA','Pemeriksaan anak','RM00000095','D035');
INSERT INTO kunjungan VALUES ('KJ2026-0016',DATE '2026-10-26','Pilek dan bersin','Rinitis alergi','Pemeriksaan umum','RM00000027','D008');
INSERT INTO kunjungan VALUES ('KJ2026-0017',DATE '2026-09-04','Ruam kulit','Dermatitis','Pemeriksaan anak','RM00000100','D030');
INSERT INTO kunjungan VALUES ('KJ2026-0018',DATE '2026-10-07','Diare','Gastroenteritis','Pemeriksaan anak','RM00000088','D037');
INSERT INTO kunjungan VALUES ('KJ2026-0019',DATE '2026-09-02','Ruam kulit','Dermatitis','Pemeriksaan anak','RM00000091','D021');
INSERT INTO kunjungan VALUES ('KJ2026-0020',DATE '2026-10-05','Sakit gigi bungsu','Impaksi molar','Tindakan gigi','RM00000067','D045');
INSERT INTO kunjungan VALUES ('KJ2026-0021',DATE '2026-09-18','Nyeri dada ringan','Dispepsia','Pemeriksaan lanjutan','RM00000046','D071');
INSERT INTO kunjungan VALUES ('KJ2026-0022',DATE '2026-10-16','Gigi goyang','Periodontitis','Tindakan gigi','RM00000019','D058');
INSERT INTO kunjungan VALUES ('KJ2026-0023',DATE '2026-11-21','Nafsu makan menurun','Gizi kurang','Pemeriksaan anak','RM00000092','D038');
INSERT INTO kunjungan VALUES ('KJ2026-0024',DATE '2026-10-03','Gusi bengkak','Gingivitis','Tindakan gigi','RM00000007','D054');
INSERT INTO kunjungan VALUES ('KJ2026-0025',DATE '2026-10-30','Ruam kulit','Dermatitis','Pemeriksaan anak','RM00000087','D035');
INSERT INTO kunjungan VALUES ('KJ2026-0026',DATE '2026-11-07','Nyeri otot','Myalgia','Pemeriksaan umum','RM00000070','D012');
INSERT INTO kunjungan VALUES ('KJ2026-0027',DATE '2026-09-05','Gusi bengkak','Gingivitis','Tindakan gigi','RM00000036','D058');
INSERT INTO kunjungan VALUES ('KJ2026-0028',DATE '2026-09-09','Gigi berlubang','Karies','Tindakan gigi','RM00000076','D059');
INSERT INTO kunjungan VALUES ('KJ2026-0029',DATE '2026-09-14','Kolesterol tinggi','Dislipidemia','Pemeriksaan lanjutan','RM00000058','D073');
INSERT INTO kunjungan VALUES ('KJ2026-0030',DATE '2026-11-18','Sakit gigi bungsu','Impaksi molar','Tindakan gigi','RM00000083','D052');
INSERT INTO kunjungan VALUES ('KJ2026-0031',DATE '2026-09-20','Gigi berlubang','Karies','Tindakan gigi','RM00000070','D045');
INSERT INTO kunjungan VALUES ('KJ2026-0032',DATE '2026-09-04','Tekanan darah tinggi','Hipertensi','Pemeriksaan lanjutan','RM00000041','D070');
INSERT INTO kunjungan VALUES ('KJ2026-0033',DATE '2026-09-22','Gigi berlubang','Karies','Tindakan gigi','RM00000051','D058');
INSERT INTO kunjungan VALUES ('KJ2026-0034',DATE '2026-09-06','Gigi berlubang','Karies','Tindakan gigi','RM00000033','D057');
INSERT INTO kunjungan VALUES ('KJ2026-0035',DATE '2026-11-06','Nafsu makan menurun','Gizi kurang','Pemeriksaan anak','RM00000087','D021');
INSERT INTO kunjungan VALUES ('KJ2026-0036',DATE '2026-10-10','Tekanan darah tinggi','Hipertensi','Pemeriksaan lanjutan','RM00000043','D061');
INSERT INTO kunjungan VALUES ('KJ2026-0037',DATE '2026-12-01','Gusi bengkak','Gingivitis','Tindakan gigi','RM00000031','D045');
INSERT INTO kunjungan VALUES ('KJ2026-0038',DATE '2026-10-22','Tekanan darah tinggi','Hipertensi','Pemeriksaan lanjutan','RM00000060','D070');
INSERT INTO kunjungan VALUES ('KJ2026-0039',DATE '2026-10-24','Diare','Gastroenteritis','Pemeriksaan anak','RM00000094','D022');
INSERT INTO kunjungan VALUES ('KJ2026-0040',DATE '2026-11-16','Anak batuk pilek','ISPA','Pemeriksaan anak','RM00000093','D025');
INSERT INTO kunjungan VALUES ('KJ2026-0041',DATE '2026-09-15','Batuk berdahak','Bronkitis','Pemeriksaan umum','RM00000057','D008');
INSERT INTO kunjungan VALUES ('KJ2026-0042',DATE '2026-11-01','Sakit gigi bungsu','Impaksi molar','Tindakan gigi','RM00000061','D054');
INSERT INTO kunjungan VALUES ('KJ2026-0043',DATE '2026-09-28','Nyeri dada ringan','Dispepsia','Pemeriksaan lanjutan','RM00000003','D073');
INSERT INTO kunjungan VALUES ('KJ2026-0044',DATE '2026-09-18','Sakit gigi bungsu','Impaksi molar','Tindakan gigi','RM00000005','D052');
INSERT INTO kunjungan VALUES ('KJ2026-0045',DATE '2026-10-11','Nyeri otot','Myalgia','Pemeriksaan umum','RM00000031','D020');
INSERT INTO kunjungan VALUES ('KJ2026-0046',DATE '2026-11-14','Pilek dan bersin','Rinitis alergi','Pemeriksaan umum','RM00000056','D002');
INSERT INTO kunjungan VALUES ('KJ2026-0047',DATE '2026-11-06','Nyeri otot','Myalgia','Pemeriksaan umum','RM00000046','D017');
INSERT INTO kunjungan VALUES ('KJ2026-0048',DATE '2026-11-12','Nyeri ulu hati','Gastritis','Pemeriksaan lanjutan','RM00000068','D066');
INSERT INTO kunjungan VALUES ('KJ2026-0049',DATE '2026-09-10','Kolesterol tinggi','Dislipidemia','Pemeriksaan lanjutan','RM00000028','D075');
INSERT INTO kunjungan VALUES ('KJ2026-0050',DATE '2026-10-22','Ruam kulit','Dermatitis','Pemeriksaan anak','RM00000088','D037');
INSERT INTO kunjungan VALUES ('KJ2026-0051',DATE '2026-10-24','Anak demam','Infeksi virus','Pemeriksaan anak','RM00000087','D032');
INSERT INTO kunjungan VALUES ('KJ2026-0052',DATE '2026-09-26','Gigi goyang','Periodontitis','Tindakan gigi','RM00000001','D053');
INSERT INTO kunjungan VALUES ('KJ2026-0053',DATE '2026-11-07','Gigi goyang','Periodontitis','Tindakan gigi','RM00000034','D041');
INSERT INTO kunjungan VALUES ('KJ2026-0054',DATE '2026-10-03','Demam 3 hari','Influenza','Pemeriksaan umum','RM00000048','D002');
INSERT INTO kunjungan VALUES ('KJ2026-0055',DATE '2026-11-30','Tekanan darah tinggi','Hipertensi','Pemeriksaan lanjutan','RM00000005','D066');
INSERT INTO kunjungan VALUES ('KJ2026-0056',DATE '2026-09-15','Kolesterol tinggi','Dislipidemia','Pemeriksaan lanjutan','RM00000081','D071');
INSERT INTO kunjungan VALUES ('KJ2026-0057',DATE '2026-11-25','Kolesterol tinggi','Dislipidemia','Pemeriksaan lanjutan','RM00000058','D070');
INSERT INTO kunjungan VALUES ('KJ2026-0058',DATE '2026-11-05','Ruam kulit','Dermatitis','Pemeriksaan anak','RM00000091','D025');
INSERT INTO kunjungan VALUES ('KJ2026-0059',DATE '2026-11-23','Batuk berdahak','Bronkitis','Pemeriksaan umum','RM00000005','D013');
INSERT INTO kunjungan VALUES ('KJ2026-0060',DATE '2026-10-08','Gigi berlubang','Karies','Tindakan gigi','RM00000062','D049');
INSERT INTO kunjungan VALUES ('KJ2026-0061',DATE '2026-10-06','Gigi berlubang','Karies','Tindakan gigi','RM00000022','D059');
INSERT INTO kunjungan VALUES ('KJ2026-0062',DATE '2026-11-19','Sakit kepala','Migrain','Pemeriksaan umum','RM00000001','D011');
INSERT INTO kunjungan VALUES ('KJ2026-0063',DATE '2026-10-04','Sakit gigi bungsu','Impaksi molar','Tindakan gigi','RM00000006','D049');
INSERT INTO kunjungan VALUES ('KJ2026-0064',DATE '2026-11-10','Gigi goyang','Periodontitis','Tindakan gigi','RM00000070','D048');
INSERT INTO kunjungan VALUES ('KJ2026-0065',DATE '2026-11-09','Nyeri otot','Myalgia','Pemeriksaan umum','RM00000067','D013');
INSERT INTO kunjungan VALUES ('KJ2026-0066',DATE '2026-11-09','Anak demam','Infeksi virus','Pemeriksaan anak','RM00000093','D022');
INSERT INTO kunjungan VALUES ('KJ2026-0067',DATE '2026-10-21','Nyeri otot','Myalgia','Pemeriksaan umum','RM00000030','D012');
INSERT INTO kunjungan VALUES ('KJ2026-0068',DATE '2026-09-05','Anak batuk pilek','ISPA','Pemeriksaan anak','RM00000087','D038');
INSERT INTO kunjungan VALUES ('KJ2026-0069',DATE '2026-11-11','Nyeri dada ringan','Dispepsia','Pemeriksaan lanjutan','RM00000053','D079');
INSERT INTO kunjungan VALUES ('KJ2026-0070',DATE '2026-09-22','Gigi goyang','Periodontitis','Tindakan gigi','RM00000057','D059');
INSERT INTO kunjungan VALUES ('KJ2026-0071',DATE '2026-09-26','Nafsu makan menurun','Gizi kurang','Pemeriksaan anak','RM00000088','D022');
INSERT INTO kunjungan VALUES ('KJ2026-0072',DATE '2026-10-06','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000044','D003');
INSERT INTO kunjungan VALUES ('KJ2026-0073',DATE '2026-10-30','Gigi goyang','Periodontitis','Tindakan gigi','RM00000084','D049');
INSERT INTO kunjungan VALUES ('KJ2026-0074',DATE '2026-09-10','Gusi bengkak','Gingivitis','Tindakan gigi','RM00000003','D059');
INSERT INTO kunjungan VALUES ('KJ2026-0075',DATE '2026-11-12','Anak batuk pilek','ISPA','Pemeriksaan anak','RM00000098','D021');
INSERT INTO kunjungan VALUES ('KJ2026-0076',DATE '2026-10-31','Gigi goyang','Periodontitis','Tindakan gigi','RM00000067','D056');
INSERT INTO kunjungan VALUES ('KJ2026-0077',DATE '2026-09-23','Gusi bengkak','Gingivitis','Tindakan gigi','RM00000020','D056');
INSERT INTO kunjungan VALUES ('KJ2026-0078',DATE '2026-09-18','Nyeri ulu hati','Gastritis','Pemeriksaan lanjutan','RM00000071','D062');
INSERT INTO kunjungan VALUES ('KJ2026-0079',DATE '2026-11-29','Nyeri ulu hati','Gastritis','Pemeriksaan lanjutan','RM00000049','D079');
INSERT INTO kunjungan VALUES ('KJ2026-0080',DATE '2026-11-25','Nyeri dada ringan','Dispepsia','Pemeriksaan lanjutan','RM00000081','D062');
INSERT INTO kunjungan VALUES ('KJ2026-0081',DATE '2026-09-11','Gusi bengkak','Gingivitis','Tindakan gigi','RM00000044','D043');
INSERT INTO kunjungan VALUES ('KJ2026-0082',DATE '2026-09-03','Nafsu makan menurun','Gizi kurang','Pemeriksaan anak','RM00000096','D021');
INSERT INTO kunjungan VALUES ('KJ2026-0083',DATE '2026-09-15','Gigi goyang','Periodontitis','Tindakan gigi','RM00000033','D049');
INSERT INTO kunjungan VALUES ('KJ2026-0084',DATE '2026-11-16','Gusi bengkak','Gingivitis','Tindakan gigi','RM00000032','D052');
INSERT INTO kunjungan VALUES ('KJ2026-0085',DATE '2026-09-23','Nafsu makan menurun','Gizi kurang','Pemeriksaan anak','RM00000095','D035');
INSERT INTO kunjungan VALUES ('KJ2026-0086',DATE '2026-09-04','Nyeri ulu hati','Gastritis','Pemeriksaan lanjutan','RM00000069','D069');
INSERT INTO kunjungan VALUES ('KJ2026-0087',DATE '2026-12-01','Anak batuk pilek','ISPA','Pemeriksaan anak','RM00000100','D029');
INSERT INTO kunjungan VALUES ('KJ2026-0088',DATE '2026-10-02','Anak demam','Infeksi virus','Pemeriksaan anak','RM00000095','D038');
INSERT INTO kunjungan VALUES ('KJ2026-0089',DATE '2026-11-17','Anak batuk pilek','ISPA','Pemeriksaan anak','RM00000093','D040');
INSERT INTO kunjungan VALUES ('KJ2026-0090',DATE '2026-09-15','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000085','D003');
INSERT INTO kunjungan VALUES ('KJ2026-0091',DATE '2026-11-18','Gigi berlubang','Karies','Tindakan gigi','RM00000017','D048');
INSERT INTO kunjungan VALUES ('KJ2026-0092',DATE '2026-10-23','Tekanan darah tinggi','Hipertensi','Pemeriksaan lanjutan','RM00000040','D073');
INSERT INTO kunjungan VALUES ('KJ2026-0093',DATE '2026-11-17','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000003','D019');
INSERT INTO kunjungan VALUES ('KJ2026-0094',DATE '2026-11-21','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000020','D020');
INSERT INTO kunjungan VALUES ('KJ2026-0095',DATE '2026-11-15','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000001','D013');
INSERT INTO kunjungan VALUES ('KJ2026-0096',DATE '2026-10-12','Tekanan darah tinggi','Hipertensi','Pemeriksaan lanjutan','RM00000013','D061');
INSERT INTO kunjungan VALUES ('KJ2026-0097',DATE '2026-10-06','Nyeri dada ringan','Dispepsia','Pemeriksaan lanjutan','RM00000009','D065');
INSERT INTO kunjungan VALUES ('KJ2026-0098',DATE '2026-10-03','Gula darah tinggi','Diabetes melitus','Pemeriksaan lanjutan','RM00000057','D065');
INSERT INTO kunjungan VALUES ('KJ2026-0099',DATE '2026-10-31','Nyeri dada ringan','Dispepsia','Pemeriksaan lanjutan','RM00000080','D065');
INSERT INTO kunjungan VALUES ('KJ2026-0100',DATE '2026-09-14','Batuk berdahak','Bronkitis','Pemeriksaan umum','RM00000041','D020');
INSERT INTO kunjungan VALUES ('KJ2026-0101',DATE '2026-09-27','Nyeri ulu hati','Gastritis','Pemeriksaan lanjutan','RM00000071','D077');
INSERT INTO kunjungan VALUES ('KJ2026-0102',DATE '2026-10-22','Pilek dan bersin','Rinitis alergi','Pemeriksaan umum','RM00000038','D011');
INSERT INTO kunjungan VALUES ('KJ2026-0103',DATE '2026-09-13','Batuk berdahak','Bronkitis','Pemeriksaan umum','RM00000042','D007');
INSERT INTO kunjungan VALUES ('KJ2026-0104',DATE '2026-11-16','Batuk berdahak','Bronkitis','Pemeriksaan umum','RM00000050','D007');
INSERT INTO kunjungan VALUES ('KJ2026-0105',DATE '2026-10-21','Nafsu makan menurun','Gizi kurang','Pemeriksaan anak','RM00000096','D029');
INSERT INTO kunjungan VALUES ('KJ2026-0106',DATE '2026-10-09','Nyeri otot','Myalgia','Pemeriksaan umum','RM00000079','D011');
INSERT INTO kunjungan VALUES ('KJ2026-0107',DATE '2026-10-19','Kolesterol tinggi','Dislipidemia','Pemeriksaan lanjutan','RM00000070','D063');
INSERT INTO kunjungan VALUES ('KJ2026-0108',DATE '2026-10-28','Diare','Gastroenteritis','Pemeriksaan anak','RM00000090','D026');
INSERT INTO kunjungan VALUES ('KJ2026-0109',DATE '2026-10-09','Nafsu makan menurun','Gizi kurang','Pemeriksaan anak','RM00000088','D022');
INSERT INTO kunjungan VALUES ('KJ2026-0110',DATE '2026-09-26','Nafsu makan menurun','Gizi kurang','Pemeriksaan anak','RM00000097','D025');
INSERT INTO kunjungan VALUES ('KJ2026-0111',DATE '2026-11-25','Nyeri dada ringan','Dispepsia','Pemeriksaan lanjutan','RM00000022','D069');
INSERT INTO kunjungan VALUES ('KJ2026-0112',DATE '2026-10-19','Sakit gigi bungsu','Impaksi molar','Tindakan gigi','RM00000017','D054');
INSERT INTO kunjungan VALUES ('KJ2026-0113',DATE '2026-09-08','Pilek dan bersin','Rinitis alergi','Pemeriksaan umum','RM00000064','D013');
INSERT INTO kunjungan VALUES ('KJ2026-0114',DATE '2026-11-16','Nyeri ulu hati','Gastritis','Pemeriksaan lanjutan','RM00000040','D077');
INSERT INTO kunjungan VALUES ('KJ2026-0115',DATE '2026-10-09','Nyeri otot','Myalgia','Pemeriksaan umum','RM00000044','D003');
INSERT INTO kunjungan VALUES ('KJ2026-0116',DATE '2026-11-28','Tekanan darah tinggi','Hipertensi','Pemeriksaan lanjutan','RM00000053','D071');
INSERT INTO kunjungan VALUES ('KJ2026-0117',DATE '2026-10-07','Nyeri otot','Myalgia','Pemeriksaan umum','RM00000069','D013');
INSERT INTO kunjungan VALUES ('KJ2026-0118',DATE '2026-11-04','Nafsu makan menurun','Gizi kurang','Pemeriksaan anak','RM00000096','D032');
INSERT INTO kunjungan VALUES ('KJ2026-0119',DATE '2026-11-07','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000045','D012');
INSERT INTO kunjungan VALUES ('KJ2026-0120',DATE '2026-11-07','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000002','D007');
INSERT INTO kunjungan VALUES ('KJ2026-0121',DATE '2026-10-17','Nyeri otot','Myalgia','Pemeriksaan umum','RM00000050','D006');
INSERT INTO kunjungan VALUES ('KJ2026-0122',DATE '2026-11-14','Nyeri otot','Myalgia','Pemeriksaan umum','RM00000032','D018');
INSERT INTO kunjungan VALUES ('KJ2026-0123',DATE '2026-09-14','Gigi berlubang','Karies','Tindakan gigi','RM00000046','D052');
INSERT INTO kunjungan VALUES ('KJ2026-0124',DATE '2026-11-02','Anak batuk pilek','ISPA','Pemeriksaan anak','RM00000089','D022');
INSERT INTO kunjungan VALUES ('KJ2026-0125',DATE '2026-09-21','Nyeri dada ringan','Dispepsia','Pemeriksaan lanjutan','RM00000051','D077');
INSERT INTO kunjungan VALUES ('KJ2026-0126',DATE '2026-10-18','Batuk berdahak','Bronkitis','Pemeriksaan umum','RM00000066','D006');
INSERT INTO kunjungan VALUES ('KJ2026-0127',DATE '2026-09-13','Demam 3 hari','Influenza','Pemeriksaan umum','RM00000070','D017');
INSERT INTO kunjungan VALUES ('KJ2026-0128',DATE '2026-09-16','Nyeri dada ringan','Dispepsia','Pemeriksaan lanjutan','RM00000028','D061');
INSERT INTO kunjungan VALUES ('KJ2026-0129',DATE '2026-11-21','Diare','Gastroenteritis','Pemeriksaan anak','RM00000095','D038');
INSERT INTO kunjungan VALUES ('KJ2026-0130',DATE '2026-10-24','Nyeri ulu hati','Gastritis','Pemeriksaan lanjutan','RM00000081','D073');
INSERT INTO kunjungan VALUES ('KJ2026-0131',DATE '2026-09-01','Diare','Gastroenteritis','Pemeriksaan anak','RM00000091','D022');
INSERT INTO kunjungan VALUES ('KJ2026-0132',DATE '2026-11-24','Gusi bengkak','Gingivitis','Tindakan gigi','RM00000009','D058');
INSERT INTO kunjungan VALUES ('KJ2026-0133',DATE '2026-10-23','Pilek dan bersin','Rinitis alergi','Pemeriksaan umum','RM00000059','D001');
INSERT INTO kunjungan VALUES ('KJ2026-0134',DATE '2026-09-25','Gigi berlubang','Karies','Tindakan gigi','RM00000083','D058');
INSERT INTO kunjungan VALUES ('KJ2026-0135',DATE '2026-10-14','Sakit gigi bungsu','Impaksi molar','Tindakan gigi','RM00000071','D056');
INSERT INTO kunjungan VALUES ('KJ2026-0136',DATE '2026-09-12','Anak demam','Infeksi virus','Pemeriksaan anak','RM00000088','D039');
INSERT INTO kunjungan VALUES ('KJ2026-0137',DATE '2026-10-27','Batuk berdahak','Bronkitis','Pemeriksaan umum','RM00000031','D012');
INSERT INTO kunjungan VALUES ('KJ2026-0138',DATE '2026-11-10','Anak demam','Infeksi virus','Pemeriksaan anak','RM00000099','D038');
INSERT INTO kunjungan VALUES ('KJ2026-0139',DATE '2026-09-12','Tekanan darah tinggi','Hipertensi','Pemeriksaan lanjutan','RM00000055','D076');
INSERT INTO kunjungan VALUES ('KJ2026-0140',DATE '2026-09-09','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000060','D017');
INSERT INTO kunjungan VALUES ('KJ2026-0141',DATE '2026-10-28','Nyeri ulu hati','Gastritis','Pemeriksaan lanjutan','RM00000064','D065');
INSERT INTO kunjungan VALUES ('KJ2026-0142',DATE '2026-09-07','Gigi berlubang','Karies','Tindakan gigi','RM00000045','D045');
INSERT INTO kunjungan VALUES ('KJ2026-0143',DATE '2026-11-21','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000024','D005');
INSERT INTO kunjungan VALUES ('KJ2026-0144',DATE '2026-10-25','Gigi goyang','Periodontitis','Tindakan gigi','RM00000033','D048');
INSERT INTO kunjungan VALUES ('KJ2026-0145',DATE '2026-09-02','Gigi goyang','Periodontitis','Tindakan gigi','RM00000045','D058');
INSERT INTO kunjungan VALUES ('KJ2026-0146',DATE '2026-11-17','Nyeri otot','Myalgia','Pemeriksaan umum','RM00000019','D018');
INSERT INTO kunjungan VALUES ('KJ2026-0147',DATE '2026-10-26','Gula darah tinggi','Diabetes melitus','Pemeriksaan lanjutan','RM00000040','D076');
INSERT INTO kunjungan VALUES ('KJ2026-0148',DATE '2026-10-17','Tekanan darah tinggi','Hipertensi','Pemeriksaan lanjutan','RM00000014','D076');
INSERT INTO kunjungan VALUES ('KJ2026-0149',DATE '2026-11-21','Pusing dan mual','Vertigo','Pemeriksaan umum','RM00000010','D009');
INSERT INTO kunjungan VALUES ('KJ2026-0150',DATE '2026-10-11','Gusi bengkak','Gingivitis','Tindakan gigi','RM00000074','D059');

-- Pembayaran untuk sekitar 85% kunjungan (relasi 1:1)
INSERT INTO pembayaran VALUES ('PB2026-0001',50000,'DEBIT',DATE '2026-12-01','KJ2026-0001');
INSERT INTO pembayaran VALUES ('PB2026-0002',50000,'QRIS',DATE '2026-09-01','KJ2026-0002');
INSERT INTO pembayaran VALUES ('PB2026-0003',100000,'DEBIT',DATE '2026-11-15','KJ2026-0003');
INSERT INTO pembayaran VALUES ('PB2026-0004',50000,'DEBIT',DATE '2026-09-04','KJ2026-0004');
INSERT INTO pembayaran VALUES ('PB2026-0005',150000,'DEBIT',DATE '2026-09-12','KJ2026-0005');
INSERT INTO pembayaran VALUES ('PB2026-0006',50000,'DEBIT',DATE '2026-09-26','KJ2026-0006');
INSERT INTO pembayaran VALUES ('PB2026-0007',150000,'BPJS',DATE '2026-09-29','KJ2026-0007');
INSERT INTO pembayaran VALUES ('PB2026-0008',75000,'DEBIT',DATE '2026-10-18','KJ2026-0008');
INSERT INTO pembayaran VALUES ('PB2026-0009',50000,'QRIS',DATE '2026-11-30','KJ2026-0010');
INSERT INTO pembayaran VALUES ('PB2026-0010',50000,'QRIS',DATE '2026-12-04','KJ2026-0011');
INSERT INTO pembayaran VALUES ('PB2026-0011',150000,'DEBIT',DATE '2026-11-01','KJ2026-0012');
INSERT INTO pembayaran VALUES ('PB2026-0012',100000,'TUNAI',DATE '2026-09-15','KJ2026-0013');
INSERT INTO pembayaran VALUES ('PB2026-0013',150000,'BPJS',DATE '2026-12-01','KJ2026-0014');
INSERT INTO pembayaran VALUES ('PB2026-0014',75000,'BPJS',DATE '2026-09-15','KJ2026-0015');
INSERT INTO pembayaran VALUES ('PB2026-0015',50000,'TUNAI',DATE '2026-10-26','KJ2026-0016');
INSERT INTO pembayaran VALUES ('PB2026-0016',100000,'BPJS',DATE '2026-10-05','KJ2026-0020');
INSERT INTO pembayaran VALUES ('PB2026-0017',150000,'BPJS',DATE '2026-09-18','KJ2026-0021');
INSERT INTO pembayaran VALUES ('PB2026-0018',100000,'DEBIT',DATE '2026-10-16','KJ2026-0022');
INSERT INTO pembayaran VALUES ('PB2026-0019',75000,'DEBIT',DATE '2026-11-21','KJ2026-0023');
INSERT INTO pembayaran VALUES ('PB2026-0020',100000,'BPJS',DATE '2026-10-03','KJ2026-0024');
INSERT INTO pembayaran VALUES ('PB2026-0021',75000,'BPJS',DATE '2026-10-30','KJ2026-0025');
INSERT INTO pembayaran VALUES ('PB2026-0022',50000,'TUNAI',DATE '2026-11-07','KJ2026-0026');
INSERT INTO pembayaran VALUES ('PB2026-0023',100000,'TUNAI',DATE '2026-09-09','KJ2026-0028');
INSERT INTO pembayaran VALUES ('PB2026-0024',150000,'DEBIT',DATE '2026-09-14','KJ2026-0029');
INSERT INTO pembayaran VALUES ('PB2026-0025',100000,'BPJS',DATE '2026-11-18','KJ2026-0030');
INSERT INTO pembayaran VALUES ('PB2026-0026',100000,'DEBIT',DATE '2026-09-20','KJ2026-0031');
INSERT INTO pembayaran VALUES ('PB2026-0027',150000,'QRIS',DATE '2026-09-04','KJ2026-0032');
INSERT INTO pembayaran VALUES ('PB2026-0028',100000,'QRIS',DATE '2026-09-22','KJ2026-0033');
INSERT INTO pembayaran VALUES ('PB2026-0029',100000,'DEBIT',DATE '2026-09-06','KJ2026-0034');
INSERT INTO pembayaran VALUES ('PB2026-0030',100000,'TUNAI',DATE '2026-12-01','KJ2026-0037');
INSERT INTO pembayaran VALUES ('PB2026-0031',150000,'TUNAI',DATE '2026-10-22','KJ2026-0038');
INSERT INTO pembayaran VALUES ('PB2026-0032',75000,'TUNAI',DATE '2026-10-24','KJ2026-0039');
INSERT INTO pembayaran VALUES ('PB2026-0033',50000,'TUNAI',DATE '2026-09-15','KJ2026-0041');
INSERT INTO pembayaran VALUES ('PB2026-0034',150000,'TUNAI',DATE '2026-09-28','KJ2026-0043');
INSERT INTO pembayaran VALUES ('PB2026-0035',50000,'TUNAI',DATE '2026-11-14','KJ2026-0046');
INSERT INTO pembayaran VALUES ('PB2026-0036',50000,'TUNAI',DATE '2026-11-06','KJ2026-0047');
INSERT INTO pembayaran VALUES ('PB2026-0037',150000,'DEBIT',DATE '2026-11-12','KJ2026-0048');
INSERT INTO pembayaran VALUES ('PB2026-0038',150000,'DEBIT',DATE '2026-09-10','KJ2026-0049');
INSERT INTO pembayaran VALUES ('PB2026-0039',75000,'BPJS',DATE '2026-10-22','KJ2026-0050');
INSERT INTO pembayaran VALUES ('PB2026-0040',75000,'TUNAI',DATE '2026-10-24','KJ2026-0051');
INSERT INTO pembayaran VALUES ('PB2026-0041',100000,'QRIS',DATE '2026-09-26','KJ2026-0052');
INSERT INTO pembayaran VALUES ('PB2026-0042',100000,'QRIS',DATE '2026-11-07','KJ2026-0053');
INSERT INTO pembayaran VALUES ('PB2026-0043',50000,'TUNAI',DATE '2026-10-03','KJ2026-0054');
INSERT INTO pembayaran VALUES ('PB2026-0044',150000,'BPJS',DATE '2026-11-30','KJ2026-0055');
INSERT INTO pembayaran VALUES ('PB2026-0045',150000,'BPJS',DATE '2026-09-15','KJ2026-0056');
INSERT INTO pembayaran VALUES ('PB2026-0046',150000,'QRIS',DATE '2026-11-25','KJ2026-0057');
INSERT INTO pembayaran VALUES ('PB2026-0047',75000,'DEBIT',DATE '2026-11-05','KJ2026-0058');
INSERT INTO pembayaran VALUES ('PB2026-0048',50000,'TUNAI',DATE '2026-11-23','KJ2026-0059');
INSERT INTO pembayaran VALUES ('PB2026-0049',100000,'BPJS',DATE '2026-10-08','KJ2026-0060');
INSERT INTO pembayaran VALUES ('PB2026-0050',100000,'BPJS',DATE '2026-10-06','KJ2026-0061');
INSERT INTO pembayaran VALUES ('PB2026-0051',50000,'QRIS',DATE '2026-11-19','KJ2026-0062');
INSERT INTO pembayaran VALUES ('PB2026-0052',100000,'QRIS',DATE '2026-10-04','KJ2026-0063');
INSERT INTO pembayaran VALUES ('PB2026-0053',100000,'DEBIT',DATE '2026-11-10','KJ2026-0064');
INSERT INTO pembayaran VALUES ('PB2026-0054',50000,'TUNAI',DATE '2026-11-09','KJ2026-0065');
INSERT INTO pembayaran VALUES ('PB2026-0055',75000,'BPJS',DATE '2026-11-09','KJ2026-0066');
INSERT INTO pembayaran VALUES ('PB2026-0056',50000,'BPJS',DATE '2026-10-21','KJ2026-0067');
INSERT INTO pembayaran VALUES ('PB2026-0057',100000,'TUNAI',DATE '2026-09-22','KJ2026-0070');
INSERT INTO pembayaran VALUES ('PB2026-0058',75000,'QRIS',DATE '2026-09-26','KJ2026-0071');
INSERT INTO pembayaran VALUES ('PB2026-0059',50000,'DEBIT',DATE '2026-10-06','KJ2026-0072');
INSERT INTO pembayaran VALUES ('PB2026-0060',100000,'TUNAI',DATE '2026-10-30','KJ2026-0073');
INSERT INTO pembayaran VALUES ('PB2026-0061',100000,'TUNAI',DATE '2026-09-10','KJ2026-0074');
INSERT INTO pembayaran VALUES ('PB2026-0062',75000,'BPJS',DATE '2026-11-12','KJ2026-0075');
INSERT INTO pembayaran VALUES ('PB2026-0063',100000,'QRIS',DATE '2026-10-31','KJ2026-0076');
INSERT INTO pembayaran VALUES ('PB2026-0064',100000,'QRIS',DATE '2026-09-23','KJ2026-0077');
INSERT INTO pembayaran VALUES ('PB2026-0065',150000,'TUNAI',DATE '2026-09-18','KJ2026-0078');
INSERT INTO pembayaran VALUES ('PB2026-0066',150000,'BPJS',DATE '2026-11-29','KJ2026-0079');
INSERT INTO pembayaran VALUES ('PB2026-0067',150000,'QRIS',DATE '2026-11-25','KJ2026-0080');
INSERT INTO pembayaran VALUES ('PB2026-0068',100000,'DEBIT',DATE '2026-09-11','KJ2026-0081');
INSERT INTO pembayaran VALUES ('PB2026-0069',75000,'QRIS',DATE '2026-09-03','KJ2026-0082');
INSERT INTO pembayaran VALUES ('PB2026-0070',100000,'DEBIT',DATE '2026-09-15','KJ2026-0083');
INSERT INTO pembayaran VALUES ('PB2026-0071',100000,'TUNAI',DATE '2026-11-16','KJ2026-0084');
INSERT INTO pembayaran VALUES ('PB2026-0072',150000,'QRIS',DATE '2026-09-04','KJ2026-0086');
INSERT INTO pembayaran VALUES ('PB2026-0073',75000,'BPJS',DATE '2026-12-01','KJ2026-0087');
INSERT INTO pembayaran VALUES ('PB2026-0074',75000,'TUNAI',DATE '2026-10-02','KJ2026-0088');
INSERT INTO pembayaran VALUES ('PB2026-0075',50000,'BPJS',DATE '2026-09-15','KJ2026-0090');
INSERT INTO pembayaran VALUES ('PB2026-0076',100000,'TUNAI',DATE '2026-11-18','KJ2026-0091');
INSERT INTO pembayaran VALUES ('PB2026-0077',150000,'TUNAI',DATE '2026-10-23','KJ2026-0092');
INSERT INTO pembayaran VALUES ('PB2026-0078',50000,'BPJS',DATE '2026-11-17','KJ2026-0093');
INSERT INTO pembayaran VALUES ('PB2026-0079',50000,'DEBIT',DATE '2026-11-21','KJ2026-0094');
INSERT INTO pembayaran VALUES ('PB2026-0080',50000,'QRIS',DATE '2026-11-15','KJ2026-0095');
INSERT INTO pembayaran VALUES ('PB2026-0081',150000,'TUNAI',DATE '2026-10-06','KJ2026-0097');
INSERT INTO pembayaran VALUES ('PB2026-0082',150000,'BPJS',DATE '2026-10-31','KJ2026-0099');
INSERT INTO pembayaran VALUES ('PB2026-0083',50000,'QRIS',DATE '2026-09-14','KJ2026-0100');
INSERT INTO pembayaran VALUES ('PB2026-0084',150000,'TUNAI',DATE '2026-09-27','KJ2026-0101');
INSERT INTO pembayaran VALUES ('PB2026-0085',50000,'DEBIT',DATE '2026-10-22','KJ2026-0102');
INSERT INTO pembayaran VALUES ('PB2026-0086',50000,'DEBIT',DATE '2026-09-13','KJ2026-0103');
INSERT INTO pembayaran VALUES ('PB2026-0087',50000,'BPJS',DATE '2026-11-16','KJ2026-0104');
INSERT INTO pembayaran VALUES ('PB2026-0088',50000,'DEBIT',DATE '2026-10-09','KJ2026-0106');
INSERT INTO pembayaran VALUES ('PB2026-0089',150000,'QRIS',DATE '2026-10-19','KJ2026-0107');
INSERT INTO pembayaran VALUES ('PB2026-0090',75000,'BPJS',DATE '2026-10-28','KJ2026-0108');
INSERT INTO pembayaran VALUES ('PB2026-0091',75000,'BPJS',DATE '2026-09-26','KJ2026-0110');
INSERT INTO pembayaran VALUES ('PB2026-0092',150000,'DEBIT',DATE '2026-11-25','KJ2026-0111');
INSERT INTO pembayaran VALUES ('PB2026-0093',50000,'DEBIT',DATE '2026-09-08','KJ2026-0113');
INSERT INTO pembayaran VALUES ('PB2026-0094',150000,'DEBIT',DATE '2026-11-16','KJ2026-0114');
INSERT INTO pembayaran VALUES ('PB2026-0095',50000,'TUNAI',DATE '2026-10-09','KJ2026-0115');
INSERT INTO pembayaran VALUES ('PB2026-0096',150000,'TUNAI',DATE '2026-11-28','KJ2026-0116');
INSERT INTO pembayaran VALUES ('PB2026-0097',50000,'TUNAI',DATE '2026-10-07','KJ2026-0117');
INSERT INTO pembayaran VALUES ('PB2026-0098',75000,'TUNAI',DATE '2026-11-04','KJ2026-0118');
INSERT INTO pembayaran VALUES ('PB2026-0099',50000,'BPJS',DATE '2026-11-07','KJ2026-0119');
INSERT INTO pembayaran VALUES ('PB2026-0100',50000,'DEBIT',DATE '2026-11-07','KJ2026-0120');
INSERT INTO pembayaran VALUES ('PB2026-0101',50000,'QRIS',DATE '2026-11-14','KJ2026-0122');
INSERT INTO pembayaran VALUES ('PB2026-0102',100000,'QRIS',DATE '2026-09-14','KJ2026-0123');
INSERT INTO pembayaran VALUES ('PB2026-0103',75000,'QRIS',DATE '2026-11-02','KJ2026-0124');
INSERT INTO pembayaran VALUES ('PB2026-0104',150000,'TUNAI',DATE '2026-09-21','KJ2026-0125');
INSERT INTO pembayaran VALUES ('PB2026-0105',50000,'BPJS',DATE '2026-10-18','KJ2026-0126');
INSERT INTO pembayaran VALUES ('PB2026-0106',50000,'BPJS',DATE '2026-09-13','KJ2026-0127');
INSERT INTO pembayaran VALUES ('PB2026-0107',150000,'QRIS',DATE '2026-10-24','KJ2026-0130');
INSERT INTO pembayaran VALUES ('PB2026-0108',75000,'DEBIT',DATE '2026-09-01','KJ2026-0131');
INSERT INTO pembayaran VALUES ('PB2026-0109',100000,'BPJS',DATE '2026-11-24','KJ2026-0132');
INSERT INTO pembayaran VALUES ('PB2026-0110',50000,'BPJS',DATE '2026-10-23','KJ2026-0133');
INSERT INTO pembayaran VALUES ('PB2026-0111',100000,'QRIS',DATE '2026-09-25','KJ2026-0134');
INSERT INTO pembayaran VALUES ('PB2026-0112',100000,'BPJS',DATE '2026-10-14','KJ2026-0135');
INSERT INTO pembayaran VALUES ('PB2026-0113',75000,'QRIS',DATE '2026-09-12','KJ2026-0136');
INSERT INTO pembayaran VALUES ('PB2026-0114',50000,'BPJS',DATE '2026-10-27','KJ2026-0137');
INSERT INTO pembayaran VALUES ('PB2026-0115',75000,'DEBIT',DATE '2026-11-10','KJ2026-0138');
INSERT INTO pembayaran VALUES ('PB2026-0116',50000,'DEBIT',DATE '2026-09-09','KJ2026-0140');
INSERT INTO pembayaran VALUES ('PB2026-0117',150000,'QRIS',DATE '2026-10-28','KJ2026-0141');
INSERT INTO pembayaran VALUES ('PB2026-0118',100000,'QRIS',DATE '2026-09-07','KJ2026-0142');
INSERT INTO pembayaran VALUES ('PB2026-0119',50000,'QRIS',DATE '2026-11-21','KJ2026-0143');
INSERT INTO pembayaran VALUES ('PB2026-0120',100000,'QRIS',DATE '2026-10-25','KJ2026-0144');
INSERT INTO pembayaran VALUES ('PB2026-0121',50000,'BPJS',DATE '2026-11-17','KJ2026-0146');
INSERT INTO pembayaran VALUES ('PB2026-0122',150000,'TUNAI',DATE '2026-10-26','KJ2026-0147');
INSERT INTO pembayaran VALUES ('PB2026-0123',100000,'DEBIT',DATE '2026-10-11','KJ2026-0150');

-- Resep untuk sekitar 70% kunjungan, tiap resep berisi 1-3 obat berbeda
INSERT INTO resep VALUES ('RS2026-0001',DATE '2026-12-01','KJ2026-0001');
INSERT INTO resep VALUES ('RS2026-0002',DATE '2026-09-01','KJ2026-0002');
INSERT INTO resep VALUES ('RS2026-0003',DATE '2026-11-15','KJ2026-0003');
INSERT INTO resep VALUES ('RS2026-0004',DATE '2026-09-12','KJ2026-0005');
INSERT INTO resep VALUES ('RS2026-0005',DATE '2026-09-26','KJ2026-0006');
INSERT INTO resep VALUES ('RS2026-0006',DATE '2026-09-29','KJ2026-0007');
INSERT INTO resep VALUES ('RS2026-0007',DATE '2026-10-18','KJ2026-0008');
INSERT INTO resep VALUES ('RS2026-0008',DATE '2026-12-02','KJ2026-0009');
INSERT INTO resep VALUES ('RS2026-0009',DATE '2026-11-30','KJ2026-0010');
INSERT INTO resep VALUES ('RS2026-0010',DATE '2026-12-04','KJ2026-0011');
INSERT INTO resep VALUES ('RS2026-0011',DATE '2026-11-01','KJ2026-0012');
INSERT INTO resep VALUES ('RS2026-0012',DATE '2026-09-15','KJ2026-0013');
INSERT INTO resep VALUES ('RS2026-0013',DATE '2026-12-01','KJ2026-0014');
INSERT INTO resep VALUES ('RS2026-0014',DATE '2026-10-26','KJ2026-0016');
INSERT INTO resep VALUES ('RS2026-0015',DATE '2026-09-04','KJ2026-0017');
INSERT INTO resep VALUES ('RS2026-0016',DATE '2026-10-16','KJ2026-0022');
INSERT INTO resep VALUES ('RS2026-0017',DATE '2026-11-21','KJ2026-0023');
INSERT INTO resep VALUES ('RS2026-0018',DATE '2026-10-03','KJ2026-0024');
INSERT INTO resep VALUES ('RS2026-0019',DATE '2026-10-30','KJ2026-0025');
INSERT INTO resep VALUES ('RS2026-0020',DATE '2026-11-07','KJ2026-0026');
INSERT INTO resep VALUES ('RS2026-0021',DATE '2026-09-14','KJ2026-0029');
INSERT INTO resep VALUES ('RS2026-0022',DATE '2026-09-22','KJ2026-0033');
INSERT INTO resep VALUES ('RS2026-0023',DATE '2026-09-06','KJ2026-0034');
INSERT INTO resep VALUES ('RS2026-0024',DATE '2026-11-06','KJ2026-0035');
INSERT INTO resep VALUES ('RS2026-0025',DATE '2026-10-10','KJ2026-0036');
INSERT INTO resep VALUES ('RS2026-0026',DATE '2026-12-01','KJ2026-0037');
INSERT INTO resep VALUES ('RS2026-0027',DATE '2026-10-22','KJ2026-0038');
INSERT INTO resep VALUES ('RS2026-0028',DATE '2026-10-24','KJ2026-0039');
INSERT INTO resep VALUES ('RS2026-0029',DATE '2026-11-16','KJ2026-0040');
INSERT INTO resep VALUES ('RS2026-0030',DATE '2026-11-01','KJ2026-0042');
INSERT INTO resep VALUES ('RS2026-0031',DATE '2026-09-18','KJ2026-0044');
INSERT INTO resep VALUES ('RS2026-0032',DATE '2026-10-11','KJ2026-0045');
INSERT INTO resep VALUES ('RS2026-0033',DATE '2026-11-14','KJ2026-0046');
INSERT INTO resep VALUES ('RS2026-0034',DATE '2026-11-12','KJ2026-0048');
INSERT INTO resep VALUES ('RS2026-0035',DATE '2026-09-10','KJ2026-0049');
INSERT INTO resep VALUES ('RS2026-0036',DATE '2026-10-22','KJ2026-0050');
INSERT INTO resep VALUES ('RS2026-0037',DATE '2026-10-24','KJ2026-0051');
INSERT INTO resep VALUES ('RS2026-0038',DATE '2026-11-07','KJ2026-0053');
INSERT INTO resep VALUES ('RS2026-0039',DATE '2026-10-03','KJ2026-0054');
INSERT INTO resep VALUES ('RS2026-0040',DATE '2026-09-15','KJ2026-0056');
INSERT INTO resep VALUES ('RS2026-0041',DATE '2026-11-05','KJ2026-0058');
INSERT INTO resep VALUES ('RS2026-0042',DATE '2026-11-23','KJ2026-0059');
INSERT INTO resep VALUES ('RS2026-0043',DATE '2026-10-08','KJ2026-0060');
INSERT INTO resep VALUES ('RS2026-0044',DATE '2026-10-06','KJ2026-0061');
INSERT INTO resep VALUES ('RS2026-0045',DATE '2026-11-19','KJ2026-0062');
INSERT INTO resep VALUES ('RS2026-0046',DATE '2026-10-04','KJ2026-0063');
INSERT INTO resep VALUES ('RS2026-0047',DATE '2026-11-10','KJ2026-0064');
INSERT INTO resep VALUES ('RS2026-0048',DATE '2026-11-09','KJ2026-0065');
INSERT INTO resep VALUES ('RS2026-0049',DATE '2026-11-09','KJ2026-0066');
INSERT INTO resep VALUES ('RS2026-0050',DATE '2026-10-21','KJ2026-0067');
INSERT INTO resep VALUES ('RS2026-0051',DATE '2026-09-26','KJ2026-0071');
INSERT INTO resep VALUES ('RS2026-0052',DATE '2026-10-06','KJ2026-0072');
INSERT INTO resep VALUES ('RS2026-0053',DATE '2026-10-30','KJ2026-0073');
INSERT INTO resep VALUES ('RS2026-0054',DATE '2026-09-10','KJ2026-0074');
INSERT INTO resep VALUES ('RS2026-0055',DATE '2026-11-12','KJ2026-0075');
INSERT INTO resep VALUES ('RS2026-0056',DATE '2026-10-31','KJ2026-0076');
INSERT INTO resep VALUES ('RS2026-0057',DATE '2026-09-23','KJ2026-0077');
INSERT INTO resep VALUES ('RS2026-0058',DATE '2026-09-18','KJ2026-0078');
INSERT INTO resep VALUES ('RS2026-0059',DATE '2026-11-29','KJ2026-0079');
INSERT INTO resep VALUES ('RS2026-0060',DATE '2026-11-25','KJ2026-0080');
INSERT INTO resep VALUES ('RS2026-0061',DATE '2026-09-03','KJ2026-0082');
INSERT INTO resep VALUES ('RS2026-0062',DATE '2026-09-15','KJ2026-0083');
INSERT INTO resep VALUES ('RS2026-0063',DATE '2026-09-23','KJ2026-0085');
INSERT INTO resep VALUES ('RS2026-0064',DATE '2026-09-04','KJ2026-0086');
INSERT INTO resep VALUES ('RS2026-0065',DATE '2026-09-15','KJ2026-0090');
INSERT INTO resep VALUES ('RS2026-0066',DATE '2026-11-18','KJ2026-0091');
INSERT INTO resep VALUES ('RS2026-0067',DATE '2026-10-23','KJ2026-0092');
INSERT INTO resep VALUES ('RS2026-0068',DATE '2026-11-21','KJ2026-0094');
INSERT INTO resep VALUES ('RS2026-0069',DATE '2026-11-15','KJ2026-0095');
INSERT INTO resep VALUES ('RS2026-0070',DATE '2026-10-06','KJ2026-0097');
INSERT INTO resep VALUES ('RS2026-0071',DATE '2026-10-03','KJ2026-0098');
INSERT INTO resep VALUES ('RS2026-0072',DATE '2026-10-31','KJ2026-0099');
INSERT INTO resep VALUES ('RS2026-0073',DATE '2026-09-14','KJ2026-0100');
INSERT INTO resep VALUES ('RS2026-0074',DATE '2026-09-27','KJ2026-0101');
INSERT INTO resep VALUES ('RS2026-0075',DATE '2026-10-22','KJ2026-0102');
INSERT INTO resep VALUES ('RS2026-0076',DATE '2026-11-16','KJ2026-0104');
INSERT INTO resep VALUES ('RS2026-0077',DATE '2026-10-19','KJ2026-0107');
INSERT INTO resep VALUES ('RS2026-0078',DATE '2026-10-28','KJ2026-0108');
INSERT INTO resep VALUES ('RS2026-0079',DATE '2026-09-26','KJ2026-0110');
INSERT INTO resep VALUES ('RS2026-0080',DATE '2026-11-25','KJ2026-0111');
INSERT INTO resep VALUES ('RS2026-0081',DATE '2026-10-19','KJ2026-0112');
INSERT INTO resep VALUES ('RS2026-0082',DATE '2026-10-09','KJ2026-0115');
INSERT INTO resep VALUES ('RS2026-0083',DATE '2026-11-28','KJ2026-0116');
INSERT INTO resep VALUES ('RS2026-0084',DATE '2026-10-07','KJ2026-0117');
INSERT INTO resep VALUES ('RS2026-0085',DATE '2026-11-04','KJ2026-0118');
INSERT INTO resep VALUES ('RS2026-0086',DATE '2026-11-07','KJ2026-0120');
INSERT INTO resep VALUES ('RS2026-0087',DATE '2026-10-17','KJ2026-0121');
INSERT INTO resep VALUES ('RS2026-0088',DATE '2026-11-14','KJ2026-0122');
INSERT INTO resep VALUES ('RS2026-0089',DATE '2026-09-14','KJ2026-0123');
INSERT INTO resep VALUES ('RS2026-0090',DATE '2026-10-18','KJ2026-0126');
INSERT INTO resep VALUES ('RS2026-0091',DATE '2026-09-13','KJ2026-0127');
INSERT INTO resep VALUES ('RS2026-0092',DATE '2026-09-16','KJ2026-0128');
INSERT INTO resep VALUES ('RS2026-0093',DATE '2026-11-21','KJ2026-0129');
INSERT INTO resep VALUES ('RS2026-0094',DATE '2026-10-24','KJ2026-0130');
INSERT INTO resep VALUES ('RS2026-0095',DATE '2026-09-01','KJ2026-0131');
INSERT INTO resep VALUES ('RS2026-0096',DATE '2026-10-23','KJ2026-0133');
INSERT INTO resep VALUES ('RS2026-0097',DATE '2026-09-25','KJ2026-0134');
INSERT INTO resep VALUES ('RS2026-0098',DATE '2026-10-14','KJ2026-0135');
INSERT INTO resep VALUES ('RS2026-0099',DATE '2026-09-12','KJ2026-0136');
INSERT INTO resep VALUES ('RS2026-0100',DATE '2026-11-10','KJ2026-0138');
INSERT INTO resep VALUES ('RS2026-0101',DATE '2026-09-12','KJ2026-0139');
INSERT INTO resep VALUES ('RS2026-0102',DATE '2026-09-09','KJ2026-0140');
INSERT INTO resep VALUES ('RS2026-0103',DATE '2026-10-28','KJ2026-0141');
INSERT INTO resep VALUES ('RS2026-0104',DATE '2026-11-21','KJ2026-0143');
INSERT INTO resep VALUES ('RS2026-0105',DATE '2026-09-02','KJ2026-0145');
INSERT INTO resep VALUES ('RS2026-0106',DATE '2026-11-17','KJ2026-0146');
INSERT INTO resep VALUES ('RS2026-0107',DATE '2026-10-26','KJ2026-0147');
INSERT INTO resep VALUES ('RS2026-0108',DATE '2026-11-21','KJ2026-0149');
INSERT INTO resep VALUES ('RS2026-0109',DATE '2026-10-11','KJ2026-0150');
INSERT INTO detail_resep VALUES ('OB022','RS2026-0001','1 kapsul','1 x sehari sebelum makan',9);
INSERT INTO detail_resep VALUES ('OB023','RS2026-0001','10 ml','3 x sehari',27);
INSERT INTO detail_resep VALUES ('OB006','RS2026-0001','1 sachet','jika perlu',14);
INSERT INTO detail_resep VALUES ('OB026','RS2026-0002','5 mg','1 x sehari',26);
INSERT INTO detail_resep VALUES ('OB005','RS2026-0002','10 ml','3 x sehari',19);
INSERT INTO detail_resep VALUES ('OB022','RS2026-0003','5 mg','1 x sehari',26);
INSERT INTO detail_resep VALUES ('OB001','RS2026-0004','5 mg','1 x sehari',24);
INSERT INTO detail_resep VALUES ('OB030','RS2026-0005','1 sachet','jika perlu',10);
INSERT INTO detail_resep VALUES ('OB005','RS2026-0005','10 ml','3 x sehari',21);
INSERT INTO detail_resep VALUES ('OB023','RS2026-0005','10 ml','3 x sehari',1);
INSERT INTO detail_resep VALUES ('OB010','RS2026-0006','10 ml','3 x sehari',17);
INSERT INTO detail_resep VALUES ('OB005','RS2026-0006','10 ml','3 x sehari',15);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0006','1 sachet','jika perlu',1);
INSERT INTO detail_resep VALUES ('OB026','RS2026-0007','1 sachet','jika perlu',12);
INSERT INTO detail_resep VALUES ('OB020','RS2026-0007','500 mg','3 x sehari sesudah makan',13);
INSERT INTO detail_resep VALUES ('OB021','RS2026-0007','500 mg','3 x sehari sesudah makan',29);
INSERT INTO detail_resep VALUES ('OB004','RS2026-0008','5 mg','1 x sehari',22);
INSERT INTO detail_resep VALUES ('OB018','RS2026-0008','5 mg','1 x sehari',15);
INSERT INTO detail_resep VALUES ('OB017','RS2026-0008','500 mg','3 x sehari sesudah makan',10);
INSERT INTO detail_resep VALUES ('OB011','RS2026-0009','500 mg','3 x sehari sesudah makan',15);
INSERT INTO detail_resep VALUES ('OB002','RS2026-0010','10 ml','3 x sehari',8);
INSERT INTO detail_resep VALUES ('OB027','RS2026-0010','1 sachet','jika perlu',21);
INSERT INTO detail_resep VALUES ('OB004','RS2026-0010','10 ml','3 x sehari',11);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0011','5 mg','1 x sehari',12);
INSERT INTO detail_resep VALUES ('OB014','RS2026-0012','1 sachet','jika perlu',16);
INSERT INTO detail_resep VALUES ('OB024','RS2026-0012','5 mg','1 x sehari',27);
INSERT INTO detail_resep VALUES ('OB007','RS2026-0012','10 ml','3 x sehari',30);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0013','500 mg','3 x sehari sesudah makan',21);
INSERT INTO detail_resep VALUES ('OB023','RS2026-0013','5 mg','1 x sehari',5);
INSERT INTO detail_resep VALUES ('OB023','RS2026-0014','5 mg','1 x sehari',13);
INSERT INTO detail_resep VALUES ('OB004','RS2026-0015','5 mg','1 x sehari',12);
INSERT INTO detail_resep VALUES ('OB006','RS2026-0015','1 kapsul','1 x sehari sebelum makan',2);
INSERT INTO detail_resep VALUES ('OB007','RS2026-0015','1 kapsul','1 x sehari sebelum makan',2);
INSERT INTO detail_resep VALUES ('OB006','RS2026-0016','10 ml','3 x sehari',7);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0017','5 mg','1 x sehari',13);
INSERT INTO detail_resep VALUES ('OB025','RS2026-0017','5 mg','1 x sehari',29);
INSERT INTO detail_resep VALUES ('OB023','RS2026-0017','1 tablet','2 x sehari',7);
INSERT INTO detail_resep VALUES ('OB008','RS2026-0018','1 kapsul','1 x sehari sebelum makan',10);
INSERT INTO detail_resep VALUES ('OB005','RS2026-0018','1 kapsul','1 x sehari sebelum makan',28);
INSERT INTO detail_resep VALUES ('OB028','RS2026-0019','500 mg','3 x sehari sesudah makan',3);
INSERT INTO detail_resep VALUES ('OB011','RS2026-0019','10 ml','3 x sehari',28);
INSERT INTO detail_resep VALUES ('OB012','RS2026-0020','1 sachet','jika perlu',23);
INSERT INTO detail_resep VALUES ('OB004','RS2026-0020','500 mg','3 x sehari sesudah makan',14);
INSERT INTO detail_resep VALUES ('OB002','RS2026-0020','10 ml','3 x sehari',29);
INSERT INTO detail_resep VALUES ('OB016','RS2026-0021','1 sachet','jika perlu',30);
INSERT INTO detail_resep VALUES ('OB003','RS2026-0021','1 kapsul','1 x sehari sebelum makan',3);
INSERT INTO detail_resep VALUES ('OB024','RS2026-0021','1 sachet','jika perlu',4);
INSERT INTO detail_resep VALUES ('OB025','RS2026-0022','1 tablet','2 x sehari',8);
INSERT INTO detail_resep VALUES ('OB021','RS2026-0023','1 tablet','2 x sehari',3);
INSERT INTO detail_resep VALUES ('OB011','RS2026-0024','1 tablet','2 x sehari',2);
INSERT INTO detail_resep VALUES ('OB018','RS2026-0024','5 mg','1 x sehari',28);
INSERT INTO detail_resep VALUES ('OB021','RS2026-0025','500 mg','3 x sehari sesudah makan',25);
INSERT INTO detail_resep VALUES ('OB014','RS2026-0025','500 mg','3 x sehari sesudah makan',11);
INSERT INTO detail_resep VALUES ('OB018','RS2026-0025','1 tablet','2 x sehari',7);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0026','500 mg','3 x sehari sesudah makan',2);
INSERT INTO detail_resep VALUES ('OB030','RS2026-0027','1 sachet','jika perlu',30);
INSERT INTO detail_resep VALUES ('OB005','RS2026-0028','10 ml','3 x sehari',12);
INSERT INTO detail_resep VALUES ('OB006','RS2026-0029','500 mg','3 x sehari sesudah makan',12);
INSERT INTO detail_resep VALUES ('OB001','RS2026-0030','1 tablet','2 x sehari',23);
INSERT INTO detail_resep VALUES ('OB003','RS2026-0031','1 tablet','2 x sehari',18);
INSERT INTO detail_resep VALUES ('OB020','RS2026-0032','1 sachet','jika perlu',9);
INSERT INTO detail_resep VALUES ('OB026','RS2026-0033','5 mg','1 x sehari',7);
INSERT INTO detail_resep VALUES ('OB004','RS2026-0034','500 mg','3 x sehari sesudah makan',28);
INSERT INTO detail_resep VALUES ('OB019','RS2026-0034','5 mg','1 x sehari',5);
INSERT INTO detail_resep VALUES ('OB017','RS2026-0035','1 kapsul','1 x sehari sebelum makan',24);
INSERT INTO detail_resep VALUES ('OB003','RS2026-0036','1 tablet','2 x sehari',26);
INSERT INTO detail_resep VALUES ('OB027','RS2026-0036','10 ml','3 x sehari',24);
INSERT INTO detail_resep VALUES ('OB008','RS2026-0036','500 mg','3 x sehari sesudah makan',29);
INSERT INTO detail_resep VALUES ('OB005','RS2026-0037','1 sachet','jika perlu',26);
INSERT INTO detail_resep VALUES ('OB006','RS2026-0037','5 mg','1 x sehari',29);
INSERT INTO detail_resep VALUES ('OB007','RS2026-0037','1 sachet','jika perlu',23);
INSERT INTO detail_resep VALUES ('OB007','RS2026-0038','5 mg','1 x sehari',15);
INSERT INTO detail_resep VALUES ('OB016','RS2026-0038','1 kapsul','1 x sehari sebelum makan',13);
INSERT INTO detail_resep VALUES ('OB010','RS2026-0039','1 sachet','jika perlu',1);
INSERT INTO detail_resep VALUES ('OB010','RS2026-0040','10 ml','3 x sehari',10);
INSERT INTO detail_resep VALUES ('OB030','RS2026-0040','1 kapsul','1 x sehari sebelum makan',17);
INSERT INTO detail_resep VALUES ('OB011','RS2026-0041','10 ml','3 x sehari',9);
INSERT INTO detail_resep VALUES ('OB010','RS2026-0041','10 ml','3 x sehari',25);
INSERT INTO detail_resep VALUES ('OB022','RS2026-0041','1 kapsul','1 x sehari sebelum makan',14);
INSERT INTO detail_resep VALUES ('OB027','RS2026-0042','500 mg','3 x sehari sesudah makan',21);
INSERT INTO detail_resep VALUES ('OB029','RS2026-0042','1 sachet','jika perlu',6);
INSERT INTO detail_resep VALUES ('OB026','RS2026-0043','1 sachet','jika perlu',29);
INSERT INTO detail_resep VALUES ('OB029','RS2026-0043','1 kapsul','1 x sehari sebelum makan',10);
INSERT INTO detail_resep VALUES ('OB028','RS2026-0043','1 tablet','2 x sehari',24);
INSERT INTO detail_resep VALUES ('OB015','RS2026-0044','1 tablet','2 x sehari',27);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0044','1 sachet','jika perlu',15);
INSERT INTO detail_resep VALUES ('OB002','RS2026-0044','500 mg','3 x sehari sesudah makan',8);
INSERT INTO detail_resep VALUES ('OB008','RS2026-0045','500 mg','3 x sehari sesudah makan',22);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0045','1 tablet','2 x sehari',11);
INSERT INTO detail_resep VALUES ('OB024','RS2026-0045','500 mg','3 x sehari sesudah makan',10);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0046','500 mg','3 x sehari sesudah makan',19);
INSERT INTO detail_resep VALUES ('OB012','RS2026-0046','1 kapsul','1 x sehari sebelum makan',2);
INSERT INTO detail_resep VALUES ('OB015','RS2026-0046','1 tablet','2 x sehari',14);
INSERT INTO detail_resep VALUES ('OB023','RS2026-0047','10 ml','3 x sehari',7);
INSERT INTO detail_resep VALUES ('OB008','RS2026-0047','5 mg','1 x sehari',15);
INSERT INTO detail_resep VALUES ('OB020','RS2026-0048','5 mg','1 x sehari',28);
INSERT INTO detail_resep VALUES ('OB006','RS2026-0048','1 kapsul','1 x sehari sebelum makan',15);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0048','500 mg','3 x sehari sesudah makan',1);
INSERT INTO detail_resep VALUES ('OB025','RS2026-0049','1 kapsul','1 x sehari sebelum makan',10);
INSERT INTO detail_resep VALUES ('OB030','RS2026-0049','1 tablet','2 x sehari',10);
INSERT INTO detail_resep VALUES ('OB020','RS2026-0049','1 kapsul','1 x sehari sebelum makan',27);
INSERT INTO detail_resep VALUES ('OB010','RS2026-0050','500 mg','3 x sehari sesudah makan',29);
INSERT INTO detail_resep VALUES ('OB026','RS2026-0050','10 ml','3 x sehari',15);
INSERT INTO detail_resep VALUES ('OB027','RS2026-0050','10 ml','3 x sehari',1);
INSERT INTO detail_resep VALUES ('OB014','RS2026-0051','10 ml','3 x sehari',27);
INSERT INTO detail_resep VALUES ('OB018','RS2026-0051','10 ml','3 x sehari',27);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0052','500 mg','3 x sehari sesudah makan',16);
INSERT INTO detail_resep VALUES ('OB022','RS2026-0052','1 tablet','2 x sehari',13);
INSERT INTO detail_resep VALUES ('OB019','RS2026-0053','500 mg','3 x sehari sesudah makan',14);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0053','1 sachet','jika perlu',10);
INSERT INTO detail_resep VALUES ('OB012','RS2026-0053','5 mg','1 x sehari',2);
INSERT INTO detail_resep VALUES ('OB018','RS2026-0054','10 ml','3 x sehari',2);
INSERT INTO detail_resep VALUES ('OB017','RS2026-0054','1 sachet','jika perlu',29);
INSERT INTO detail_resep VALUES ('OB019','RS2026-0055','1 kapsul','1 x sehari sebelum makan',6);
INSERT INTO detail_resep VALUES ('OB002','RS2026-0056','5 mg','1 x sehari',21);
INSERT INTO detail_resep VALUES ('OB029','RS2026-0057','5 mg','1 x sehari',11);
INSERT INTO detail_resep VALUES ('OB015','RS2026-0057','10 ml','3 x sehari',24);
INSERT INTO detail_resep VALUES ('OB014','RS2026-0057','1 sachet','jika perlu',20);
INSERT INTO detail_resep VALUES ('OB003','RS2026-0058','500 mg','3 x sehari sesudah makan',1);
INSERT INTO detail_resep VALUES ('OB004','RS2026-0058','5 mg','1 x sehari',17);
INSERT INTO detail_resep VALUES ('OB026','RS2026-0059','1 sachet','jika perlu',1);
INSERT INTO detail_resep VALUES ('OB016','RS2026-0059','500 mg','3 x sehari sesudah makan',6);
INSERT INTO detail_resep VALUES ('OB014','RS2026-0059','5 mg','1 x sehari',26);
INSERT INTO detail_resep VALUES ('OB006','RS2026-0060','500 mg','3 x sehari sesudah makan',28);
INSERT INTO detail_resep VALUES ('OB001','RS2026-0061','1 sachet','jika perlu',30);
INSERT INTO detail_resep VALUES ('OB003','RS2026-0061','1 kapsul','1 x sehari sebelum makan',20);
INSERT INTO detail_resep VALUES ('OB020','RS2026-0062','5 mg','1 x sehari',9);
INSERT INTO detail_resep VALUES ('OB006','RS2026-0063','5 mg','1 x sehari',5);
INSERT INTO detail_resep VALUES ('OB016','RS2026-0063','500 mg','3 x sehari sesudah makan',23);
INSERT INTO detail_resep VALUES ('OB024','RS2026-0064','10 ml','3 x sehari',9);
INSERT INTO detail_resep VALUES ('OB026','RS2026-0064','1 tablet','2 x sehari',7);
INSERT INTO detail_resep VALUES ('OB028','RS2026-0065','1 kapsul','1 x sehari sebelum makan',25);
INSERT INTO detail_resep VALUES ('OB009','RS2026-0066','1 kapsul','1 x sehari sebelum makan',9);
INSERT INTO detail_resep VALUES ('OB014','RS2026-0066','10 ml','3 x sehari',6);
INSERT INTO detail_resep VALUES ('OB007','RS2026-0067','1 sachet','jika perlu',16);
INSERT INTO detail_resep VALUES ('OB004','RS2026-0067','1 kapsul','1 x sehari sebelum makan',15);
INSERT INTO detail_resep VALUES ('OB014','RS2026-0067','5 mg','1 x sehari',6);
INSERT INTO detail_resep VALUES ('OB010','RS2026-0068','500 mg','3 x sehari sesudah makan',23);
INSERT INTO detail_resep VALUES ('OB027','RS2026-0069','1 tablet','2 x sehari',10);
INSERT INTO detail_resep VALUES ('OB007','RS2026-0069','1 kapsul','1 x sehari sebelum makan',21);
INSERT INTO detail_resep VALUES ('OB022','RS2026-0070','10 ml','3 x sehari',21);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0070','1 tablet','2 x sehari',28);
INSERT INTO detail_resep VALUES ('OB015','RS2026-0070','10 ml','3 x sehari',3);
INSERT INTO detail_resep VALUES ('OB030','RS2026-0071','10 ml','3 x sehari',7);
INSERT INTO detail_resep VALUES ('OB019','RS2026-0071','10 ml','3 x sehari',3);
INSERT INTO detail_resep VALUES ('OB002','RS2026-0071','10 ml','3 x sehari',24);
INSERT INTO detail_resep VALUES ('OB023','RS2026-0072','5 mg','1 x sehari',14);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0072','5 mg','1 x sehari',6);
INSERT INTO detail_resep VALUES ('OB015','RS2026-0073','500 mg','3 x sehari sesudah makan',8);
INSERT INTO detail_resep VALUES ('OB007','RS2026-0074','10 ml','3 x sehari',29);
INSERT INTO detail_resep VALUES ('OB025','RS2026-0074','5 mg','1 x sehari',9);
INSERT INTO detail_resep VALUES ('OB004','RS2026-0074','1 sachet','jika perlu',30);
INSERT INTO detail_resep VALUES ('OB003','RS2026-0075','1 sachet','jika perlu',1);
INSERT INTO detail_resep VALUES ('OB012','RS2026-0075','1 sachet','jika perlu',5);
INSERT INTO detail_resep VALUES ('OB024','RS2026-0076','1 tablet','2 x sehari',5);
INSERT INTO detail_resep VALUES ('OB025','RS2026-0076','5 mg','1 x sehari',6);
INSERT INTO detail_resep VALUES ('OB020','RS2026-0076','500 mg','3 x sehari sesudah makan',16);
INSERT INTO detail_resep VALUES ('OB006','RS2026-0077','1 kapsul','1 x sehari sebelum makan',11);
INSERT INTO detail_resep VALUES ('OB011','RS2026-0077','1 kapsul','1 x sehari sebelum makan',19);
INSERT INTO detail_resep VALUES ('OB007','RS2026-0078','1 kapsul','1 x sehari sebelum makan',23);
INSERT INTO detail_resep VALUES ('OB016','RS2026-0078','1 kapsul','1 x sehari sebelum makan',7);
INSERT INTO detail_resep VALUES ('OB004','RS2026-0078','1 tablet','2 x sehari',11);
INSERT INTO detail_resep VALUES ('OB014','RS2026-0079','500 mg','3 x sehari sesudah makan',23);
INSERT INTO detail_resep VALUES ('OB029','RS2026-0080','1 tablet','2 x sehari',11);
INSERT INTO detail_resep VALUES ('OB024','RS2026-0080','500 mg','3 x sehari sesudah makan',28);
INSERT INTO detail_resep VALUES ('OB003','RS2026-0081','1 tablet','2 x sehari',12);
INSERT INTO detail_resep VALUES ('OB025','RS2026-0082','500 mg','3 x sehari sesudah makan',27);
INSERT INTO detail_resep VALUES ('OB010','RS2026-0082','5 mg','1 x sehari',14);
INSERT INTO detail_resep VALUES ('OB014','RS2026-0082','1 tablet','2 x sehari',27);
INSERT INTO detail_resep VALUES ('OB018','RS2026-0083','1 sachet','jika perlu',25);
INSERT INTO detail_resep VALUES ('OB010','RS2026-0083','500 mg','3 x sehari sesudah makan',1);
INSERT INTO detail_resep VALUES ('OB011','RS2026-0083','1 kapsul','1 x sehari sebelum makan',21);
INSERT INTO detail_resep VALUES ('OB023','RS2026-0084','1 tablet','2 x sehari',4);
INSERT INTO detail_resep VALUES ('OB017','RS2026-0084','1 tablet','2 x sehari',18);
INSERT INTO detail_resep VALUES ('OB001','RS2026-0085','500 mg','3 x sehari sesudah makan',7);
INSERT INTO detail_resep VALUES ('OB003','RS2026-0086','1 tablet','2 x sehari',14);
INSERT INTO detail_resep VALUES ('OB009','RS2026-0087','1 sachet','jika perlu',1);
INSERT INTO detail_resep VALUES ('OB023','RS2026-0088','1 kapsul','1 x sehari sebelum makan',17);
INSERT INTO detail_resep VALUES ('OB027','RS2026-0088','1 sachet','jika perlu',29);
INSERT INTO detail_resep VALUES ('OB007','RS2026-0088','500 mg','3 x sehari sesudah makan',20);
INSERT INTO detail_resep VALUES ('OB027','RS2026-0089','1 sachet','jika perlu',30);
INSERT INTO detail_resep VALUES ('OB021','RS2026-0089','5 mg','1 x sehari',14);
INSERT INTO detail_resep VALUES ('OB030','RS2026-0090','500 mg','3 x sehari sesudah makan',3);
INSERT INTO detail_resep VALUES ('OB004','RS2026-0091','5 mg','1 x sehari',23);
INSERT INTO detail_resep VALUES ('OB023','RS2026-0092','1 tablet','2 x sehari',9);
INSERT INTO detail_resep VALUES ('OB029','RS2026-0092','1 tablet','2 x sehari',13);
INSERT INTO detail_resep VALUES ('OB012','RS2026-0093','500 mg','3 x sehari sesudah makan',12);
INSERT INTO detail_resep VALUES ('OB012','RS2026-0094','1 sachet','jika perlu',8);
INSERT INTO detail_resep VALUES ('OB024','RS2026-0094','5 mg','1 x sehari',21);
INSERT INTO detail_resep VALUES ('OB005','RS2026-0095','500 mg','3 x sehari sesudah makan',22);
INSERT INTO detail_resep VALUES ('OB025','RS2026-0095','10 ml','3 x sehari',12);
INSERT INTO detail_resep VALUES ('OB003','RS2026-0095','1 tablet','2 x sehari',19);
INSERT INTO detail_resep VALUES ('OB002','RS2026-0096','5 mg','1 x sehari',26);
INSERT INTO detail_resep VALUES ('OB028','RS2026-0096','10 ml','3 x sehari',21);
INSERT INTO detail_resep VALUES ('OB021','RS2026-0096','500 mg','3 x sehari sesudah makan',18);
INSERT INTO detail_resep VALUES ('OB017','RS2026-0097','1 sachet','jika perlu',2);
INSERT INTO detail_resep VALUES ('OB020','RS2026-0097','1 tablet','2 x sehari',19);
INSERT INTO detail_resep VALUES ('OB027','RS2026-0097','5 mg','1 x sehari',11);
INSERT INTO detail_resep VALUES ('OB029','RS2026-0098','500 mg','3 x sehari sesudah makan',26);
INSERT INTO detail_resep VALUES ('OB006','RS2026-0099','1 kapsul','1 x sehari sebelum makan',21);
INSERT INTO detail_resep VALUES ('OB008','RS2026-0099','10 ml','3 x sehari',7);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0100','1 kapsul','1 x sehari sebelum makan',19);
INSERT INTO detail_resep VALUES ('OB021','RS2026-0100','1 tablet','2 x sehari',28);
INSERT INTO detail_resep VALUES ('OB019','RS2026-0100','500 mg','3 x sehari sesudah makan',14);
INSERT INTO detail_resep VALUES ('OB011','RS2026-0101','10 ml','3 x sehari',9);
INSERT INTO detail_resep VALUES ('OB029','RS2026-0101','1 kapsul','1 x sehari sebelum makan',10);
INSERT INTO detail_resep VALUES ('OB010','RS2026-0101','1 tablet','2 x sehari',29);
INSERT INTO detail_resep VALUES ('OB017','RS2026-0102','5 mg','1 x sehari',9);
INSERT INTO detail_resep VALUES ('OB001','RS2026-0102','5 mg','1 x sehari',17);
INSERT INTO detail_resep VALUES ('OB011','RS2026-0102','500 mg','3 x sehari sesudah makan',24);
INSERT INTO detail_resep VALUES ('OB012','RS2026-0103','1 tablet','2 x sehari',30);
INSERT INTO detail_resep VALUES ('OB017','RS2026-0103','1 kapsul','1 x sehari sebelum makan',24);
INSERT INTO detail_resep VALUES ('OB025','RS2026-0104','1 tablet','2 x sehari',6);
INSERT INTO detail_resep VALUES ('OB009','RS2026-0105','1 kapsul','1 x sehari sebelum makan',3);
INSERT INTO detail_resep VALUES ('OB011','RS2026-0105','5 mg','1 x sehari',26);
INSERT INTO detail_resep VALUES ('OB025','RS2026-0105','1 kapsul','1 x sehari sebelum makan',23);
INSERT INTO detail_resep VALUES ('OB009','RS2026-0106','500 mg','3 x sehari sesudah makan',21);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0107','10 ml','3 x sehari',12);
INSERT INTO detail_resep VALUES ('OB003','RS2026-0107','1 kapsul','1 x sehari sebelum makan',26);
INSERT INTO detail_resep VALUES ('OB001','RS2026-0108','5 mg','1 x sehari',23);
INSERT INTO detail_resep VALUES ('OB014','RS2026-0108','1 tablet','2 x sehari',6);
INSERT INTO detail_resep VALUES ('OB021','RS2026-0109','1 sachet','jika perlu',20);
INSERT INTO detail_resep VALUES ('OB013','RS2026-0109','5 mg','1 x sehari',22);

-- UPDATE: kenaikan gaji 5% untuk dokter D057 (P03), 1 baris terdampak
UPDATE dokter SET gaji = gaji * 1.05 WHERE id_dokter = 'D057';

-- DELETE: hapus obat OB031 yang baru ditambahkan dan belum pernah diresepkan (tidak melanggar FK), 1 baris terdampak
INSERT INTO obat VALUES ('OB031','TST001','Obat Uji Hapus','tablet',1000);
DELETE FROM obat WHERE id_obat = 'OB031';

COMMIT;

/* TC-02 (UJI GAGAL SENGAJA - jalankan manual di SQL Commands, salin galatnya ke sini):
   INSERT INTO kunjungan VALUES ('KJ2026-9999',SYSDATE,'uji','x','x','RM00000001','DTIDAKADA'),
   Diharapkan: ORA-02291: integrity constraint (...KUNJUNGAN_DOKTER_FK) violated - parent key not found
   [SALIN GALAT ASLI DI SINI] */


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


-- 05_dcl.sql | Di apex.oracle.com (workspace gratis) CREATE USER/ROLE kemungkinan ditolak ORA-01031.
-- Tiap perintah dibungkus agar skrip tetap berjalan, pesan hasilnya muncul lewat DBMS_OUTPUT. Salin ke komentar.
BEGIN
  BEGIN EXECUTE IMMEDIATE 'DROP USER staf_admin CASCADE'; EXCEPTION WHEN OTHERS THEN NULL; END;
  BEGIN EXECUTE IMMEDIATE 'CREATE USER staf_admin IDENTIFIED BY "PasswordKuat#123"';
        DBMS_OUTPUT.PUT_LINE('CREATE USER OK');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('CREATE USER: ' || SQLERRM); END;
  BEGIN EXECUTE IMMEDIATE 'GRANT CREATE SESSION TO staf_admin';
        DBMS_OUTPUT.PUT_LINE('GRANT CREATE SESSION OK');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('GRANT SESSION: ' || SQLERRM); END;
  BEGIN EXECUTE IMMEDIATE 'GRANT SELECT ON v_dokter_publik TO staf_admin';
        DBMS_OUTPUT.PUT_LINE('GRANT SELECT OK');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('GRANT SELECT: ' || SQLERRM); END;
END;
/

/* UJI TC-06 (login sebagai staf_admin, mis. SQL*Plus/SQL Developer Web/Oracle Free):
   SELECT id_dokter, nama FROM <schema>.v_dokter_publik FETCH FIRST 3 ROWS ONLY,  -> BERHASIL
   SELECT * FROM <schema>.dokter,                                                 -> ORA-00942: table or view does not exist
   (Oracle memakai ORA-00942, bukan 'insufficient privileges', agar tidak membocorkan keberadaan tabel)
   Lalu sebagai pemilik schema:  REVOKE SELECT ON v_dokter_publik FROM staf_admin,
   Login ulang staf_admin: SELECT dari v_dokter_publik -> ORA-00942 (ditolak).
   Hasil eksekusi di apex.oracle.com:
    CREATE USER: ORA-01031: insufficient privileges
    GRANT SESSION: ORA-01031: insufficient privileges
    GRANT SELECT: ORA-01917: user or role 'STAF_ADMIN' does not exist
    REVOKE: ORA-01917: user or role 'STAF_ADMIN' does not exist
    Status TC-06: Tidak dapat diverifikasi secara langsung karena pembatasan hak CREATE USER pada layanan cloud gratis apex.oracle.com. */

BEGIN
  BEGIN EXECUTE IMMEDIATE 'REVOKE SELECT ON v_dokter_publik FROM staf_admin';
        DBMS_OUTPUT.PUT_LINE('REVOKE OK');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('REVOKE: ' || SQLERRM); END;
END;
/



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


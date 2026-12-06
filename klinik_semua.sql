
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
INSERT INTO telepon_pasien VALUES ('081200000001','RM00000001');
INSERT INTO telepon_pasien VALUES ('081200000002','RM00000002');
INSERT INTO telepon_pasien VALUES ('081200000003','RM00000003');
INSERT INTO telepon_pasien VALUES ('081200000004','RM00000003');
INSERT INTO telepon_pasien VALUES ('081200000005','RM00000004');
INSERT INTO telepon_pasien VALUES ('081200000006','RM00000005');
INSERT INTO telepon_pasien VALUES ('081200000007','RM00000006');
INSERT INTO telepon_pasien VALUES ('081200000008','RM00000006');
INSERT INTO telepon_pasien VALUES ('081200000009','RM00000007');
INSERT INTO telepon_pasien VALUES ('081200000010','RM00000008');
INSERT INTO telepon_pasien VALUES ('081200000011','RM00000009');
INSERT INTO telepon_pasien VALUES ('081200000012','RM00000009');
INSERT INTO telepon_pasien VALUES ('081200000013','RM00000010');
INSERT INTO telepon_pasien VALUES ('081200000014','RM00000011');
INSERT INTO telepon_pasien VALUES ('081200000015','RM00000012');
INSERT INTO telepon_pasien VALUES ('081200000016','RM00000012');
INSERT INTO telepon_pasien VALUES ('081200000017','RM00000013');
INSERT INTO telepon_pasien VALUES ('081200000018','RM00000014');
INSERT INTO telepon_pasien VALUES ('081200000019','RM00000015');
INSERT INTO telepon_pasien VALUES ('081200000020','RM00000015');
INSERT INTO telepon_pasien VALUES ('081200000021','RM00000016');
INSERT INTO telepon_pasien VALUES ('081200000022','RM00000017');
INSERT INTO telepon_pasien VALUES ('081200000023','RM00000018');
INSERT INTO telepon_pasien VALUES ('081200000024','RM00000018');
INSERT INTO telepon_pasien VALUES ('081200000025','RM00000019');
INSERT INTO telepon_pasien VALUES ('081200000026','RM00000020');
INSERT INTO telepon_pasien VALUES ('081200000027','RM00000021');
INSERT INTO telepon_pasien VALUES ('081200000028','RM00000021');
INSERT INTO telepon_pasien VALUES ('081200000029','RM00000022');
INSERT INTO telepon_pasien VALUES ('081200000030','RM00000023');
INSERT INTO telepon_pasien VALUES ('081200000031','RM00000024');
INSERT INTO telepon_pasien VALUES ('081200000032','RM00000024');
INSERT INTO telepon_pasien VALUES ('081200000033','RM00000025');
INSERT INTO telepon_pasien VALUES ('081200000034','RM00000026');
INSERT INTO telepon_pasien VALUES ('081200000035','RM00000027');
INSERT INTO telepon_pasien VALUES ('081200000036','RM00000027');
INSERT INTO telepon_pasien VALUES ('081200000037','RM00000028');
INSERT INTO telepon_pasien VALUES ('081200000038','RM00000029');
INSERT INTO telepon_pasien VALUES ('081200000039','RM00000030');
INSERT INTO telepon_pasien VALUES ('081200000040','RM00000030');
INSERT INTO telepon_pasien VALUES ('081200000041','RM00000031');
INSERT INTO telepon_pasien VALUES ('081200000042','RM00000032');
INSERT INTO telepon_pasien VALUES ('081200000043','RM00000033');
INSERT INTO telepon_pasien VALUES ('081200000044','RM00000033');
INSERT INTO telepon_pasien VALUES ('081200000045','RM00000034');
INSERT INTO telepon_pasien VALUES ('081200000046','RM00000035');
INSERT INTO telepon_pasien VALUES ('081200000047','RM00000036');
INSERT INTO telepon_pasien VALUES ('081200000048','RM00000036');
INSERT INTO telepon_pasien VALUES ('081200000049','RM00000037');
INSERT INTO telepon_pasien VALUES ('081200000050','RM00000038');
INSERT INTO telepon_pasien VALUES ('081200000051','RM00000039');
INSERT INTO telepon_pasien VALUES ('081200000052','RM00000039');
INSERT INTO telepon_pasien VALUES ('081200000053','RM00000040');
INSERT INTO telepon_pasien VALUES ('081200000054','RM00000041');
INSERT INTO telepon_pasien VALUES ('081200000055','RM00000042');
INSERT INTO telepon_pasien VALUES ('081200000056','RM00000042');
INSERT INTO telepon_pasien VALUES ('081200000057','RM00000043');
INSERT INTO telepon_pasien VALUES ('081200000058','RM00000044');
INSERT INTO telepon_pasien VALUES ('081200000059','RM00000045');
INSERT INTO telepon_pasien VALUES ('081200000060','RM00000045');
INSERT INTO telepon_pasien VALUES ('081200000061','RM00000046');
INSERT INTO telepon_pasien VALUES ('081200000062','RM00000047');
INSERT INTO telepon_pasien VALUES ('081200000063','RM00000048');
INSERT INTO telepon_pasien VALUES ('081200000064','RM00000048');
INSERT INTO telepon_pasien VALUES ('081200000065','RM00000049');
INSERT INTO telepon_pasien VALUES ('081200000066','RM00000050');
INSERT INTO telepon_pasien VALUES ('081200000067','RM00000051');
INSERT INTO telepon_pasien VALUES ('081200000068','RM00000051');
INSERT INTO telepon_pasien VALUES ('081200000069','RM00000052');
INSERT INTO telepon_pasien VALUES ('081200000070','RM00000053');
INSERT INTO telepon_pasien VALUES ('081200000071','RM00000054');
INSERT INTO telepon_pasien VALUES ('081200000072','RM00000054');
INSERT INTO telepon_pasien VALUES ('081200000073','RM00000055');
INSERT INTO telepon_pasien VALUES ('081200000074','RM00000056');
INSERT INTO telepon_pasien VALUES ('081200000075','RM00000057');
INSERT INTO telepon_pasien VALUES ('081200000076','RM00000057');
INSERT INTO telepon_pasien VALUES ('081200000077','RM00000058');
INSERT INTO telepon_pasien VALUES ('081200000078','RM00000059');
INSERT INTO telepon_pasien VALUES ('081200000079','RM00000060');
INSERT INTO telepon_pasien VALUES ('081200000080','RM00000060');
INSERT INTO telepon_pasien VALUES ('081200000081','RM00000061');
INSERT INTO telepon_pasien VALUES ('081200000082','RM00000062');
INSERT INTO telepon_pasien VALUES ('081200000083','RM00000063');
INSERT INTO telepon_pasien VALUES ('081200000084','RM00000063');
INSERT INTO telepon_pasien VALUES ('081200000085','RM00000064');
INSERT INTO telepon_pasien VALUES ('081200000086','RM00000065');
INSERT INTO telepon_pasien VALUES ('081200000087','RM00000066');
INSERT INTO telepon_pasien VALUES ('081200000088','RM00000066');
INSERT INTO telepon_pasien VALUES ('081200000089','RM00000067');
INSERT INTO telepon_pasien VALUES ('081200000090','RM00000068');
INSERT INTO telepon_pasien VALUES ('081200000091','RM00000069');
INSERT INTO telepon_pasien VALUES ('081200000092','RM00000069');
INSERT INTO telepon_pasien VALUES ('081200000093','RM00000070');
INSERT INTO telepon_pasien VALUES ('081200000094','RM00000071');
INSERT INTO telepon_pasien VALUES ('081200000095','RM00000072');
INSERT INTO telepon_pasien VALUES ('081200000096','RM00000072');
INSERT INTO telepon_pasien VALUES ('081200000097','RM00000073');
INSERT INTO telepon_pasien VALUES ('081200000098','RM00000074');
INSERT INTO telepon_pasien VALUES ('081200000099','RM00000075');
INSERT INTO telepon_pasien VALUES ('081200000100','RM00000075');
INSERT INTO telepon_pasien VALUES ('081200000101','RM00000076');
INSERT INTO telepon_pasien VALUES ('081200000102','RM00000077');
INSERT INTO telepon_pasien VALUES ('081200000103','RM00000078');
INSERT INTO telepon_pasien VALUES ('081200000104','RM00000078');
INSERT INTO telepon_pasien VALUES ('081200000105','RM00000079');
INSERT INTO telepon_pasien VALUES ('081200000106','RM00000080');
INSERT INTO telepon_pasien VALUES ('081200000107','RM00000081');
INSERT INTO telepon_pasien VALUES ('081200000108','RM00000081');
INSERT INTO telepon_pasien VALUES ('081200000109','RM00000082');
INSERT INTO telepon_pasien VALUES ('081200000110','RM00000083');
INSERT INTO telepon_pasien VALUES ('081200000111','RM00000084');
INSERT INTO telepon_pasien VALUES ('081200000112','RM00000084');
INSERT INTO telepon_pasien VALUES ('081200000113','RM00000085');
INSERT INTO telepon_pasien VALUES ('081200000114','RM00000086');
INSERT INTO telepon_pasien VALUES ('081200000115','RM00000087');
INSERT INTO telepon_pasien VALUES ('081200000116','RM00000087');
INSERT INTO telepon_pasien VALUES ('081200000117','RM00000088');
INSERT INTO telepon_pasien VALUES ('081200000118','RM00000089');
INSERT INTO telepon_pasien VALUES ('081200000119','RM00000090');
INSERT INTO telepon_pasien VALUES ('081200000120','RM00000090');
INSERT INTO telepon_pasien VALUES ('081200000121','RM00000091');
INSERT INTO telepon_pasien VALUES ('081200000122','RM00000092');
INSERT INTO telepon_pasien VALUES ('081200000123','RM00000093');
INSERT INTO telepon_pasien VALUES ('081200000124','RM00000093');
INSERT INTO telepon_pasien VALUES ('081200000125','RM00000094');
INSERT INTO telepon_pasien VALUES ('081200000126','RM00000095');
INSERT INTO telepon_pasien VALUES ('081200000127','RM00000096');
INSERT INTO telepon_pasien VALUES ('081200000128','RM00000096');
INSERT INTO telepon_pasien VALUES ('081200000129','RM00000097');
INSERT INTO telepon_pasien VALUES ('081200000130','RM00000098');
INSERT INTO telepon_pasien VALUES ('081200000131','RM00000099');
INSERT INTO telepon_pasien VALUES ('081200000132','RM00000099');
INSERT INTO telepon_pasien VALUES ('081200000133','RM00000100');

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


-- ============================================================
-- BAGIAN: 03_query.sql
-- ============================================================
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


-- ============================================================
-- BAGIAN: 04_view.sql
-- ============================================================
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


-- ============================================================
-- BAGIAN: 05_dcl.sql
-- ============================================================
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
   [SALIN HASIL ASLI ATAU, jika CREATE USER ditolak, SALIN PESAN GALATNYA DAN NYATAKAN TC-06 TIDAK TERVERIFIKASI] */

BEGIN
  BEGIN EXECUTE IMMEDIATE 'REVOKE SELECT ON v_dokter_publik FROM staf_admin';
        DBMS_OUTPUT.PUT_LINE('REVOKE OK');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('REVOKE: ' || SQLERRM); END;
END;
/


-- ============================================================
-- BAGIAN: 06_indeks.sql
-- ============================================================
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


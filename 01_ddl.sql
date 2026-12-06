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

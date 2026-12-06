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

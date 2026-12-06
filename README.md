# Tugas 7 - Subquery, View, dan Indeks (Basis Data Klinik)

**Identitas:** [Nama - NIM]

**DBMS:** Oracle APEX 26.2.2 (workspace gratis apex.oracle.com, schema WKSP_PRISKA). Versi database: [isi dari `SELECT version_full FROM product_component_version;`]

> **Status:** seluruh angka berlabel *diharapkan* di README ini dihitung dari isi skrip (data uji ditulis manual atau dibangkitkan dengan rumus tetap). Angka itu **belum dibandingkan dengan keluaran Oracle**. Kolom *Hasil aktual* dan semua tanda `[...]` harus diisi setelah skrip dijalankan (bagian 13 dan 16).

## 1. Domain dan istilah

Proyek ini adalah basis data **klinik**: pasien datang berkunjung ke poliklinik, diperiksa dokter, membayar, dan menerima resep obat. Semua objek memakai istilah klinik.

| Objek | Nama di proyek | Fungsi |
|---|---|---|
| Tabel tenaga medis | `dokter` | Subjek utama query (gaji, spesialisasi, poli) |
| Tabel unit layanan | `poliklinik` | Pengelompokan dokter |
| Tabel transaksi | `kunjungan`, `pembayaran`, `resep`, `detail_resep` | Aktivitas klinik |
| Tabel referensi | `pasien`, `telepon_pasien`, `obat` | Data master |
| View keamanan | `v_dokter_publik` | Daftar dokter tanpa kolom gaji |
| View ringkasan | `v_ringkasan_poliklinik` | Rekap jumlah dokter dan gaji per poli |
| User uji DCL | `staf_admin` | Staf administrasi dengan hak baca terbatas |

Kolom `gaji` tidak ada pada ERD awal. Kolom ini ditambahkan ke `dokter` lewat `ALTER TABLE` di `01_ddl.sql`, karena Q1, Q2, Q4, view ringkasan, dan indeks komposit membutuhkannya.

## 2. Isi paket

| Berkas | Isi | Jenis |
|---|---|---|
| `00_normalisasi.sql` | Tabel mentah, kunci kandidat, 11 ketergantungan fungsional (FD), dekomposisi 1NF-3NF, anomali insert/update/delete, kardinalitas | Hanya komentar |
| `01_ddl.sql` | Hapus objek lama (idempotent), buat 9 tabel, `ALTER TABLE` kolom `gaji` | DDL |
| `02_dml.sql` | Data uji, satu UPDATE, satu INSERT lalu DELETE, `COMMIT`, catatan uji gagal TC-02 | DML |
| `03_query.sql` | Q1-Q5 beserta komentar analisis dan dua pemeriksaan (TC-03, TC-04) | Query |
| `04_view.sql` | `v_dokter_publik` (keamanan), `v_ringkasan_poliklinik` (abstraksi), bukti updatable dan non-updatable, TC-05 | View |
| `05_dcl.sql` | Buat user `staf_admin`, GRANT, REVOKE, catatan uji TC-06 | DCL |
| `06_indeks.sql` | Dua indeks, `EXPLAIN PLAN` sebelum dan sesudah, analisis trade-off | Indeks |
| `output/Q1.txt` ... `Q5.txt` | Salinan hasil tiap query dari SQL Commands | Bukti (diisi sendiri) |

Struktur folder yang disarankan:

```
tugas7/
  README.md
  00_normalisasi.sql  01_ddl.sql  02_dml.sql  03_query.sql
  04_view.sql  05_dcl.sql  06_indeks.sql
  output/  Q1.txt  Q2.txt  Q3.txt  Q4.txt  Q5.txt  rencana_sebelum.txt  rencana_sesudah.txt
```

## 3. Cara menjalankan

1. SQL Workshop > SQL Scripts > **Upload**, lalu **Run** berurutan: `01_ddl.sql`, `02_dml.sql`, `04_view.sql`, `05_dcl.sql`, `06_indeks.sql` (`00_normalisasi.sql` hanya komentar).
2. Jalankan `03_query.sql` per query di **SQL Commands**. Salin hasilnya ke `output/Q1.txt` dan seterusnya.
3. Urutan ini penting: `04` butuh tabel `dokter` dan `poliklinik` yang sudah berisi data, `05` butuh view dari `04`, dan `06` butuh data `02` agar rencana eksekusi bermakna.

Hal yang perlu diperhatikan:

- **Idempotent.** `01_ddl.sql` menghapus 2 view dan 9 tabel (dengan `CASCADE CONSTRAINTS PURGE`) sebelum membuat ulang. Jalankan ulang `01` lalu `02` untuk kembali ke kondisi awal.
- **Tanpa titik koma di komentar.** Parser SQL Scripts APEX memecah pernyataan pada `;`. Karena itu catatan uji ditulis dengan koma (contoh: `... WHERE id_poli = 'P01',`). Jangan "merapikan" koma itu menjadi titik koma di dalam komentar.
- **Keluaran `05_dcl.sql`.** Pesan `DBMS_OUTPUT` (CREATE USER OK atau pesan galat) mungkin tidak tampil di hasil SQL Scripts. Bila tidak tampil, jalankan ulang blok `BEGIN ... END;` itu di SQL Commands dan buka tab *DBMS Output*.
- **Waktu dan ruang.** `02_dml.sql` memasukkan 10.100 dokter, tetapi total datanya kecil (kira-kira beberapa MB bahkan dengan indeks). Bila muncul `ORA-01536`, jalankan `PURGE RECYCLEBIN;` lalu ulangi.

Hasil yang diharapkan dari tiap skrip:

| Skrip | Keluaran yang diharapkan |
|---|---|
| 01 | Tanpa galat. 9 tabel terbentuk (blok awal diam-diam mengabaikan error DROP) |
| 02 | Tanpa galat. UPDATE 1 baris (D057), DELETE 1 baris (OB031), `COMMIT` |
| 04 | 2 view terbentuk, UPDATE via view 1 baris, hasil TC-05 = **0 baris** |
| 05 | `CREATE USER OK` dan seterusnya, atau pesan `ORA-01031` bila hak ditolak (lihat bagian 9) |
| 06 | 2 indeks terbentuk, 2 rencana eksekusi di antara indeks, 1 rencana tambahan untuk Q5 |

## 4. Skema basis data

```mermaid
erDiagram
    POLIKLINIK ||--o{ DOKTER         : id_poli
    PASIEN     ||--o{ TELEPON_PASIEN : id_rmedis
    PASIEN     ||--o{ KUNJUNGAN      : id_rmedis
    DOKTER     ||--o{ KUNJUNGAN      : id_dokter
    KUNJUNGAN  ||--o| PEMBAYARAN     : id_kunjungan
    KUNJUNGAN  ||--o{ RESEP          : id_kunjungan
    RESEP      ||--o{ DETAIL_RESEP   : id_resep
    OBAT       ||--o{ DETAIL_RESEP   : id_obat
```

| Tabel | Kolom (tipe) | Constraint |
|---|---|---|
| **poliklinik** | id_poli VARCHAR2(5), nama_poli VARCHAR2(50) | PK id_poli |
| **pasien** | id_rmedis VARCHAR2(10), nama_depan, nama_belakang VARCHAR2(50), tgl_lahir DATE, jenis_kelamin CHAR(1), jalan VARCHAR2(100), kelurahan, kota VARCHAR2(50) | PK id_rmedis, CHECK jenis_kelamin IN ('L','P') |
| **telepon_pasien** | no_telepon VARCHAR2(15), id_rmedis | PK no_telepon, FK -> pasien |
| **dokter** | id_dokter VARCHAR2(10), no_sip VARCHAR2(30), nama VARCHAR2(100), spesialisasi VARCHAR2(50), id_poli, **gaji NUMBER(12,2)** | PK id_dokter, UNIQUE no_sip, FK -> poliklinik, CHECK gaji > 0 |
| **kunjungan** | id_kunjungan VARCHAR2(12), tgl_kunjungan DATE, keluhan CLOB NOT NULL, diagnosis CLOB, tindakan CLOB, id_rmedis, id_dokter | PK, FK -> pasien, FK -> dokter |
| **pembayaran** | id_pembayaran VARCHAR2(12), biaya_konsultasi NUMBER(12,2), metode_bayar VARCHAR2(10), tgl_bayar DATE, id_kunjungan | PK, FK -> kunjungan, **UNIQUE id_kunjungan** (relasi 1:1), CHECK biaya >= 0 |
| **resep** | id_resep VARCHAR2(12), tgl_resep DATE, id_kunjungan | PK, FK -> kunjungan |
| **obat** | id_obat VARCHAR2(10), kode_obat VARCHAR2(20), nama_obat VARCHAR2(100), satuan VARCHAR2(20), harga NUMBER(12,2) | PK, UNIQUE kode_obat, CHECK harga > 0 |
| **detail_resep** | id_obat, id_resep, dosis VARCHAR2(50), aturan_pakai VARCHAR2(100), jumlah INTEGER | PK komposit (id_obat, id_resep), FK -> resep, FK -> obat, CHECK jumlah > 0 |

Rekap constraint (verifikasi dengan `user_constraints`): 9 PK, 3 UNIQUE (`dokter_no_sip_un`, `pembayaran_kunjungan_un`, `obat_kode_obat_un`), 8 FK, dan 5 CHECK bernama (`ck_pasien_jk`, `ck_dokter_gaji`, `ck_biaya`, `ck_obat_harga`, `ck_jumlah`). Constraint NOT NULL juga tercatat sebagai tipe `C` dengan nama sistem.

Catatan desain:

- **`ALTER TABLE ... ADD (gaji NUMBER(12,2) NOT NULL)`** langsung bisa memakai NOT NULL karena tabel `dokter` masih kosong saat itu. Pada tabel berisi data, perintah ini akan gagal (`ORA-01758`). Urutannya harus tambah kolom nullable, isi, lalu `MODIFY ... NOT NULL`.
- **Akibat lain gaji NOT NULL:** `INSERT` lewat `v_dokter_publik` pasti gagal (`ORA-01400`) karena view tidak memuat `gaji`. View ini hanya cocok untuk membaca dan mengubah kolom non-gaji (lihat bagian 8).
- **Hubungan 1:1 pembayaran-kunjungan** dijamin oleh `UNIQUE` pada FK. Tanpa UNIQUE, relasinya menjadi 1:N.
- **`metode_bayar` belum dibatasi CHECK.** Data memakai TUNAI, DEBIT, QRIS, BPJS. CHECK `IN (...)` bisa ditambahkan agar salah ketik tertolak.
- **Kolom CLOB** (`keluhan`, `diagnosis`, `tindakan`) tidak dapat diindeks B-tree biasa dan tidak boleh dipakai di `GROUP BY` atau `DISTINCT`. Itu sebabnya tidak ada query yang menyaring berdasarkan kolom tersebut.
- **Tidak ada indeks otomatis untuk FK** di Oracle. Hanya PK dan UNIQUE yang otomatis, sehingga `kunjungan(id_dokter)` perlu indeks manual (lihat bagian 10).

## 5. Normalisasi (ringkasan `00_normalisasi.sql`)

**Tabel mentah:** `data_kunjungan_mentah` (35 kolom). Satu baris = satu obat pada satu resep dalam satu kunjungan untuk satu nomor telepon pasien. **Kunci kandidat:** `(id_kunjungan, id_resep, id_obat, no_telepon)`.

| Langkah | Masalah yang dihapus | Hasil |
|---|---|---|
| 1NF | `no_telepon` multinilai (satu pasien bisa punya banyak nomor) | `telepon_pasien(no_telepon PK, id_rmedis FK)` |
| 2NF | Ketergantungan parsial pada kunci komposit (FD1, FD3, FD4, FD6, FD7, FD8, FD10) | `pasien`, `kunjungan`, `dokter`, `poliklinik`, `resep`, `obat`, `pembayaran`, `detail_resep` |
| 3NF | Ketergantungan transitif: `id_kunjungan -> id_dokter -> id_poli -> nama_poli` dan `id_kunjungan -> id_dokter -> gaji` | `nama_poli` pindah ke `poliklinik`, atribut dokter ke `dokter` |

Hasil akhir: **9 tabel**, sama persis dengan `01_ddl.sql`.

Analisis tambahan yang tidak ada di berkas 00:

- **Cek BCNF.** Tabel dengan dua kunci kandidat (`dokter`: id_dokter dan no_sip, `obat`: id_obat dan kode_obat) tetap BCNF, karena semua penentu adalah kunci kandidat. Tabel lain hanya punya satu kunci kandidat. Menurut daftar FD di 00, kesembilan tabel memenuhi BCNF.
- **Keputusan `pasien(kelurahan, kota)`.** Nama kelurahan bisa sama di kota berbeda, sehingga `kelurahan -> kota` bukan FD yang valid. Tabel `pasien` tetap 3NF dan tidak dipecah. Kalau dipecah paksa, `JOIN` ekstra justru bisa menghasilkan data keliru.
- **Anomali (bukti nyata dari data uji).** Poli P06 (THT) ada di `poliklinik` tanpa satu pun dokter dan tidak bermasalah. Di tabel mentah, ini mustahil dicatat. Gaji D057 diubah sekali di satu baris (12.500.000 menjadi 13.125.000). Di tabel mentah, gaji itu tersalin di setiap baris resep dan obat dokter tersebut.
- **Catatan `biaya_konsultasi`.** Di data uji, tarifnya seragam per poli (50.000 umum, 75.000 anak, 100.000 gigi, 150.000 penyakit dalam). Itu pola data, bukan FD di model, karena tarif bisa berubah atau ada diskon. Karena itu `biaya_konsultasi` tetap disimpan di `pembayaran` sebagai nilai transaksi. Jika klinik membakukan tarif, kolom tarif bisa dipindah ke `poliklinik`.

Kardinalitas: poliklinik 1:N dokter, dokter 1:N kunjungan, pasien 1:N kunjungan, pasien 1:N telepon_pasien, kunjungan 1:0..1 pembayaran, kunjungan 1:N resep, resep M:N obat (penghubung `detail_resep`).

## 6. Data uji (`02_dml.sql`)

Data dirancang sengaja, bukan acak, agar tiap query punya bukti yang jelas:

| Tabel | Baris | Keterangan |
|---|---:|---|
| poliklinik | 6 | P01 Umum, P02 Anak, P03 Gigi, P04 Penyakit Dalam, P05 Mata, **P06 THT (tanpa dokter)** |
| dokter | 10.100 | 100 manual (D001-D100, 20 per poli P01-P05) + 10.000 bangkitan (`DG00001`-`DG10000`, 2.000 per poli P01-P05, `CONNECT BY LEVEL`) |
| pasien | 100 | RM00000001-85 dewasa, RM00000086-100 anak (lahir 2014-2020, untuk Poli Anak) |
| telepon_pasien | 133 | Setiap pasien kelipatan 3 punya dua nomor (alasan 1NF) |
| obat | 30 | Harga 800 sampai 35.000 (OB031 dimasukkan lalu dihapus) |
| kunjungan | 150 | Sep-Des 2026, hanya oleh dokter D001-D080 |
| pembayaran | 123 | 82% kunjungan (1:1), metode TUNAI/DEBIT/QRIS/BPJS |
| resep | 109 | 73% kunjungan |
| detail_resep | ≈ 223 | 1-3 obat berbeda per resep (hasil hitung manual dari skrip, cocokkan) |

Kondisi uji yang sengaja dibuat:

| Kondisi | Dipakai untuk |
|---|---|
| **P05 (Mata)** punya 2.020 dokter tetapi **0 kunjungan** | Q3 harus menampilkan P05 |
| **P06 (THT)** tanpa dokter sama sekali | Q3 harus menampilkan P06, `v_ringkasan_poliklinik` menampilkan 0 dokter |
| Dokter manual D001-D100: **53** berkunjungan, **47** tanpa kunjungan | Q5 menampilkan nilai 0 |
| Gaji manual bervariasi per poli (P04 tertinggi, D070 = 25.000.000) | Q1, Q2, Q4 |
| Dokter bangkitan 10.000 baris, **tidak ada kunjungan** | Memperbesar tabel agar rencana eksekusi di `06_indeks.sql` bermakna |

Distribusi kunjungan hasil hitung manual dari skrip (total 150): P01 = 42 (15 dari 20 dokter), P02 = 32 (12 dari 20), P03 = 38 (12 dari 20), P04 = 38 (14 dari 20), P05 = 0, P06 = 0.

**Gaji dokter bangkitan.** Rumusnya `5.500.000 + MOD(L,5)*(MOD(L,5)+1)*400.000 + MOD(L*37,30)*100.000` menghasilkan **hanya 6 nilai gaji berbeda per poli**, karena 37 mod 30 = 7 dan 7 invertibel modulo 30, sehingga `MOD(L*37,30)` untuk satu kelas `MOD(L,5)` hanya mengambil 6 nilai yang berselisih 5. Rentang gaji bangkitan per poli:

| Poli | Rentang gaji bangkitan | Rata-rata bangkitan (≈) |
|---|---|---:|
| P01 | 5,5 - 8,0 juta | 6,75 juta |
| P02 | 6,5 - 9,0 juta | 7,75 juta |
| P03 | 8,3 - 10,8 juta | 9,55 juta |
| P04 | 10,4 - 12,9 juta | 11,65 juta |
| P05 | 13,8 - 16,3 juta | 15,05 juta |

Rata-rata gaji seluruh dokter dengan data manual ikut dihitung ≈ **10,19 juta**. Akibatnya semua dokter bangkitan P04 dan P05 berada di atas rata-rata, P01 dan P02 seluruhnya di bawah, dan P03 hanya yang bergaji 10,3 dan 10,8 juta (≈ 666 dokter) di atas rata-rata. Ini membuat jumlah baris Q1 besar (≈ 4.750) dan membuat predikat `gaji >= 20.000.000` pada P01 hanya cocok dengan **satu** dokter manual (D004).

Pemeriksaan jumlah baris (jalankan setelah `02_dml.sql`):

```sql
SELECT 'poliklinik' tabel, COUNT(*) n FROM poliklinik
UNION ALL SELECT 'dokter',         COUNT(*) FROM dokter
UNION ALL SELECT 'pasien',         COUNT(*) FROM pasien
UNION ALL SELECT 'telepon_pasien', COUNT(*) FROM telepon_pasien
UNION ALL SELECT 'obat',           COUNT(*) FROM obat
UNION ALL SELECT 'kunjungan',      COUNT(*) FROM kunjungan
UNION ALL SELECT 'pembayaran',     COUNT(*) FROM pembayaran
UNION ALL SELECT 'resep',          COUNT(*) FROM resep
UNION ALL SELECT 'detail_resep',   COUNT(*) FROM detail_resep;

SELECT constraint_type, status, validated, COUNT(*) FROM user_constraints
WHERE  table_name IN ('POLIKLINIK','PASIEN','TELEPON_PASIEN','DOKTER','KUNJUNGAN','PEMBAYARAN','RESEP','OBAT','DETAIL_RESEP')
GROUP  BY constraint_type, status, validated;
```

| Tabel | Diharapkan | Hasil aktual |
|---|---:|---|
| poliklinik | 6 | [isi] |
| dokter | 10.100 | [isi] |
| pasien | 100 | [isi] |
| telepon_pasien | 133 | [isi] |
| obat | 30 | [isi] |
| kunjungan | 150 | [isi] |
| pembayaran | 123 | [isi] |
| resep | 109 | [isi] |
| detail_resep | ≈ 223 | [isi] |

## 7. Daftar query dan analisis subquery (`03_query.sql`)

> **Cara memakai berkas ini.** Ganti seluruh bagian 7 README lama dengan isi berkas ini. Salin juga blok SQL S1-S34 ke `03_query.sql` (setelah Q5) dengan label yang sama, supaya README dan skrip konsisten. Q1-Q5 tidak berubah dari versi sebelumnya.
>
> **Status.** Semua query ditulis dengan sintaks Oracle baku dan **belum dijalankan di Oracle APEX**. Angka berlabel *diharapkan* hanya diberikan bila bisa dihitung langsung dari data uji (misalnya 47 dokter tanpa kunjungan, 123 pembayaran, 109 resep). Selain itu kolom hasilnya diisi `[isi]` setelah dijalankan. Jangan menyesuaikan angka agar cocok dengan README ini.

Seluruh query memakai satu skema: `poliklinik`, `dokter`, `pasien`, `telepon_pasien`, `kunjungan`, `pembayaran`, `resep`, `detail_resep`, `obat`. Karena kolom `keluhan`, `diagnosis`, `tindakan` bertipe CLOB, kolom itu **tidak** dipakai di `GROUP BY`, `DISTINCT`, atau perbandingan.

### 7.0 Ringkasan 39 query

| Kelompok | Query | Jumlah |
|---|---|---:|
| Baris tunggal (WHERE, HAVING, SELECT) | Q1, Q4, S1-S6 | 8 |
| Baris jamak (IN, NOT IN, ANY, ALL) dan jebakan NULL | Q2, S7-S11 | 6 |
| Multi-kolom (pairwise) | S12, S13 | 2 |
| Berkorelasi (WHERE, SELECT, ORDER BY) | Q5, S14-S17, S31 | 6 |
| EXISTS / NOT EXISTS / pembagian relasional | Q3, S18-S21 | 5 |
| Inline view (FROM) | S22-S24, S33 | 4 |
| WITH, WITH rekursif, CROSS APPLY | S16, S25-S27 | 4 |
| Subquery dalam DML | S28 | 1 |
| Subquery dan operator himpunan / bersarang tiga tingkat | S29, S30 | 2 |
| NULL pada subquery skalar, MEDIAN berkorelasi | S32, S34 | 2 |

Satu query bisa masuk lebih dari satu kelompok (misalnya S16 berkorelasi sekaligus memakai WITH). Detailnya ada di indeks bagian 7.4.

---

### 7.1 Q1-Q5 (tetap)

Isi Q1-Q5 sama seperti versi README sebelumnya (dekomposisi, analisis, dan hasil diharapkan). Ringkasnya:

| Q | Kebutuhan | Jenis subquery |
|---|---|---|
| Q1 | Dokter bergaji di atas rata-rata (10 teratas) | Baris tunggal di WHERE, independen |
| Q2 | Dokter bergaji melebihi **semua** dokter P02 | Baris jamak, `> ALL` |
| Q3 | Poli tanpa kunjungan | Berkorelasi, `NOT EXISTS` |
| Q4 | Poli dengan rata-rata gaji di atas rata-rata klinik | Inline view + subquery di WHERE |
| Q5 | Dokter beserta jumlah kunjungan (0 bila tidak ada) | Skalar berkorelasi di SELECT |

---

### 7.2 Query tambahan S1-S34

#### A. Subquery baris tunggal

**Konsep:** subquery dibandingkan dengan `=`, `>`, `<` sehingga harus menghasilkan **tepat satu baris dan satu kolom**. Lebih dari satu baris menimbulkan `ORA-01427`, nol baris menghasilkan NULL.

##### S1. Dokter dengan gaji tertinggi di seluruh klinik

```sql
SELECT d.id_dokter, d.nama, d.id_poli, d.gaji
FROM   dokter d
WHERE  d.gaji = (SELECT MAX(gaji) FROM dokter);
```

- `MAX` tanpa `GROUP BY` selalu satu baris, jadi `=` aman.
- Memakai `=` (bukan `>`) karena yang dicari nilai yang sama persis dengan maksimum. Bila beberapa dokter berbagi gaji maksimum, semuanya tampil.
- Diharapkan D070 (25.000.000). Hasil aktual: [isi].

##### S2. Selisih gaji dokter P04 terhadap rata-rata klinik (subquery skalar tak berkorelasi di SELECT)

```sql
SELECT d.id_dokter, d.nama, d.gaji,
       ROUND(d.gaji - (SELECT AVG(gaji) FROM dokter), 0) AS selisih_dari_rata_klinik
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D061' AND 'D080'
ORDER  BY selisih_dari_rata_klinik DESC, d.id_dokter
FETCH FIRST 5 ROWS ONLY;
```

- Subquery di daftar SELECT tidak merujuk query luar, jadi dievaluasi sekali lalu dipakai ulang di tiap baris.
- Selisih negatif berarti di bawah rata-rata. Seluruh D061-D080 diperkirakan positif karena gaji P04 manual 18,8-25 juta. Hasil aktual: [isi].

##### S3. Dokter manual bergaji tertinggi di setiap poli (perbaikan ORA-01427 dengan pairwise)

```sql
-- Bentuk berikut GAGAL dengan ORA-01427, subquery menghasilkan satu baris per poli:
--   SELECT nama FROM dokter WHERE gaji = (SELECT MAX(gaji) FROM dokter GROUP BY id_poli)
SELECT d.id_poli, d.id_dokter, d.nama, d.gaji
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
  AND  (d.id_poli, d.gaji) IN (SELECT id_poli, MAX(gaji)
                               FROM   dokter
                               WHERE  id_dokter BETWEEN 'D001' AND 'D100'
                               GROUP  BY id_poli)
ORDER  BY d.id_poli;
```

- Dengan `GROUP BY id_poli`, subquery menghasilkan lima baris sehingga `=` gagal. Perbaikannya membandingkan **pasangan** `(id_poli, gaji)`.
- Filter `D001-D100` ada di luar dan di dalam. Dokter bangkitan banyak yang bergaji sama (hanya 6 nilai per poli), sehingga tanpa filter hasilnya membengkak oleh seri.
- Diharapkan satu baris per poli P01-P05 kecuali ada seri gaji maksimum. Hasil aktual: [isi].

##### S4. Poli dengan kunjungan terbanyak (subquery di HAVING dengan fungsi grup bersarang)

```sql
SELECT d.id_poli, COUNT(*) AS jumlah_kunjungan
FROM   kunjungan k
JOIN   dokter d ON d.id_dokter = k.id_dokter
GROUP  BY d.id_poli
HAVING COUNT(*) = (SELECT MAX(COUNT(*))
                   FROM   kunjungan k2
                   JOIN   dokter d2 ON d2.id_dokter = k2.id_dokter
                   GROUP  BY d2.id_poli);
```

- `HAVING` menyaring **setelah** pengelompokan, jadi bisa membandingkan agregat tiap grup dengan agregat global dari subquery.
- `MAX(COUNT(*))` adalah fungsi grup bersarang khas Oracle. Subquery menghitung jumlah kunjungan per poli, lalu `MAX` mengambil yang terbesar.
- Diharapkan P01 dengan 42 kunjungan (dari distribusi bagian 6). Hasil aktual: [isi].

##### S5. Kunjungan pada tanggal terakhir yang tercatat

```sql
SELECT k.id_kunjungan, k.tgl_kunjungan, k.id_rmedis, k.id_dokter
FROM   kunjungan k
WHERE  k.tgl_kunjungan = (SELECT MAX(tgl_kunjungan) FROM kunjungan)
ORDER  BY k.id_kunjungan;
```

- Seluruh kunjungan pada tanggal maksimum ikut tampil, bukan hanya satu. Itu sebabnya `=` dipakai, bukan `FETCH FIRST 1`.
- Dari skrip, tanggal maksimum adalah 04-12-2026 (KJ2026-0011). Hasil aktual: [isi].

##### S6. Pembayaran dengan biaya di atas rata-rata biaya konsultasi

```sql
SELECT b.id_pembayaran, b.biaya_konsultasi, b.metode_bayar, b.id_kunjungan
FROM   pembayaran b
WHERE  b.biaya_konsultasi > (SELECT AVG(biaya_konsultasi) FROM pembayaran)
ORDER  BY b.biaya_konsultasi DESC, b.id_pembayaran
FETCH FIRST 10 ROWS ONLY;
```

- Pola sama dengan Q1 tetapi pada tabel transaksi. Karena tarif seragam per poli (50.000 sampai 150.000), banyak baris bernilai sama dan `ORDER BY` kedua dipakai sebagai *tie-breaker* agar 10 baris stabil.
- Hasil aktual: [isi].

#### B. Subquery baris jamak (IN, NOT IN, ANY, ALL)

**Konsep:** subquery mengembalikan banyak baris, sehingga dibandingkan dengan `IN`, `NOT IN`, `ANY`, atau `ALL`.

##### S7. Pasien yang pernah berkunjung ke Poli Gigi

```sql
SELECT ps.id_rmedis, ps.nama_depan || ' ' || ps.nama_belakang AS pasien
FROM   pasien ps
WHERE  ps.id_rmedis IN (SELECT k.id_rmedis
                        FROM   kunjungan k
                        JOIN   dokter d ON d.id_dokter = k.id_dokter
                        WHERE  d.id_poli = 'P03')
ORDER  BY ps.id_rmedis;
```

- `IN` berperan sebagai *semi-join*: seorang pasien hanya muncul sekali walaupun kunjungan ke P03 berkali-kali. Join biasa akan menggandakan baris.
- Hasil aktual: [isi].

##### S8. Pasien yang belum pernah berkunjung (NOT IN dan NOT EXISTS)

```sql
SELECT 'NOT IN' AS cara, COUNT(*) AS pasien_belum_berkunjung
FROM   pasien
WHERE  id_rmedis NOT IN (SELECT id_rmedis FROM kunjungan)
UNION ALL
SELECT 'NOT EXISTS', COUNT(*)
FROM   pasien ps
WHERE  NOT EXISTS (SELECT 1 FROM kunjungan k WHERE k.id_rmedis = ps.id_rmedis);
```

- Dua angka harus sama. `kunjungan.id_rmedis` berstatus NOT NULL sehingga `NOT IN` kebetulan aman. Bila kolom itu pernah dibuat nullable, hasil `NOT IN` bisa menjadi nol baris (lihat S10).
- Hasil aktual: [isi].

##### S9. Obat yang harganya melebihi semua obat berbentuk sachet (`> ALL` dan `> ANY`)

```sql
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
```

- Obat sachet hanya OB029 (2.500) dan OB030 (3.000). `> ALL` berarti lebih mahal dari 3.000, `> ANY` berarti lebih mahal dari 2.500. Baris pertama dan ketiga harus sama.
- Subquery kosong: `> ALL` bernilai TRUE untuk semua baris, `> ANY` FALSE. Jika `'sachet'` salah ketik, baris pertama diam-diam menghitung semua obat.
- Hasil aktual: [isi].

##### S10. Jebakan NULL pada NOT IN

```sql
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
```

- `x NOT IN (a, b, NULL)` setara `x <> a AND x <> b AND x <> NULL`. Bagian terakhir UNKNOWN sehingga seluruh kondisi tidak pernah TRUE.
- Karena `dokter.id_poli` NOT NULL, NULL disuntikkan lewat `UNION ALL SELECT NULL FROM dual` untuk meniru kasus tabel yang kolomnya boleh NULL.
- **Diharapkan 0, 1, 1** (satu-satunya poli tanpa dokter adalah P06). Hasil aktual: [isi].

##### S11. IN, EXISTS, dan JOIN untuk pertanyaan yang sama

```sql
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
```

- "Berapa dokter yang pernah menangani kunjungan?" Tiga bentuk pertama harus sama, bentuk keempat menghitung pasangan dokter-kunjungan.
- **Diharapkan 53, 53, 53, 150** (dari data uji: 53 dokter berkunjungan, 150 kunjungan). Hasil aktual: [isi].

#### C. Subquery multi-kolom (pairwise)

##### S12. Kunjungan terakhir tiap pasien

```sql
SELECT ps.nama_depan || ' ' || ps.nama_belakang AS pasien,
       k.tgl_kunjungan, k.id_dokter
FROM   kunjungan k
JOIN   pasien ps ON ps.id_rmedis = k.id_rmedis
WHERE  (k.id_rmedis, k.tgl_kunjungan) IN (SELECT id_rmedis, MAX(tgl_kunjungan)
                                          FROM   kunjungan
                                          GROUP  BY id_rmedis)
ORDER  BY k.tgl_kunjungan DESC, pasien
FETCH FIRST 10 ROWS ONLY;
```

- Pasangan harus cocok pada baris subquery yang sama. Bila seorang pasien punya dua kunjungan pada tanggal terakhir yang sama, keduanya tampil.
- Hasil aktual: [isi].

##### S13. Berpasangan vs tidak berpasangan

```sql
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
```

- Bentuk tidak berpasangan mencocokkan kolom secara terpisah, sehingga ikut meloloskan kunjungan pasien lain yang kebetulan jatuh pada tanggal terakhir seseorang. Hitungannya **lebih besar atau sama** dengan bentuk berpasangan.
- Hasil aktual: [isi].

#### D. Subquery berkorelasi

**Konsep:** subquery merujuk kolom query luar sehingga secara logika dievaluasi **per baris luar**.

##### S14. Dokter bergaji di atas rata-rata poli-nya sendiri

```sql
SELECT d.id_poli, d.id_dokter, d.nama, d.gaji
FROM   dokter d
WHERE  d.gaji > (SELECT AVG(d2.gaji) FROM dokter d2 WHERE d2.id_poli = d.id_poli)
ORDER  BY d.gaji DESC, d.id_dokter
FETCH FIRST 10 ROWS ONLY;
```

- Berbeda dari Q1 yang membandingkan dengan rata-rata klinik, di sini pembandingnya rata-rata poli yang sama (korelasi lewat `d.id_poli`).
- Hanya ada lima nilai `id_poli` yang berbeda, sehingga Oracle dapat memakai kembali hasil subquery (*scalar subquery caching*). Alternatif analitik: `AVG(gaji) OVER (PARTITION BY id_poli)` di inline view.
- Hasil aktual: [isi].

##### S15. Pasien yang kunjungannya di atas rata-rata kunjungan per pasien

```sql
SELECT ps.id_rmedis,
       ps.nama_depan || ' ' || ps.nama_belakang AS pasien,
       COUNT(*) AS jumlah_kunjungan
FROM   kunjungan k
JOIN   pasien ps ON ps.id_rmedis = k.id_rmedis
GROUP  BY ps.id_rmedis, ps.nama_depan, ps.nama_belakang
HAVING COUNT(*) > (SELECT AVG(COUNT(*)) FROM kunjungan GROUP BY id_rmedis)
ORDER  BY jumlah_kunjungan DESC, ps.id_rmedis;
```

- Subquery menghitung kunjungan per pasien lalu merata-ratakannya (`AVG(COUNT(*))`). Pasien yang belum pernah berkunjung tidak masuk rata-rata karena tidak punya baris di `kunjungan`.
- Hasil aktual: [isi].

##### S16. Peringkat dokter: subquery berkorelasi vs `RANK()`

```sql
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
```

- "Peringkat = jumlah dokter yang kunjungannya lebih banyak dari saya, ditambah satu." Kedua kolom peringkat harus identik, termasuk perlakuan nilai seri.
- `COUNT(k.id_kunjungan)` (bukan `COUNT(*)`) agar dokter tanpa kunjungan bernilai 0.
- Diharapkan tiga dokter dengan 6 kunjungan di puncak (D022, D058, D059), semuanya peringkat 1. Hasil aktual: [isi].

##### S17. Profil tiap poliklinik dengan beberapa subquery skalar berkorelasi

```sql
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
```

- Tiap subquery harus mengembalikan satu nilai. `COUNT` himpunan kosong bernilai 0, sedangkan `SUM` himpunan kosong bernilai NULL, sehingga dibungkus `NVL`.
- P05 dan P06 tetap tampil: P05 dengan 2.020 dokter dan 0 kunjungan, P06 dengan 0 dokter. Diharapkan jumlah kunjungan P01-P04 = 42, 32, 38, 38. Hasil aktual: [isi].

##### S31. Subquery skalar di ORDER BY: dokter terurut menurut kunjungan tanpa menampilkannya

```sql
SELECT d.id_dokter, d.nama
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
ORDER  BY (SELECT COUNT(*) FROM kunjungan k WHERE k.id_dokter = d.id_dokter) DESC,
          d.id_dokter
FETCH FIRST 5 ROWS ONLY;
```

- Kunci urut boleh berupa ekspresi atau subquery yang tidak ada di daftar SELECT.
- Hasil aktual: [isi].

#### E. EXISTS, NOT EXISTS, dan pembagian relasional

##### S18. Dokter yang pernah menangani resep berisi obat mahal (harga di atas 20.000)

```sql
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
```

- `EXISTS` berhenti begitu menemukan satu baris cocok, jadi cocok untuk pertanyaan "pernah atau tidak" tanpa menghitung semuanya.
- Obat berharga di atas 20.000 antara lain OB003, OB014, OB025, OB026, OB027. Hasil aktual: [isi].

##### S19. Kunjungan tanpa pembayaran dan tanpa resep

```sql
SELECT 'Kunjungan tanpa pembayaran' AS kondisi, COUNT(*) AS jumlah
FROM   kunjungan k
WHERE  NOT EXISTS (SELECT 1 FROM pembayaran b WHERE b.id_kunjungan = k.id_kunjungan)
UNION ALL
SELECT 'Kunjungan tanpa resep', COUNT(*)
FROM   kunjungan k
WHERE  NOT EXISTS (SELECT 1 FROM resep r WHERE r.id_kunjungan = k.id_kunjungan);

SELECT k.id_kunjungan, k.tgl_kunjungan, k.id_dokter
FROM   kunjungan k
WHERE  NOT EXISTS (SELECT 1 FROM pembayaran b WHERE b.id_kunjungan = k.id_kunjungan)
ORDER  BY k.tgl_kunjungan, k.id_kunjungan
FETCH FIRST 10 ROWS ONLY;
```

- Ini mengaudit relasi 1:0..1 antara kunjungan dan pembayaran: kunjungan yang belum tercatat pembayarannya.
- **Diharapkan 27 dan 41** (150 - 123 pembayaran, 150 - 109 resep). Hasil aktual: [isi].

##### S20. Pembagian relasional: pasien yang pernah berkunjung ke semua poli yang punya kunjungan

```sql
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
```

- Dibaca: "tidak ada poli aktif yang belum pernah dikunjungi pasien ini". `NOT EXISTS` luar memeriksa daftar poli, `NOT EXISTS` dalam memeriksa kunjungan pasien pada poli itu.
- Poli aktif hanya P01-P04. Pasien anak (RM00000086-100) dirancang untuk Poli Anak, sehingga hasil **mungkin kosong**. Itu sah dan perlu dijelaskan apa adanya.
- Hasil aktual: [isi].

##### S21. Obat yang tidak pernah diresepkan

```sql
SELECT o.id_obat, o.nama_obat, o.harga
FROM   obat o
WHERE  NOT EXISTS (SELECT 1 FROM detail_resep dr WHERE dr.id_obat = o.id_obat)
ORDER  BY o.id_obat;
```

- Kandidat untuk evaluasi stok. `NOT EXISTS` dipilih karena tahan terhadap NULL (S10).
- Hasil aktual: [isi].

#### F. Inline view (subquery di FROM)

##### S22. Rata-rata kunjungan per dokter di tiap poli (dua tingkat GROUP BY)

```sql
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
```

- Dua tingkat agregasi (per dokter, lalu per poli) tidak bisa ditulis dalam satu `GROUP BY` tanpa fungsi grup bersarang.
- **Diharapkan:** 20 dokter per poli, total kunjungan 42, 32, 38, 38, 0 untuk P01-P05 (jumlahnya 150), rata-rata 2,1; 1,6; 1,9; 1,9; 0. Hasil aktual: [isi].

##### S23. Tiga dokter bergaji tertinggi per poli (top-N per grup)

```sql
SELECT id_poli, nama, gaji, urutan
FROM  (SELECT d.id_poli, d.nama, d.gaji,
              ROW_NUMBER() OVER (PARTITION BY d.id_poli
                                 ORDER BY d.gaji DESC, d.id_dokter) AS urutan
       FROM   dokter d
       WHERE  d.id_dokter BETWEEN 'D001' AND 'D100')
WHERE  urutan <= 3
ORDER  BY id_poli, urutan;
```

- Fungsi analitik tidak boleh langsung di `WHERE`, sehingga dibungkus inline view lalu disaring di luar.
- Diharapkan 15 baris (5 poli x 3). Hasil aktual: [isi].

##### S24. Pendapatan per metode bayar dan persentasenya

```sql
SELECT b.metode_bayar,
       COUNT(*)                     AS transaksi,
       SUM(b.biaya_konsultasi)      AS total,
       ROUND(100 * SUM(b.biaya_konsultasi)
                 / (SELECT SUM(biaya_konsultasi) FROM pembayaran), 1) AS persen
FROM   pembayaran b
GROUP  BY b.metode_bayar
ORDER  BY total DESC;
```

- Subquery skalar tak berkorelasi menjadi penyebut persentase, dievaluasi sekali. Alternatif: `SUM(SUM(...)) OVER ()`.
- Jumlah `transaksi` keempat metode (TUNAI, DEBIT, QRIS, BPJS) harus 123, dan jumlah kolom `persen` sekitar 100. Hasil aktual: [isi].

##### S33. Lima obat dengan jumlah resep terbanyak (top-N di inline view)

```sql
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
```

- `ORDER BY ... FETCH FIRST` di dalam inline view memotong lima baris **sebelum** join ke `obat`, sehingga join hanya memproses lima baris.
- Hasil aktual: [isi].

#### G. WITH (subquery factoring), WITH rekursif, dan CROSS APPLY

##### S25. WITH berantai: kunjungan dengan tagihan obat di atas rata-rata

```sql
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
```

- CTE pertama menghitung nilai tiap kunjungan, CTE kedua memakai CTE pertama untuk membuat pembanding global. Setiap CTE dapat dirujuk oleh CTE sesudahnya.
- `jumlah * harga` memakai harga obat saat ini (tabel tidak menyimpan harga historis), sehingga hasilnya perkiraan nilai resep.
- Hasil aktual: [isi].

##### S26. WITH rekursif: deret bulan lengkap sebagai kerangka laporan

```sql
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
```

- Bagian jangkar membuat 1 Agustus 2026, bagian rekursif menambah satu bulan sampai Desember. Daftar kolom `(awal_bulan)` wajib ditulis.
- Data kunjungan mulai September, sehingga **Agustus muncul dengan nilai 0**. `GROUP BY` biasa akan melewatkan bulan itu. Jumlah keempat bulan lain harus 150.
- Hasil aktual: [isi].

##### S27. CROSS APPLY: tiga kunjungan terakhir untuk empat pasien tersering berkunjung

```sql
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
```

- Inline view biasa tidak boleh merujuk tabel di sebelah kirinya. `CROSS APPLY` (Oracle 12c+) mengizinkannya, sehingga `FETCH FIRST 3` berlaku **per pasien**.
- Hasil aktual: [isi].

#### H. Subquery dalam DML

##### S28. Tabel kerja: CREATE TABLE AS SELECT, UPDATE multi-kolom, DELETE dengan subquery

```sql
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
```

- Seluruh DML berjalan pada tabel kerja `dokter_rekap`, jadi data utama tidak tersentuh dan tabel dihapus di akhir.
- `UPDATE ... SET (a, b) = (SELECT ...)` mengisi dua kolom dari satu subquery berkorelasi. `DELETE ... NOT IN (SELECT ...)` membuang dokter tanpa kunjungan (aman dari NULL karena `kunjungan.id_dokter` NOT NULL).
- **Diharapkan 53 dokter tersisa dengan total 150 kunjungan.** Hasil aktual: [isi].

#### I. Subquery dengan operator himpunan dan bersarang

##### S29. Pasien P03 yang tidak pernah ke P01, dan pasien yang pernah ke P01 dan P02

```sql
SELECT ps.id_rmedis, ps.nama_depan || ' ' || ps.nama_belakang AS pasien
FROM   pasien ps
WHERE  ps.id_rmedis IN (SELECT k.id_rmedis FROM kunjungan k
                        JOIN dokter d ON d.id_dokter = k.id_dokter WHERE d.id_poli = 'P03'
                        MINUS
                        SELECT k.id_rmedis FROM kunjungan k
                        JOIN dokter d ON d.id_dokter = k.id_dokter WHERE d.id_poli = 'P01')
ORDER  BY ps.id_rmedis;

SELECT ps.id_rmedis, ps.nama_depan || ' ' || ps.nama_belakang AS pasien
FROM   pasien ps
WHERE  ps.id_rmedis IN (SELECT k.id_rmedis FROM kunjungan k
                        JOIN dokter d ON d.id_dokter = k.id_dokter WHERE d.id_poli = 'P01'
                        INTERSECT
                        SELECT k.id_rmedis FROM kunjungan k
                        JOIN dokter d ON d.id_dokter = k.id_dokter WHERE d.id_poli = 'P02')
ORDER  BY ps.id_rmedis;
```

- `MINUS` menghasilkan selisih himpunan, `INTERSECT` irisan. Keduanya otomatis membuang duplikat, lalu hasilnya dipakai sebagai daftar `IN`.
- Query kedua mungkin kosong bila pasien dewasa dan anak tidak pernah tumpang tindih. Hasil aktual: [isi].

##### S30. Subquery bersarang tiga tingkat: obat yang pernah diresepkan untuk pasien tersering berkunjung

```sql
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
```

- Dibaca dari dalam ke luar: pasien tersering, lalu kunjungannya, resepnya, rincian obatnya, dan terakhir nama obat.
- Subquery baris tunggal di tingkat terdalam memakai `ORDER BY ... FETCH FIRST 1 ROW ONLY`. Di klausa WHERE, `ORDER BY` hanya sah bila disertai pembatas baris. Tanpa itu muncul `ORA-00907`.
- Hasil aktual: [isi].

#### J. Subquery skalar bernilai NULL dan MEDIAN berkorelasi

##### S32. Subquery skalar kosong menghasilkan NULL, bukan galat

```sql
SELECT (SELECT nama_poli FROM poliklinik WHERE id_poli = 'P99')                    AS poli_p99,
       NVL((SELECT nama_poli FROM poliklinik WHERE id_poli = 'P99'), '(tidak ada)') AS dengan_nvl,
       NVL2((SELECT nama_poli FROM poliklinik WHERE id_poli = 'P01'), 'ada', 'tidak ada') AS poli_p01
FROM   dual;

SELECT p.id_poli, p.nama_poli,
       NVL(TO_CHAR((SELECT MAX(k.tgl_kunjungan)
                    FROM   kunjungan k JOIN dokter d ON d.id_dokter = k.id_dokter
                    WHERE  d.id_poli = p.id_poli), 'DD/MM/YYYY'),
           'belum ada kunjungan') AS kunjungan_terakhir
FROM   poliklinik p
ORDER  BY p.id_poli;
```

- Subquery skalar yang kosong menghasilkan NULL, berbeda dengan yang mengembalikan lebih dari satu baris (`ORA-01427`).
- Hasil kedua: P05 dan P06 menampilkan "belum ada kunjungan", sedangkan P01-P04 menampilkan tanggal. Hasil aktual: [isi].

##### S34. Dokter bergaji di atas median poli-nya (MEDIAN berkorelasi)

```sql
SELECT d.id_poli, COUNT(*) AS dokter_di_atas_median
FROM   dokter d
WHERE  d.gaji > (SELECT MEDIAN(d2.gaji) FROM dokter d2 WHERE d2.id_poli = d.id_poli)
GROUP  BY d.id_poli
ORDER  BY d.id_poli;
```

- Median lebih tahan terhadap pencilan daripada rata-rata (S14). Karena gaji bangkitan hanya 6 nilai per poli dan penuh seri, jumlah dokter di atas median jauh dari separuh. Itu efek distribusi data, bukan kesalahan query.
- Hasil aktual: [isi].

---

### 7.3 Perbandingan teknik subquery

| Teknik | Dipakai di | Kapan cocok | Risiko |
|---|---|---|---|
| Baris tunggal (`=`, `>`, `<`) | Q1, Q4, S1, S2, S4-S6 | Pembanding tunggal (rata-rata, maksimum) | `ORA-01427` bila lebih dari satu baris |
| `IN` / `NOT IN` | S7, S8, S10, S11 | Cocokkan dengan himpunan nilai | `NOT IN` + NULL = hasil kosong |
| `ANY` / `ALL` | Q2, S9 | Bandingkan dengan seluruh himpunan | Subquery kosong, NULL |
| Multi-kolom (pairwise) | S3, S12, S13 | Cocokkan dua kolom sekaligus | Bentuk tidak berpasangan memberi hasil lebih banyak |
| Berkorelasi | Q3, Q5, S14-S17, S31 | Perbandingan terhadap grup yang sama | Dievaluasi per baris luar |
| `EXISTS` / `NOT EXISTS` | Q3, S18-S21 | "Pernah / tidak pernah", anti-join | Salah menaruh korelasi |
| Inline view (FROM) | Q4, S22-S24, S33 | Agregasi bertingkat, top-N | Hasilnya tidak terindeks |
| `WITH` / rekursif | S16, S25, S26 | Hasil antara dipakai ulang, deret bulan | Rekursi tanpa kondisi henti |
| `CROSS APPLY` | S27 | Top-N **per baris** kiri | Hanya Oracle 12c+ |
| Dalam DML | S28 | Isi atau hapus berdasarkan tabel lain | Mengubah data, gunakan tabel kerja |
| Subquery skalar | Q5, S2, S17, S24, S32 | Satu nilai tambahan per baris | Harus tepat satu baris, kosong menjadi NULL |

### 7.4 Indeks jenis subquery ke nomor query

| Jenis subquery | Query |
|---|---|
| Subquery baris tunggal | Q1, Q4, S1, S2, S4, S5, S6, S30 |
| Subquery baris jamak (IN, ANY, ALL) | Q2, S7, S8, S9, S10, S11, S29, S30 |
| Subquery multi-kolom (pairwise) | S3, S12, S13, S28 |
| Subquery berkorelasi | Q3, Q5, S14, S16, S17, S18, S19, S20, S21, S27, S28, S31, S34 |
| Subquery skalar di SELECT | Q5, S2, S16, S17, S24, S32 |
| Subquery di HAVING | S4, S15 |
| Subquery di ORDER BY | S31 |
| `EXISTS` / `NOT EXISTS` | Q3, S8, S10, S11, S18, S19, S20, S21 |
| Pembagian relasional | S20 |
| Inline view (subquery di FROM) | Q4, S22, S23, S27, S33 |
| `WITH` (subquery factoring) | S16, S25, S26 |
| `WITH` rekursif | S26 |
| `CROSS APPLY` | S27 |
| Subquery dalam DML | S28 |
| Subquery dengan `MINUS` / `INTERSECT` | S29 |
| Subquery bersarang tiga tingkat atau lebih | S30 |
| Subquery skalar kosong menjadi NULL | S32 |

### 7.5 Pengujian tambahan untuk subquery

| Kode | Yang diuji | Diharapkan | Hasil aktual |
|---|---|---|---|
| TC-08 | S11: keempat cara menghitung dokter berkunjungan | 53, 53, 53, dan 150 | [isi] |
| TC-09 | S10: jebakan NULL pada NOT IN | 0, 1, 1 | [isi] |
| TC-10 | S28: setelah DELETE, dokter tersisa dan total kunjungan | 53 dokter, 150 kunjungan | [isi] |
| TC-11 | S22: jumlah total kunjungan semua poli | 150 | [isi] |
| TC-12 | S19: kunjungan tanpa pembayaran dan tanpa resep | 27 dan 41 | [isi] |
| TC-13 | S26: jumlah kunjungan September-Desember, dan Agustus bernilai 0 | 150, dan Agustus = 0 | [isi] |
| TC-14 | S8: dua cara anti-join memberi angka sama | NOT IN = NOT EXISTS | [isi] |

### 7.6 Catatan agar README jujur dan tidak melenceng

- Jangan menyalin angka "diharapkan" tanpa menjalankan query. Jalankan, salin hasil asli ke `output/`, lalu tulis perbedaannya bila ada.
- Hasil S3, S12, dan S34 sensitif terhadap nilai gaji atau tanggal yang sama. Bila hasil asli berbeda dari perkiraan, periksa dulu apakah penyebabnya seri (*tie*) sebelum menyimpulkan query salah.
- Analisis di tiap query adalah draf. Tulis ulang dengan kata-katamu sendiri dan ubah bagian atribusi AI (bagian 15) sesuai kenyataan.
- Perbarui juga bagian 2 (isi paket: `03_query.sql` kini memuat Q1-Q5 dan S1-S34), bagian 3 (hasil diharapkan skrip 03), dan bagian 16 (daftar isian: tambahkan hasil aktual S1-S34 dan TC-08 sampai TC-14).

## 8. View (`04_view.sql`)

| View | Tujuan | Isi | Updatable? |
|---|---|---|---|
| `v_dokter_publik` | **Keamanan**: menyembunyikan `gaji` | id_dokter, no_sip, nama, spesialisasi, id_poli | **Ya** (satu tabel, tanpa agregasi/DISTINCT/GROUP BY) |
| `v_ringkasan_poliklinik` | **Abstraksi**: ringkasan per poli | id_poli, nama_poli, jumlah_dokter, total_gaji, rata_gaji (`LEFT JOIN` + `GROUP BY`) | **Tidak** (join + agregasi) |

**Analisis.**

- **Keamanan.** Pengguna yang hanya diberi `SELECT` pada `v_dokter_publik` melihat daftar dokter tanpa gaji. Kolom sensitif tidak tampil dan tidak bisa ditebak karena view tidak membocorkan nama kolomnya.
- **Updatable.** Setiap baris view memetakan tepat satu baris tabel `dokter`, sehingga Oracle dapat menerjemahkan DML pada view menjadi DML pada tabel. Buktinya, `UPDATE v_dokter_publik SET spesialisasi = 'Dokter Umum (Senior)' WHERE id_dokter = 'D004'` berhasil (1 baris). Efek sampingnya, data D004 kini berbeda dari kondisi awal, sehingga untuk mengulang dari nol cukup jalankan `01` dan `02` lagi.
- **Non-updatable.** Satu baris `v_ringkasan_poliklinik` mewakili banyak baris dokter. Perintah `UPDATE v_ringkasan_poliklinik SET jumlah_dokter = 99 WHERE id_poli = 'P01'` ditolak dengan `ORA-01732: data manipulation operation not legal on this view`. Galat asli: [salin dari SQL Commands].
- **Batasan `v_dokter_publik`.** `INSERT` lewat view gagal dengan `ORA-01400` karena `gaji` NOT NULL tidak tercakup view. Lagi pula view ini tidak memakai `WITH CHECK OPTION`, sehingga pengguna yang punya hak `UPDATE` bisa memindahkan dokter ke `id_poli` lain. Bila view diberikan ke pihak lain, `WITH READ ONLY` atau `WITH CHECK OPTION` layak dipertimbangkan.
- **P06 di ringkasan.** Karena `LEFT JOIN`, P06 muncul dengan `jumlah_dokter = 0`, `total_gaji = NULL`, dan `rata_gaji = NULL` (`SUM` dan `AVG` himpunan kosong menghasilkan NULL, sedangkan `COUNT(d.id_dokter)` menghasilkan 0).
- **Nilai ringkasan diharapkan** (perkiraan, P03 sudah memuat kenaikan gaji D057):

| Poli | jumlah_dokter | rata_gaji (≈) |
|---|---:|---:|
| P01 | 2.020 | 6,79 juta |
| P02 | 2.020 | 7,83 juta |
| P03 | 2.020 | 9,56 juta |
| P04 | 2.020 | 11,76 juta |
| P05 | 2.020 | 15,02 juta |
| P06 | 0 | NULL |

**TC-05.** Selisih simetris (`A MINUS B` UNION ALL `B MINUS A`) antara isi view dan query agregasi aslinya harus menghasilkan **0 baris**, artinya view identik dengan query sumbernya. Hasil aktual: [isi].

## 9. DCL (`05_dcl.sql`)

Skrip membuat user `staf_admin`, memberi `CREATE SESSION` dan `SELECT` pada `v_dokter_publik`, lalu mencabutnya dengan `REVOKE`. Tiap perintah dibungkus blok `BEGIN ... EXCEPTION WHEN OTHERS` agar skrip tetap lanjut walaupun ditolak.

**Analisis.**

- **Prinsip hak minimum.** Staf admin hanya butuh daftar dokter, sehingga haknya dibatasi pada view yang tidak memuat gaji, bukan pada tabel `dokter`.
- **Perkiraan hasil di apex.oracle.com.** Workspace gratis umumnya tidak mengizinkan `CREATE USER` (`ORA-01031: insufficient privileges`). Bila itu terjadi, catat pesan aslinya di bawah dan nyatakan **TC-06 tidak terverifikasi**. Jangan menulis hasil yang tidak pernah muncul.
- **Perilaku yang diharapkan bila user berhasil dibuat** (uji manual setelah login sebagai `staf_admin`):

| Perintah | Diharapkan |
|---|---|
| `SELECT id_dokter, nama FROM <schema>.v_dokter_publik FETCH FIRST 3 ROWS ONLY` | Berhasil |
| `SELECT * FROM <schema>.dokter` | `ORA-00942: table or view does not exist` |
| Sesudah `REVOKE`, `SELECT` dari view | `ORA-00942` |

Oracle memakai `ORA-00942` (bukan "insufficient privileges") agar tidak membocorkan keberadaan tabel kepada pihak tanpa hak.

- **Hasil aktual `CREATE USER`:** [isi]
- **Hasil aktual GRANT/REVOKE dan uji login:** [isi atau "tidak terverifikasi karena ..."]
- Kata sandi `PasswordKuat#123` hanya untuk tugas. User dihapus dengan `DROP USER staf_admin CASCADE` di awal setiap eksekusi.

## 10. Indeks dan rencana eksekusi (`06_indeks.sql`)

| Indeks | Definisi | Tujuan |
|---|---|---|
| `idx_dokter_poli_gaji` | B-tree komposit `dokter (id_poli, gaji)` | Predikat `id_poli = ... AND gaji >= ...` (turunan Q1/Q2/Q4), agregasi per poli |
| `idx_kunjungan_id_dokter` | B-tree `kunjungan (id_dokter)` | FK yang tidak diindeks otomatis, join, Q3, Q5 |

**Uji utama:** `SELECT id_dokter, nama, gaji FROM dokter WHERE id_poli = 'P01' AND gaji >= 20000000`. Hanya **satu** baris yang cocok (D004, gaji 21.000.000) dari 10.100 dokter.

**Urutan skrip:** hapus indeks lama dan kumpulkan statistik, `EXPLAIN PLAN` sebelum indeks, buat 2 indeks, kumpulkan statistik ulang, `EXPLAIN PLAN` sesudah indeks, lalu satu rencana tambahan untuk pola Q5.

### Rencana yang diharapkan

| Tahap | Diharapkan | Rencana aktual |
|---|---|---|
| Sebelum indeks | `TABLE ACCESS FULL DOKTER` (tidak ada indeks yang cocok untuk `id_poli`/`gaji`) | [salin ke `output/rencana_sebelum.txt`] |
| Sesudah indeks | `INDEX RANGE SCAN IDX_DOKTER_POLI_GAJI` + `TABLE ACCESS BY INDEX ROWID` (TC-07) | [salin ke `output/rencana_sesudah.txt`] |
| Pola Q5 | `INDEX RANGE SCAN DOKTER_PK` (rentang `D001`-`D100`) + `SORT AGGREGATE` / `INDEX RANGE SCAN IDX_KUNJUNGAN_ID_DOKTER` per dokter | [salin] |

Bandingkan kolom **Cost**, **Rows**, dan **Bytes**, bukan hanya nama operasi.

### Analisis

1. **Mengapa indeks komposit dengan `id_poli` di depan.** Kolom berstatus kesamaan (`id_poli = 'P01'`) ditaruh di depan dan kolom rentang (`gaji >= ...`) di belakang. Oracle masuk ke blok indeks `P01`, lalu berjalan hanya sepanjang gaji ≥ 20 juta. Urutan terbalik `(gaji, id_poli)` memaksa pembacaan seluruh rentang gaji besar untuk semua poli.
2. **Selektivitas menentukan.** `id_poli = 'P01'` sendirian cocok dengan 2.020 dari 10.100 baris (20%), tidak selektif. Gabungan dengan `gaji >= 20.000.000` hanya 1 baris (0,01%). Indeks menang karena kombinasi, bukan karena satu kolom.
3. **Kemungkinan rencana tidak berubah (jujur dilaporkan).** Tabel `dokter` hanya 10.100 baris, sehingga *full scan* murah (sekitar ratusan blok). Tanpa histogram pada `gaji`, optimizer memperkirakan sebaran gaji merata antara minimum (5,5 juta) dan maksimum (25 juta), sehingga `gaji >= 20 juta` kemungkinan diperkirakan sekitar seperempat baris. Perkiraan kardinalitas ratusan baris, padahal kenyataannya 1, dapat membuat optimizer tetap memilih `TABLE ACCESS FULL`. Jika itu terjadi, **laporkan apa adanya** dan jelaskan sebabnya. Itu temuan analisis yang sah, bukan kegagalan. Dua hal yang dapat dicoba sebagai percobaan terpisah (bukan bagian skrip saat ini):
   - mengumpulkan statistik dengan histogram pada `gaji` (`METHOD_OPT => 'FOR COLUMNS SIZE 254 GAJI'`) agar optimizer tahu hanya sedikit baris yang lolos,
   - membandingkan dengan petunjuk `/*+ INDEX(dokter idx_dokter_poli_gaji) */` dan `/*+ FULL(dokter) */` untuk melihat selisih Cost.
4. **Bukan cakupan penuh.** Kolom `nama` tidak ada di indeks, sehingga setelah `INDEX RANGE SCAN` masih ada `TABLE ACCESS BY INDEX ROWID`. Indeks `(id_poli, gaji, nama)` akan *covering* (cukup baca indeks), dengan biaya indeks lebih besar.
5. **Predikat yang tidak selektif.** Untuk `gaji > rata-rata` (≈ 47% baris, hasil Q1), optimizer hampir pasti memilih *full scan*, karena ribuan akses ROWID acak lebih mahal daripada pemindaian berurutan. Indeks bukan jaminan percepatan.
6. **Efek distribusi data.** Gaji bangkitan hanya 6 nilai per poli (bagian 6), sehingga prefiks `(id_poli, gaji)` mengelompok dalam sedikit nilai berulang, dengan ratusan entri bernilai sama. Ini wajar untuk data uji dan menjadi alasan statistik atau histogram berpengaruh.
7. **Trade-off biaya tulis.** Setiap `INSERT`/`DELETE` pada `dokter` memelihara hingga tiga struktur indeks (PK, UNIQUE `no_sip`, komposit). `UPDATE gaji` atau `id_poli` memindahkan entri indeks. Penambahan 10.000 dokter di `02_dml.sql` memang lebih lambat dengan indeks aktif. Karena itu pada skrip indeks dibuat **sesudah** pemuatan data. Indeks juga memakan ruang, yang relevan pada kuota APEX.
8. **Yang tidak layak diindeks:** kolom berkardinalitas rendah (`jenis_kelamin`, `metode_bayar`), kolom CLOB (`keluhan`, `diagnosis`, `tindakan`), dan tabel kecil (`poliklinik` 6 baris, `obat` 30 baris). Untuk tabel sekecil itu, full scan lebih murah daripada indeks.
9. **Indeks otomatis dan FK.** Oracle membuat indeks untuk PK dan UNIQUE otomatis, tetapi **tidak** untuk FK. `kunjungan.id_dokter`, `kunjungan.id_rmedis`, `resep.id_kunjungan`, dan `dokter.id_poli` adalah FK tanpa indeks sendiri (yang terakhir dilayani sisi kiri indeks komposit). Tanpa indeks pada FK anak, penghapusan baris induk memindai tabel anak penuh.
10. **Statistik.** Skrip memanggil `DBMS_STATS.GATHER_TABLE_STATS` sebelum dan sesudah indeks agar optimizer memakai jumlah baris yang benar. Tanpa statistik mutakhir, rencana bisa menyesatkan.

### Ringkasan temuan indeks (3-5 kalimat)

[Isi setelah menjalankan `06_indeks.sql` dengan rencana eksekusi asli. Kerangka: (1) Sebelum indeks, rencana berupa ___ dengan Cost ___. (2) Sesudah indeks, rencana berupa ___ dengan Cost ___. (3) Predikat `id_poli='P01' AND gaji>=20.000.000` mengembalikan ___ baris dari 10.100. (4) Rencana [berubah / tidak berubah] karena ___. (5) Trade-off: ___.]

## 11. Rencana pengujian

| Kode | Yang diuji | Diharapkan | Hasil aktual |
|---|---|---|---|
| TC-01 | Pemuatan data: jumlah baris dan constraint (bagian 6) | Sesuai tabel bagian 6 | [isi] |
| TC-02 | Pelanggaran FK: `INSERT INTO kunjungan ... 'DTIDAKADA'` | `ORA-02291: integrity constraint (...KUNJUNGAN_DOKTER_FK) violated - parent key not found` | [salin galat asli di `02_dml.sql`] |
| TC-03 | Jumlah baris Q1 penuh = hitung manual (join ke AVG) | Dua angka sama (≈ 4.750) | [isi] |
| TC-04 | Poli baru tanpa dokter muncul di Q3 | P07 ikut tampil | [isi] |
| TC-05 | View identik dengan query agregasi asli | 0 baris | [isi] |
| TC-06 | Akses `staf_admin` (hanya view, bukan tabel) | View berhasil, tabel `ORA-00942` | [isi atau tidak terverifikasi] |
| TC-07 | Indeks dipakai pada predikat selektif | `INDEX RANGE SCAN` (bila optimizer memilih) | [isi] |

(Kode TC-01 tidak tertulis di skrip, sehingga definisinya di sini usulan penyelarasan.)

Uji perubahan data yang sudah ada di skrip: `UPDATE` gaji D057 naik 5% (12.500.000 menjadi 13.125.000, 1 baris), `INSERT` lalu `DELETE` OB031 (1 baris, tidak melanggar FK karena belum pernah diresepkan), dan `UPDATE` spesialisasi D004 lewat view (1 baris).

## 12. Pemecahan masalah

| Gejala | Penyebab dan solusi |
|---|---|
| `ORA-00955: name is already used` | Tabel dari percobaan lama. `01_ddl.sql` sudah menghapusnya otomatis, pastikan memakai versi terbaru dan menjalankannya dari awal. |
| `ORA-02291: parent key not found` | Urutan INSERT salah atau sebagian data induk gagal. Jalankan ulang `01` lalu `02` penuh. |
| `ORA-02292: child record found` | Mencoba menghapus baris induk (poli/dokter/obat) yang sudah dipakai anak. Hanya OB031 yang aman dihapus. |
| `ORA-01427: single-row subquery returns more than one row` | Subquery dengan `=`/`>` mengembalikan banyak baris. Pakai `ALL`/`ANY`/`IN` atau perbaiki `GROUP BY`. |
| `ORA-01536: space quota exceeded` | Kuota schema penuh. Jalankan `PURGE RECYCLEBIN;`. |
| `ORA-01031: insufficient privileges` saat `CREATE USER` | Workspace gratis tidak mengizinkan. Catat sebagai TC-06 tidak terverifikasi. |
| `ORA-01400: cannot insert NULL` pada `v_dokter_publik` | View tidak memuat `gaji` NOT NULL, wajar. Gunakan tabel dasar. |
| `ORA-01732` pada `v_ringkasan_poliklinik` | Bukan masalah, itu bukti non-updatable. |
| Skrip terpotong / error sintaks di komentar | Titik koma di dalam komentar memecah pernyataan di SQL Scripts. Ganti dengan koma. |
| `EXPLAIN PLAN` tidak menampilkan rencana | Jalankan `EXPLAIN PLAN FOR ...` dan `SELECT ... FROM TABLE(DBMS_XPLAN.DISPLAY)` di sesi yang sama. Jalankan keduanya sebagai satu skrip atau berurutan di SQL Commands. |

## 13. Status validasi dan batasan

| Item | Status |
|---|---|
| Sintaks skrip 01-06 | Ditulis sebagai Oracle baku (ANSI `DATE '...'`, `FETCH FIRST`, `CONNECT BY`, `DBMS_XPLAN`). **Belum dibuktikan dengan eksekusi** pada Oracle APEX 26.2.2 oleh penyusun README ini. |
| Angka "diharapkan" (Q1-Q5, view, jumlah baris) | Dihitung dari isi skrip. Q5 dan distribusi kunjungan dihitung manual per baris. Angka Q1 (≈ 4.750), rata-rata gaji (≈ 10,19 juta), dan rata-rata per poli adalah perkiraan, terutama karena dokter manual bergaji tepat di sekitar 10,19 juta (mis. D003 = 10,2 juta) bisa bergeser satu baris. |
| Rencana eksekusi | **Tidak diprediksi pasti.** Optimizer bisa memilih rencana berbeda (bagian 10 butir 3). |
| DCL | Bergantung hak workspace. Kemungkinan tidak terverifikasi. |

Cara melaporkan: salin hasil asli ke `output/`, ganti tiap `[isi]`, dan jangan mengubah angka agar cocok dengan README ini. Bila hasil asli berbeda dari "diharapkan", tulis perbedaannya beserta dugaan sebabnya, itu justru nilai tambah analisis.

Kekeliruan di komentar skrip yang perlu dirapikan agar konsisten dengan README ini:

- `06_indeks.sql`: komentar "membaca ~10.030 baris" seharusnya **10.100** (100 manual + 10.000 bangkitan).
- `02_dml.sql` / `03_query.sql`: "sekitar seperempat dokter P01-P04 tanpa kunjungan" sebenarnya **27 dari 80** dokter manual P01-P04 (≈ 34%), atau 47 dari 100 dokter manual bila P05 ikut dihitung. Komentar "pembayaran ±85%" sebenarnya 123/150 = 82%, dan "resep ±70%" sebenarnya 109/150 = 73%.

## 14. Pemetaan berkas ke rubrik

| Kriteria | Berkas |
|---|---|
| 1. DDL, DML, DCL | `01_ddl.sql`, `02_dml.sql`, `05_dcl.sql` |
| 2. Analisis query | `03_query.sql`, `04_view.sql`, `06_indeks.sql` |
| 3. Normalisasi | `00_normalisasi.sql`, `01_ddl.sql` |

## 15. Atribusi dan penggunaan AI

Claude (Anthropic): kerangka skrip SQL 00-06, data uji, dan draf komentar analisis, serta penyusunan README ini. Saya membaca, memahami, menjalankan, dan menulis ulang komentar analisis dengan kata-kata sendiri. [Sesuaikan dengan kenyataan: sebutkan bagian mana yang benar-benar Anda tulis ulang dan hasil mana yang Anda jalankan sendiri.]

## 16. Daftar isian yang masih kosong

- [ ] Identitas (nama dan NIM) di bagian atas
- [ ] Versi database (`product_component_version`)
- [ ] Hasil aktual bagian 6 (jumlah baris dan constraint)
- [ ] Hasil aktual Q1-Q5 dan salinan `output/Q1.txt` ... `Q5.txt`
- [ ] TC-02 (galat FK asli) di `02_dml.sql`
- [ ] Galat `ORA-01732` asli di `04_view.sql` dan hasil TC-05
- [ ] Hasil DCL / TC-06 di `05_dcl.sql` (atau pernyataan tidak terverifikasi)
- [ ] Dua rencana eksekusi asli di `06_indeks.sql` dan ringkasan temuan indeks (3-5 kalimat)
- [ ] Perbaikan komentar yang keliru (bagian 13)
- [ ] Bagian atribusi AI sesuai kenyataan

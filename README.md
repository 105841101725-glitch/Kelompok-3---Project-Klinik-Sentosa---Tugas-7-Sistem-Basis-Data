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

## 7. Daftar query dan analisis (`03_query.sql`)

| Q | Kebutuhan | Jenis subquery | Poin utama |
|---|---|---|---|
| Q1 | Dokter bergaji di atas rata-rata (10 teratas) | Baris tunggal di WHERE, independen | Jebakan ORA-01427 |
| Q2 | Dokter bergaji melebihi **semua** dokter P02 | Baris jamak, `> ALL` | ALL vs ANY, subquery kosong |
| Q3 | Poli tanpa kunjungan | Berkorelasi, `NOT EXISTS` | Jebakan `NOT IN` dengan NULL |
| Q4 | Poli dengan rata-rata gaji di atas rata-rata klinik | Inline view di FROM + subquery di WHERE | Agregasi dua tingkat |
| Q5 | Dokter beserta jumlah kunjungan (0 bila tidak ada) | Skalar berkorelasi di SELECT | `COUNT` himpunan kosong = 0 |

### Q1. Dokter bergaji di atas rata-rata

```sql
SELECT d.id_dokter, d.nama, d.gaji
FROM   dokter d
WHERE  d.gaji > (SELECT AVG(gaji) FROM dokter)
ORDER  BY d.gaji DESC, d.id_dokter
FETCH FIRST 10 ROWS ONLY;
```

**Dekomposisi.** (1) Subquery menghitung `AVG(gaji)` semua dokter menjadi satu angka. (2) Query luar menyaring `gaji > angka itu`, mengurutkan, lalu memotong 10 baris.

**Analisis.**

- Subquery **independen**: tidak merujuk kolom query luar, jadi dievaluasi **satu kali** lalu hasilnya dipakai sebagai konstanta.
- Operator `>` aman karena `AVG` tanpa `GROUP BY` selalu menghasilkan **tepat satu baris**. Bila subquery dibuat `GROUP BY id_poli`, hasilnya lima baris dan Oracle melempar `ORA-01427: single-row subquery returns more than one row`.
- `ORDER BY d.gaji DESC, d.id_dokter` memakai kunci kedua sebagai *tie-breaker*, sehingga urutan 10 baris deterministik walaupun banyak dokter bergaji sama (gaji bangkitan hanya 6 nilai per poli). Tanpa tie-breaker, `FETCH FIRST` pada nilai seri bisa memberi baris berbeda tiap eksekusi.
- `FETCH FIRST 10 ROWS ONLY` (Oracle 12c+) menggantikan pola lama `ROWNUM`. Operasi sortir seluruh baris yang lolos filter tetap terjadi, hanya hasilnya dipotong.
- `AVG` mengabaikan NULL. Di sini kolom `gaji` NOT NULL, sehingga rata-rata dihitung atas semua 10.100 dokter.

**Hasil diharapkan.** 10 baris, urut gaji menurun: D070 (25.000.000), D071 (24.900.000), D068, D072, D076, D064, D065, D075, D067, D073 (23.500.000). Jumlah baris Q1 tanpa `FETCH FIRST` (kolom `jumlah_q1`): sekitar **4.750**, perkiraan dari rata-rata ≈ 10,19 juta. Hasil aktual: [isi].

**Pemeriksaan TC-03.** Kueri kedua membandingkan `jumlah_q1` dengan `jumlah_manual` (join ke tabel satu baris berisi rata-rata). Keduanya harus **sama** karena subquery dan join menyatakan hal yang sama. Hasil aktual: [isi].

**Kemungkinan bentuk lain:** `CROSS JOIN` ke `(SELECT AVG(gaji) rata FROM dokter)` atau fungsi analitik `AVG(gaji) OVER ()` di inline view. Bentuk analitik membaca tabel sekali tetapi harus dibungkus subquery agar bisa difilter.

### Q2. Gaji melebihi semua dokter Poli Anak

```sql
SELECT d.id_dokter, d.nama, d.id_poli, d.gaji
FROM   dokter d
WHERE  d.gaji > ALL (SELECT gaji FROM dokter WHERE id_poli = 'P02')
ORDER  BY d.gaji DESC;
```

**Dekomposisi.** (1) Subquery mengambil seluruh gaji dokter P02 (2.020 nilai, banyak baris). (2) Query luar hanya meloloskan dokter yang gajinya lebih besar daripada **setiap** nilai itu.

**Analisis.**

- `> ALL` setara `> (SELECT MAX(gaji) ...)`. Gaji tertinggi P02 adalah 18.000.000 (D030), sehingga hasilnya adalah semua dokter dengan gaji **di atas 18.000.000**. Bentuk `MAX` biasanya lebih cepat dibaca optimizer.
- `> ANY` setara `> MIN`: lebih besar dari **minimal satu** nilai. Dengan gaji terendah P02 sekitar 6,5 juta, `> ANY` meloloskan hampir seluruh dokter. Perbedaannya mencolok, sehingga operator ini perlu dipilih sadar.
- **Subquery kosong:** `> ALL` pada himpunan kosong bernilai TRUE untuk semua baris, sedangkan `> ANY` bernilai FALSE. Bila `'P02'` salah ketik, Q2 diam-diam mengembalikan **semua** dokter.
- **NULL:** bila subquery memuat NULL, `> ALL` menjadi UNKNOWN dan tidak ada baris yang lolos. Di sini `gaji` NOT NULL sehingga aman.
- `ORDER BY d.gaji DESC` tanpa tie-breaker. Dua dokter bergaji 18.800.000 (D061 dan D077) tampil di ujung dengan urutan yang tidak dijamin. Penambahan `, d.id_dokter` akan membuatnya stabil.
- **Performa:** subquery independen dievaluasi sekali. Indeks komposit `(id_poli, gaji)` dari `06_indeks.sql` memungkinkan Oracle mengambil nilai gaji P02 dari indeks tanpa membaca tabel.

**Hasil diharapkan.** **21 baris**: 20 dokter P04 (semuanya ≥ 18.800.000) dan D004 dari P01 (21.000.000). D070 di puncak. Tidak ada dokter bangkitan karena gaji bangkitan maksimum hanya 16,3 juta. Hasil aktual: [isi].

### Q3. Poliklinik tanpa kunjungan

```sql
SELECT p.id_poli, p.nama_poli
FROM   poliklinik p
WHERE  NOT EXISTS (SELECT 1
                   FROM   dokter d JOIN kunjungan k ON k.id_dokter = d.id_dokter
                   WHERE  d.id_poli = p.id_poli)
ORDER  BY p.id_poli;
```

**Dekomposisi.** (1) Untuk tiap baris `poliklinik`, subquery mencari pasangan dokter-kunjungan di poli itu. (2) `NOT EXISTS` meloloskan poli yang pencariannya kosong.

**Analisis.**

- Subquery **berkorelasi** (merujuk `p.id_poli`), jadi secara logika dievaluasi per baris poli. Hanya ada 6 poli sehingga murah. Oracle biasanya mengubahnya menjadi *anti-join*.
- **Mengapa `NOT EXISTS`:** `NOT IN (SELECT ...)` menghasilkan nol baris bila subquery mengembalikan satu saja NULL. `NOT EXISTS` tidak terpengaruh NULL. Di skema ini `id_poli` di `dokter` NOT NULL sehingga `NOT IN` kebetulan aman, tetapi `NOT EXISTS` lebih tahan terhadap perubahan skema.
- `SELECT 1` hanyalah konvensi, karena yang diuji adalah ada atau tidaknya baris, bukan isi kolom.
- **Dua alasan poli bisa lolos:** P05 punya dokter tetapi tidak ada satu pun yang pernah dikunjungi, sedangkan P06 tidak punya dokter sama sekali. `NOT EXISTS` menangani keduanya dengan satu kondisi. Bentuk `INNER JOIN` dokter-kunjungan tidak akan pernah menampilkan keduanya, karena inner join hanya menampilkan yang berpasangan.
- **Bentuk setara:** `LEFT JOIN ... WHERE k.id_kunjungan IS NULL` dengan rantai `poliklinik -> dokter -> kunjungan` dan `GROUP BY` untuk menghilangkan duplikat. Hasilnya sama tetapi lebih panjang.
- **Performa:** indeks `kunjungan(id_dokter)` dan `dokter(id_poli)` (yang terakhir dilayani sisi kiri indeks komposit) membantu pencarian dalam subquery.

**Hasil diharapkan.** **2 baris**: P05 Poli Mata dan P06 Poli THT. Hasil aktual: [isi].

**Uji TC-04.** Setelah `INSERT INTO poliklinik VALUES ('P07','Poli Baru')`, jalankan Q3 lagi. P07 harus ikut muncul, lalu `ROLLBACK` atau `DELETE`. Ini membuktikan poli baru bisa dicatat sebelum ada dokter, yaitu anomali insert yang hilang setelah normalisasi. Hasil aktual: [isi].

### Q4. Poliklinik dengan rata-rata gaji di atas rata-rata klinik

```sql
SELECT p.nama_poli, r.jumlah_dokter, ROUND(r.rata_gaji,2) AS rata_gaji
FROM   (SELECT id_poli, COUNT(*) AS jumlah_dokter, AVG(gaji) AS rata_gaji
        FROM   dokter GROUP BY id_poli) r
JOIN   poliklinik p ON p.id_poli = r.id_poli
WHERE  r.rata_gaji > (SELECT AVG(gaji) FROM dokter)
ORDER  BY r.rata_gaji DESC;
```

**Dekomposisi.** (1) Inline view `r` menghitung jumlah dan rata-rata gaji per poli. (2) `JOIN poliklinik` menambahkan nama. (3) Subquery di `WHERE` memberi pembanding global. Tiga langkah ini ditulis sebagai satu pernyataan tanpa menyalin angka rata-rata secara manual.

**Analisis.**

- Ada dua level agregasi: `GROUP BY id_poli` (per poli) dan `AVG` tanpa GROUP BY (global). Keduanya digabung tanpa tabel sementara.
- **Rata-rata global adalah rata-rata semua dokter, bukan rata-rata dari rata-rata poli.** Poli yang banyak dokternya berbobot lebih besar. Karena tiap poli punya jumlah dokter hampir sama (2.020), selisihnya kecil di sini, tetapi pada data yang tidak seimbang hasilnya bisa berbeda. Pilihan ini perlu dinyatakan jelas.
- **Poli tanpa dokter (P06) tidak muncul**, karena inline view hanya berisi poli yang punya baris di `dokter` dan perbandingannya `> rata-rata` tidak akan lolos untuk NULL. Ini sesuai pertanyaan, dan berbeda dengan `v_ringkasan_poliklinik` yang menampilkan P06 lewat `LEFT JOIN`.
- **Bentuk alternatif tanpa inline view:** `GROUP BY id_poli HAVING AVG(gaji) > (SELECT AVG(gaji) FROM dokter)`, lalu `JOIN` nama. Hasilnya setara. Inline view dipilih agar agregasi dan penyaringan terpisah dan mudah dibaca.
- **Performa:** satu kali `GROUP BY id_poli` atas 10.100 baris. Indeks komposit `(id_poli, gaji)` mencakup kedua kolom yang dibutuhkan, sehingga agregasi dapat dibaca dari indeks saja (*index fast full scan*) tanpa menyentuh tabel. Rata-rata global dihitung satu kali.

**Hasil diharapkan.** **2 baris** (perkiraan dari rumus data): P05 Poli Mata (≈ 2.020 dokter, rata-rata ≈ 15,0 juta) dan P04 Poli Penyakit Dalam (≈ 2.020 dokter, rata-rata ≈ 11,8 juta). P01-P03 tidak muncul (rata-rata ≈ 6,8; 7,8; 9,6 juta, semuanya di bawah ≈ 10,19 juta). Hasil aktual: [isi].

### Q5. Dokter beserta jumlah kunjungan

```sql
SELECT d.nama AS nama_dokter,
       (SELECT COUNT(*) FROM kunjungan k WHERE k.id_dokter = d.id_dokter) AS jumlah_kunjungan
FROM   dokter d
WHERE  d.id_dokter BETWEEN 'D001' AND 'D100'
ORDER  BY jumlah_kunjungan DESC, d.nama;
```

**Dekomposisi.** (1) Untuk tiap dokter manual, subquery skalar menghitung kunjungannya. (2) Hasil diurutkan dari yang terbanyak.

**Analisis.**

- **Subquery skalar berkorelasi di `SELECT`**, harus mengembalikan tepat satu nilai. `COUNT(*)` pada himpunan kosong menghasilkan **0, bukan NULL**, sehingga dokter tanpa kunjungan otomatis tampil 0 tanpa `LEFT JOIN` dan tanpa `NVL`.
- **Mengapa filter `BETWEEN 'D001' AND 'D100'`:** perbandingan teks urut leksikografis. Id bangkitan `DG00001` ... `DG10000` lebih besar dari `'D100'` (karakter kedua 'G' > '1'), sehingga hanya 100 dokter manual yang lolos, bukan 10.100 baris. Tanpa filter ini, hasil memuat 10.000 baris bernilai 0.
- **Performa:** subquery dijalankan sekali per baris dokter (100 kali). Tanpa indeks, tiap eksekusi memindai seluruh tabel `kunjungan` (150 baris, murah). Tabel besar membuat pola ini lambat, sehingga `idx_kunjungan_id_dokter` dibuat di `06_indeks.sql`. Oracle juga menyimpan hasil subquery skalar pada nilai korelasi yang sama (*scalar subquery caching*), tetapi bukan untuk menggantikan indeks.
- **Alternatif yang setara:** `LEFT JOIN kunjungan k ON k.id_dokter = d.id_dokter` lalu `GROUP BY d.id_dokter, d.nama` dengan `COUNT(k.id_kunjungan)`. Pakai `COUNT(k.id_kunjungan)`, **bukan** `COUNT(*)`, karena `COUNT(*)` menghitung baris hasil join yang minimal bernilai 1 untuk dokter tanpa kunjungan. `GROUP BY` memakai `id_dokter`, bukan hanya `nama`, agar dokter bernama sama tidak tergabung. Pada data besar, join + group sering lebih efisien daripada subquery per baris.
- **Urutan seri:** `jumlah_kunjungan DESC, d.nama` bergantung pada pengurutan teks sesi (biasanya biner). Dengan pengurutan biner, `dr. Eko Wijaya, Sp.A` mendahului `drg. ...`.

**Hasil diharapkan** (hasil hitungan manual dari 150 baris kunjungan):

| Jumlah kunjungan | Jumlah dokter | Contoh |
|---:|---:|---|
| 6 | 3 | D022 dr. Eko Wijaya Sp.A, D058 drg. Gilang Hakim, D059 drg. Nur Gunawan |
| 5 | 3 | D013, D038, D065 |
| 4 | 11 | |
| 3 | 13 | |
| 2 | 11 | |
| 1 | 12 | |
| 0 | **47** | |

Total: 100 baris, 53 dokter berkunjungan, total kunjungan 150. Hasil aktual: [isi].

### Perbandingan teknik subquery

| Teknik | Dipakai di | Kapan cocok | Risiko |
|---|---|---|---|
| Baris tunggal (`=`, `>`) | Q1, Q4 | Pembanding tunggal (rata-rata, maks) | ORA-01427 bila >1 baris |
| Baris jamak (`ALL`/`ANY`/`IN`) | Q2 | Bandingkan dengan himpunan | Himpunan kosong (ALL TRUE) dan NULL |
| Berkorelasi `NOT EXISTS` | Q3 | "Tidak punya pasangan" | Dievaluasi per baris luar |
| Inline view (FROM) | Q4 | Agregasi bertingkat | Hasilnya tidak terindeks |
| Skalar di SELECT | Q5 | Satu nilai tambahan per baris | Satu eksekusi per baris, harus 1 baris |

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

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

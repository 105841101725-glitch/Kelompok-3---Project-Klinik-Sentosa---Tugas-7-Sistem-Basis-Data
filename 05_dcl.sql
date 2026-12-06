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

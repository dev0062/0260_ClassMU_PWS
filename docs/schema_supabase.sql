--
-- PostgreSQL database dump
--



-- Dumped from database version 18.6
-- Dumped by pg_dump version 18.6

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SET search_path TO public;
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: public; Type: SCHEMA; Schema: -; Owner: -
--



--
-- Name: SCHEMA public; Type: COMMENT; Schema: -; Owner: -
--



--
-- Name: fn_mark_broadcast_edited(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_mark_broadcast_edited() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF (NEW.judul IS DISTINCT FROM OLD.judul)
       OR (NEW.isi_pesan IS DISTINCT FROM OLD.isi_pesan)
       OR (NEW.kategori IS DISTINCT FROM OLD.kategori)
       OR (NEW.attachment_uri IS DISTINCT FROM OLD.attachment_uri) THEN
        NEW.updated_at := CURRENT_TIMESTAMP;
    END IF;
    RETURN NEW;
END;
$$;


--
-- Name: fn_prevent_delete_mahasiswa(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_prevent_delete_mahasiswa() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    RAISE EXCEPTION 'Data mahasiswa (%) tidak boleh dihapus dari sistem.', OLD.nim;
END;
$$;


--
-- Name: fn_trim_users(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_trim_users() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.username := btrim(NEW.username);
    RETURN NEW;
END;
$$;


--
-- Name: fn_validate_broadcast_pengampu(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_validate_broadcast_pengampu() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
      DECLARE
          v_pengampu_nidn VARCHAR(10);
          v_is_active     BOOLEAN;
          v_has_class     BOOLEAN;
      BEGIN
          SELECT u.is_active
          INTO v_is_active
          FROM dosen d
          JOIN users u ON u.username = d.username
          WHERE d.nidn = NEW.nidn;

          IF v_is_active IS DISTINCT FROM TRUE THEN
              RAISE EXCEPTION 'Akun dosen dengan NIDN % berstatus nonaktif dan tidak dapat mengirim broadcast.', NEW.nidn;
          END IF;

          SELECT nidn INTO v_pengampu_nidn
          FROM matakuliah
          WHERE kodemk = NEW.kodemk;

          IF NEW.nidn IS DISTINCT FROM v_pengampu_nidn THEN
              RAISE EXCEPTION 'Dosen dengan NIDN % bukan pengampu mata kuliah %.', NEW.nidn, NEW.kodemk;
          END IF;

          NEW.kelas := upper(btrim(COALESCE(NEW.kelas, '')));
          IF NEW.kelas = '' OR NEW.kelas = 'ALL' THEN
              RAISE EXCEPTION 'Kelas tujuan wajib dipilih secara spesifik (tidak boleh Semua Kelas).';
          END IF;

          SELECT EXISTS (
              SELECT 1 FROM krs
              WHERE kodemk = NEW.kodemk AND upper(kelas) = NEW.kelas
          ) INTO v_has_class;

          IF NOT v_has_class THEN
              RAISE EXCEPTION 'Dosen tidak mengampu kelas % pada mata kuliah %.', NEW.kelas, NEW.kodemk;
          END IF;

          RETURN NEW;
      END;
      $$;


--
-- Name: fn_validate_role_profile(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_validate_role_profile() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_status VARCHAR(10);
BEGIN
    SELECT status INTO v_status FROM users WHERE username = NEW.username;

    IF TG_TABLE_NAME = 'admin' THEN
        IF v_status IS DISTINCT FROM 'admin' THEN
            RAISE EXCEPTION 'Pelanggaran SRS: username % berstatus %, bukan admin', NEW.username, v_status;
        END IF;
        NEW.nik := btrim(NEW.nik);
        NEW.email := lower(btrim(NEW.email));

    ELSIF TG_TABLE_NAME = 'dosen' THEN
        IF v_status IS DISTINCT FROM 'dosen' THEN
            RAISE EXCEPTION 'Pelanggaran SRS: username % berstatus %, bukan dosen', NEW.username, v_status;
        END IF;
        NEW.nidn := btrim(NEW.nidn);
        NEW.email := lower(btrim(NEW.email));

    ELSIF TG_TABLE_NAME = 'mahasiswa' THEN
        IF v_status IS DISTINCT FROM 'mhs' THEN
            RAISE EXCEPTION 'Pelanggaran SRS: username % berstatus %, bukan mhs', NEW.username, v_status;
        END IF;
        NEW.nim := btrim(NEW.nim);
        NEW.email := lower(btrim(NEW.email));
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: sp_kirim_broadcast(character varying, character varying, character varying, text, character varying, character varying); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_kirim_broadcast(IN p_nidn character varying, IN p_kodemk character varying, IN p_judul character varying, IN p_isi_pesan text, IN p_kategori character varying, IN p_kelas character varying)
    LANGUAGE plpgsql
    AS $$
      BEGIN
          INSERT INTO infobroadcast (nidn, kodemk, judul, isi_pesan, kategori, kelas)
          VALUES (p_nidn, p_kodemk, p_judul, p_isi_pesan, p_kategori, upper(btrim(p_kelas)));
      END;
      $$;


--
-- Name: sp_nonaktifkan_mahasiswa(character varying); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_nonaktifkan_mahasiswa(IN p_nim character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE users u
    SET is_active = FALSE
    FROM mahasiswa m
    WHERE m.username = u.username
      AND m.nim = p_nim;
END;
$$;


--
-- Name: sp_nonaktifkan_user(character varying); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_nonaktifkan_user(IN p_username character varying)
    LANGUAGE plpgsql
    AS $$
    BEGIN
        UPDATE users
        SET is_active = FALSE
        WHERE username = p_username;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Akun dengan username % tidak ditemukan.', p_username;
        END IF;
    END;
    $$;


--
-- Name: sp_tambah_dosen(character varying, character varying, character varying, character varying, character varying); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_tambah_dosen(IN p_username character varying, IN p_pass character varying, IN p_nidn character varying, IN p_namadosen character varying, IN p_email character varying)
    LANGUAGE plpgsql
    AS $$
    BEGIN
        INSERT INTO users (username, pass, status, is_active)
        VALUES (p_username, p_pass, 'dosen', TRUE);

        INSERT INTO dosen (nidn, username, namadosen, email)
        VALUES (p_nidn, p_username, p_namadosen, p_email);
    END;
    $$;


--
-- Name: sp_tambah_mahasiswa(character varying, character varying, character varying, character varying, character varying); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_tambah_mahasiswa(IN p_username character varying, IN p_pass character varying, IN p_nim character varying, IN p_namamhs character varying, IN p_email character varying)
    LANGUAGE plpgsql
    AS $$
    BEGIN
        INSERT INTO users (username, pass, status, is_active)
        VALUES (p_username, p_pass, 'mhs', TRUE);

        INSERT INTO mahasiswa (nim, username, namamhs, email)
        VALUES (p_nim, p_username, p_namamhs, p_email);
    END;
    $$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: admin; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.admin (
    nik character varying(16) NOT NULL,
    username character varying(50) NOT NULL,
    namaadmin character varying(50) NOT NULL,
    email character varying(50) NOT NULL,
    CONSTRAINT chk_admin_email_format CHECK (((email)::text ~* '^[A-Za-z0-9._%+-]+@(mail\.)?umy\.ac\.id$'::text)),
    CONSTRAINT chk_admin_nama_letters CHECK ((((namaadmin)::text !~ '[0-9]'::text) AND ((namaadmin)::text ~ '^[[:alpha:]][[:alpha:][:space:].,''’-]{1,49}$'::text) AND ((namaadmin)::text ~ '[[:alpha:]].*[[:alpha:]]'::text))),
    CONSTRAINT chk_admin_nama_not_blank CHECK ((btrim((namaadmin)::text) <> ''::text)),
    CONSTRAINT chk_admin_nik_digits CHECK (((nik)::text ~ '^[0-9]{16}$'::text)),
    CONSTRAINT chk_admin_nik_not_blank CHECK ((btrim((nik)::text) <> ''::text))
);


--
-- Name: dosen; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.dosen (
    nidn character varying(10) NOT NULL,
    username character varying(50) NOT NULL,
    namadosen character varying(50) NOT NULL,
    email character varying(50) NOT NULL,
    CONSTRAINT chk_dosen_email_format CHECK (((email)::text ~* '^[A-Za-z0-9._%+-]+@mail\.umy\.ac\.id$'::text)),
    CONSTRAINT chk_dosen_nama_letters CHECK ((((namadosen)::text !~ '[0-9]'::text) AND ((namadosen)::text ~ '^[[:alpha:]][[:alpha:][:space:].,''’-]{1,49}$'::text) AND ((namadosen)::text ~ '[[:alpha:]].*[[:alpha:]]'::text))),
    CONSTRAINT chk_dosen_nama_not_blank CHECK ((btrim((namadosen)::text) <> ''::text)),
    CONSTRAINT chk_dosen_nidn_digits CHECK (((nidn)::text ~ '^[0-9]{10}$'::text)),
    CONSTRAINT chk_dosen_nidn_not_blank CHECK ((btrim((nidn)::text) <> ''::text))
);


--
-- Name: infobroadcast; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.infobroadcast (
    broadcastid integer NOT NULL,
    nidn character varying(10) NOT NULL,
    kodemk character varying(10) NOT NULL,
    judul character varying(100) NOT NULL,
    isi_pesan text NOT NULL,
    kategori character varying(15) NOT NULL,
    attachment_uri text,
    attachment_name character varying(255),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    kelas character varying(5) NOT NULL,
    CONSTRAINT chk_broadcast_isi_len CHECK (((char_length(btrim(isi_pesan)) >= 1) AND (char_length(btrim(isi_pesan)) <= 1000))),
    CONSTRAINT chk_broadcast_judul_len CHECK (((char_length(btrim((judul)::text)) >= 1) AND (char_length(btrim((judul)::text)) <= 100))),
    CONSTRAINT chk_broadcast_kategori CHECK (((kategori)::text = ANY ((ARRAY['JADWAL'::character varying, 'TUGAS'::character varying, 'RUANGAN'::character varying, 'UMUM'::character varying])::text[]))),
    CONSTRAINT chk_broadcast_kelas_format CHECK (((kelas)::text ~ '^[A-Z]{1,2}$'::text)),
    CONSTRAINT chk_broadcast_kelas_not_blank CHECK ((btrim((kelas)::text) <> ''::text)),
    CONSTRAINT chk_broadcast_updated_valid CHECK (((updated_at IS NULL) OR (updated_at >= created_at)))
);


--
-- Name: infobroadcast_broadcastid_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.infobroadcast ALTER COLUMN broadcastid ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.infobroadcast_broadcastid_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: krs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.krs (
    krsid integer NOT NULL,
    nim character varying(11) NOT NULL,
    kodemk character varying(10) NOT NULL,
    kelas character varying(2) NOT NULL,
    CONSTRAINT chk_krs_kelas_not_blank CHECK ((btrim((kelas)::text) <> ''::text))
);


--
-- Name: krs_krsid_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.krs ALTER COLUMN krsid ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.krs_krsid_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: mahasiswa; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.mahasiswa (
    nim character varying(11) NOT NULL,
    username character varying(50) NOT NULL,
    namamhs character varying(50) NOT NULL,
    email character varying(50) NOT NULL,
    fcm_token character varying(255),
    CONSTRAINT chk_mhs_email_format CHECK (((email)::text ~* '^[A-Za-z0-9._%+-]+\.[A-Za-z]+\d{2}@mail\.umy\.ac\.id$'::text)),
    CONSTRAINT chk_mhs_nama_letters CHECK ((((namamhs)::text !~ '[0-9]'::text) AND ((namamhs)::text ~ '^[[:alpha:]][[:alpha:][:space:].,''’-]{1,49}$'::text) AND ((namamhs)::text ~ '[[:alpha:]].*[[:alpha:]]'::text))),
    CONSTRAINT chk_mhs_nama_not_blank CHECK ((btrim((namamhs)::text) <> ''::text)),
    CONSTRAINT chk_mhs_nim_digits CHECK (((nim)::text ~ '^[0-9]{11}$'::text)),
    CONSTRAINT chk_mhs_nim_not_blank CHECK ((btrim((nim)::text) <> ''::text))
);


--
-- Name: matakuliah; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.matakuliah (
    kodemk character varying(10) NOT NULL,
    namamk character varying(50) NOT NULL,
    nidn character varying(10) NOT NULL,
    semester character varying(2) NOT NULL,
    CONSTRAINT chk_mk_kodemk_not_blank CHECK ((btrim((kodemk)::text) <> ''::text)),
    CONSTRAINT chk_mk_namamk_not_blank CHECK ((btrim((namamk)::text) <> ''::text)),
    CONSTRAINT chk_mk_semester CHECK (((semester)::text ~ '^([1-9]|1[0-4])$'::text)),
    CONSTRAINT chk_mk_semester_not_blank CHECK ((btrim((semester)::text) <> ''::text))
);


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    username character varying(50) NOT NULL,
    pass character varying(72) NOT NULL,
    status character varying(10) NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    CONSTRAINT chk_users_pass_bcrypt CHECK ((char_length((pass)::text) >= 60)),
    CONSTRAINT chk_users_status CHECK (((status)::text = ANY ((ARRAY['admin'::character varying, 'dosen'::character varying, 'mhs'::character varying])::text[]))),
    CONSTRAINT chk_users_username_not_blank CHECK ((btrim((username)::text) <> ''::text))
);


--
-- Name: v_broadcast_lengkap; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_broadcast_lengkap AS
 SELECT b.broadcastid,
    b.judul,
    b.isi_pesan,
    b.kategori,
    b.attachment_uri,
    b.attachment_name,
    b.created_at,
    b.updated_at,
    m.kodemk,
    m.namamk,
    m.semester,
    d.nidn,
    d.namadosen,
    b.kelas
   FROM ((public.infobroadcast b
     JOIN public.matakuliah m ON (((m.kodemk)::text = (b.kodemk)::text)))
     JOIN public.dosen d ON (((d.nidn)::text = (b.nidn)::text)));


--
-- Name: v_krs_mahasiswa; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_krs_mahasiswa AS
 SELECT k.krsid,
    mhs.nim,
    mhs.namamhs,
    mk.kodemk,
    mk.namamk,
    mk.semester,
    k.kelas,
    d.nidn,
    d.namadosen
   FROM (((public.krs k
     JOIN public.mahasiswa mhs ON (((mhs.nim)::text = (k.nim)::text)))
     JOIN public.matakuliah mk ON (((mk.kodemk)::text = (k.kodemk)::text)))
     JOIN public.dosen d ON (((d.nidn)::text = (mk.nidn)::text)));


--
-- Name: v_ringkasan_user; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_ringkasan_user AS
 SELECT u.username,
    u.status,
    u.is_active,
    COALESCE(a.nik, d.nidn, m.nim) AS nomor_induk,
    COALESCE(a.namaadmin, d.namadosen, m.namamhs) AS nama_lengkap,
    COALESCE(a.email, d.email, m.email) AS email
   FROM (((public.users u
     LEFT JOIN public.admin a ON (((a.username)::text = (u.username)::text)))
     LEFT JOIN public.dosen d ON (((d.username)::text = (u.username)::text)))
     LEFT JOIN public.mahasiswa m ON (((m.username)::text = (u.username)::text)));


--
-- Name: admin admin_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin
    ADD CONSTRAINT admin_email_key UNIQUE (email);


--
-- Name: admin admin_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin
    ADD CONSTRAINT admin_pkey PRIMARY KEY (nik);


--
-- Name: admin admin_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin
    ADD CONSTRAINT admin_username_key UNIQUE (username);


--
-- Name: dosen dosen_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dosen
    ADD CONSTRAINT dosen_email_key UNIQUE (email);


--
-- Name: dosen dosen_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dosen
    ADD CONSTRAINT dosen_pkey PRIMARY KEY (nidn);


--
-- Name: dosen dosen_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dosen
    ADD CONSTRAINT dosen_username_key UNIQUE (username);


--
-- Name: infobroadcast infobroadcast_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.infobroadcast
    ADD CONSTRAINT infobroadcast_pkey PRIMARY KEY (broadcastid);


--
-- Name: krs krs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.krs
    ADD CONSTRAINT krs_pkey PRIMARY KEY (krsid);


--
-- Name: mahasiswa mahasiswa_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mahasiswa
    ADD CONSTRAINT mahasiswa_email_key UNIQUE (email);


--
-- Name: mahasiswa mahasiswa_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mahasiswa
    ADD CONSTRAINT mahasiswa_pkey PRIMARY KEY (nim);


--
-- Name: mahasiswa mahasiswa_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mahasiswa
    ADD CONSTRAINT mahasiswa_username_key UNIQUE (username);


--
-- Name: matakuliah matakuliah_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.matakuliah
    ADD CONSTRAINT matakuliah_pkey PRIMARY KEY (kodemk);


--
-- Name: krs uq_krs_nim_mk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.krs
    ADD CONSTRAINT uq_krs_nim_mk UNIQUE (nim, kodemk);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (username);


--
-- Name: idx_broadcast_kategori; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_broadcast_kategori ON public.infobroadcast USING btree (kategori);


--
-- Name: idx_broadcast_mk_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_broadcast_mk_created ON public.infobroadcast USING btree (kodemk, created_at DESC);


--
-- Name: idx_krs_kodemk; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_krs_kodemk ON public.krs USING btree (kodemk);


--
-- Name: idx_krs_nim; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_krs_nim ON public.krs USING btree (nim);


--
-- Name: idx_mk_nidn; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_mk_nidn ON public.matakuliah USING btree (nidn);


--
-- Name: uq_admin_email_lower; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_admin_email_lower ON public.admin USING btree (lower((email)::text));


--
-- Name: uq_dosen_email_lower; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_dosen_email_lower ON public.dosen USING btree (lower((email)::text));


--
-- Name: uq_mhs_email_lower; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_mhs_email_lower ON public.mahasiswa USING btree (lower((email)::text));


--
-- Name: infobroadcast trg_mark_broadcast_edited; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_mark_broadcast_edited BEFORE UPDATE ON public.infobroadcast FOR EACH ROW EXECUTE FUNCTION public.fn_mark_broadcast_edited();


--
-- Name: mahasiswa trg_prevent_delete_mahasiswa; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_prevent_delete_mahasiswa BEFORE DELETE ON public.mahasiswa FOR EACH ROW EXECUTE FUNCTION public.fn_prevent_delete_mahasiswa();


--
-- Name: users trg_trim_users; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_trim_users BEFORE INSERT OR UPDATE ON public.users FOR EACH ROW EXECUTE FUNCTION public.fn_trim_users();


--
-- Name: admin trg_validate_admin_role; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_validate_admin_role BEFORE INSERT OR UPDATE ON public.admin FOR EACH ROW EXECUTE FUNCTION public.fn_validate_role_profile();


--
-- Name: infobroadcast trg_validate_broadcast_pengampu; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_validate_broadcast_pengampu BEFORE INSERT OR UPDATE OF nidn, kodemk, kelas ON public.infobroadcast FOR EACH ROW EXECUTE FUNCTION public.fn_validate_broadcast_pengampu();


--
-- Name: dosen trg_validate_dosen_role; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_validate_dosen_role BEFORE INSERT OR UPDATE ON public.dosen FOR EACH ROW EXECUTE FUNCTION public.fn_validate_role_profile();


--
-- Name: mahasiswa trg_validate_mhs_role; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_validate_mhs_role BEFORE INSERT OR UPDATE ON public.mahasiswa FOR EACH ROW EXECUTE FUNCTION public.fn_validate_role_profile();


--
-- Name: admin fk_admin_user; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin
    ADD CONSTRAINT fk_admin_user FOREIGN KEY (username) REFERENCES public.users(username) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: infobroadcast fk_broadcast_dosen; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.infobroadcast
    ADD CONSTRAINT fk_broadcast_dosen FOREIGN KEY (nidn) REFERENCES public.dosen(nidn) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: infobroadcast fk_broadcast_mk; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.infobroadcast
    ADD CONSTRAINT fk_broadcast_mk FOREIGN KEY (kodemk) REFERENCES public.matakuliah(kodemk) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: dosen fk_dosen_user; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dosen
    ADD CONSTRAINT fk_dosen_user FOREIGN KEY (username) REFERENCES public.users(username) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: krs fk_krs_mhs; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.krs
    ADD CONSTRAINT fk_krs_mhs FOREIGN KEY (nim) REFERENCES public.mahasiswa(nim) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: krs fk_krs_mk; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.krs
    ADD CONSTRAINT fk_krs_mk FOREIGN KEY (kodemk) REFERENCES public.matakuliah(kodemk) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: mahasiswa fk_mhs_user; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.mahasiswa
    ADD CONSTRAINT fk_mhs_user FOREIGN KEY (username) REFERENCES public.users(username) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: matakuliah fk_mk_dosen; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.matakuliah
    ADD CONSTRAINT fk_mk_dosen FOREIGN KEY (nidn) REFERENCES public.dosen(nidn) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- PostgreSQL database dump complete
--

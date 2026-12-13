-- MIGRASI 13 DES 2026: HAK AKSES PER PERAN, SOAL KUIS PER PERTEMUAN, PENILAIAN DI
-- SERVER, BERKAS PER PEMILIK, CEK KATA SANDI, DAN TABEL UJIAN
-- Jalankan seluruh isi berkas ini sekali di Supabase → SQL Editor. Aman diulang.
-- Data yang ada tidak dihapus; kunci jawaban dipindah ke tabel kunci_jawaban dan soal
-- bawaan tiap praktikum ditambahkan. Pasang aplikasi versi baru bersamaan.
--
-- Isinya sama dengan bagian terkait di schema.sql; dipisah karena menjalankan ulang
-- schema.sql juga mengembalikan jadwal dan shift ke data contoh.
--
-- Setelah ini, akun baru selalu menjadi praktikan. Untuk menjadikannya asisten,
-- laboran, atau dosen, jalankan di SQL Editor:
--   UPDATE public.profiles SET role = 'aslab' WHERE identifier = 'NIM-nya';

BEGIN;

-- 0. Tabel UTS & UAS (dibuat bila belum ada)
CREATE TABLE IF NOT EXISTS public.praktikum_exams (
    id TEXT PRIMARY KEY,
    course_id TEXT NOT NULL REFERENCES public.praktikum_courses(id) ON DELETE CASCADE,
    exam_kind TEXT NOT NULL CHECK (exam_kind IN ('uts', 'uas')),
    exam_type TEXT NOT NULL CHECK (exam_type IN ('pilgan', 'project')),
    title TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    open_at TIMESTAMPTZ NOT NULL,
    close_at TIMESTAMPTZ NOT NULL,
    duration_minutes INT NOT NULL DEFAULT 60,
    max_files INT NOT NULL DEFAULT 3,
    max_file_size_mb INT NOT NULL DEFAULT 10,
    allowed_extensions JSONB NOT NULL DEFAULT '["pdf","zip","png","jpg","pptx","docx"]'::jsonb,
    allow_project_links BOOLEAN NOT NULL DEFAULT TRUE,
    questions_json JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_by TEXT NOT NULL DEFAULT 'Asisten Lab',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (course_id, exam_kind)
);

CREATE INDEX IF NOT EXISTS idx_praktikum_exams_course
    ON public.praktikum_exams(course_id, exam_kind);

CREATE TABLE IF NOT EXISTS public.exam_submissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    exam_id TEXT NOT NULL REFERENCES public.praktikum_exams(id) ON DELETE CASCADE,
    course_id TEXT NOT NULL REFERENCES public.praktikum_courses(id) ON DELETE CASCADE,
    exam_kind TEXT NOT NULL CHECK (exam_kind IN ('uts', 'uas')),
    submission_type TEXT NOT NULL CHECK (submission_type IN ('pilgan', 'project')),
    user_identifier TEXT NOT NULL,
    user_name TEXT NOT NULL,
    answers_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    correct_count INT NOT NULL DEFAULT 0,
    wrong_count INT NOT NULL DEFAULT 0,
    duration_seconds INT NOT NULL DEFAULT 0,
    project_name TEXT NOT NULL DEFAULT '',
    files_json JSONB NOT NULL DEFAULT '[]'::jsonb,
    github_url TEXT NOT NULL DEFAULT '',
    figma_url TEXT NOT NULL DEFAULT '',
    project_url TEXT NOT NULL DEFAULT '',
    note TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'submitted' CHECK (status IN ('submitted', 'graded')),
    score INT,
    feedback TEXT,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (exam_id, user_identifier)
);

CREATE INDEX IF NOT EXISTS idx_exam_submissions_exam
    ON public.exam_submissions(exam_id, updated_at DESC);

-- Kolom baru
-- Berkas dari asisten per jenis ({"modul": [...], "tugas": [...]}) dan waktu kuis (menit).
ALTER TABLE IF EXISTS public.praktikum_meetings ADD COLUMN IF NOT EXISTS lampiran_json JSONB NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE IF EXISTS public.praktikum_meetings ADD COLUMN IF NOT EXISTS kuis_durasi INT NOT NULL DEFAULT 10;
-- Jadwal rutin yang dipindah bila permintaan ini disetujui (lihat itlg_terapkan_jadwal).
ALTER TABLE IF EXISTS public.room_booking_requests ADD COLUMN IF NOT EXISTS schedule_id TEXT;
-- Tanggal presensi terakhir; presensi minggu lalu tidak ikut tampil minggu ini.
ALTER TABLE IF EXISTS public.lab_shifts ADD COLUMN IF NOT EXISTS attendance_date DATE;

-- 1. Soal kuis
-- Database lama: urutan soal unik per praktikum, sehingga kuis pertemuan baru
-- menimpa kuis pertemuan lain. Sekarang unik per pertemuan.
ALTER TABLE public.quiz_questions DROP CONSTRAINT IF EXISTS quiz_questions_course_id_position_key;
CREATE UNIQUE INDEX IF NOT EXISTS quiz_questions_per_pertemuan
    ON public.quiz_questions (course_id, meeting_number, position);

-- 2. Akun baru
-- Peran diambil dari raw_app_meta_data (hanya bisa diisi pengelola), bukan dari
-- raw_user_meta_data yang dikirim pendaftar. Tanpa isian: praktikan.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, identifier, full_name, email, role, phone)
    VALUES (
        new.id,
        COALESCE(new.raw_user_meta_data->>'identifier', split_part(new.email, '@', 1)),
        COALESCE(new.raw_user_meta_data->>'full_name', 'Pengguna Baru'),
        new.email,
        COALESCE((new.raw_app_meta_data->>'role')::user_role, 'praktikan'),
        new.raw_user_meta_data->>'phone'
    )
    ON CONFLICT (id) DO UPDATE
    SET full_name = EXCLUDED.full_name,
        identifier = EXCLUDED.identifier,
        email = EXCLUDED.email,
        role = EXCLUDED.role;
    RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 3. Hak akses
-- Membaca: semua pengguna yang sudah login. Menulis: dibatasi per peran dan per
-- pemilik baris. Tanpa login (kunci publik di APK saja) hasilnya kosong.
-- profiles diatur di BAGIAN 1 (baca publik untuk mencari email dari NIM/NIP saat login).

-- Peran & NIM/NIP pengguna yang sedang login, diambil dari profiles.
CREATE OR REPLACE FUNCTION public.itlg_role()
RETURNS TEXT LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT role::text FROM public.profiles WHERE id = auth.uid() $$;

CREATE OR REPLACE FUNCTION public.itlg_id()
RETURNS TEXT LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT identifier::text FROM public.profiles WHERE id = auth.uid() $$;

REVOKE EXECUTE ON FUNCTION public.itlg_role(), public.itlg_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.itlg_role(), public.itlg_id() TO authenticated, service_role;

-- Trigger penjaga kolom. Hanya berlaku untuk permintaan dari aplikasi
-- (current_user authenticated/anon); SQL Editor, service_role, dan RPC lolos.

-- profiles: peran dan NIM/NIP tidak bisa diubah pemiliknya sendiri.
CREATE OR REPLACE FUNCTION public.itlg_guard_profiles()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
    IF current_user IN ('authenticated', 'anon')
       AND (NEW.id, NEW.role, NEW.identifier) IS DISTINCT FROM (OLD.id, OLD.role, OLD.identifier) THEN
        RAISE EXCEPTION 'Peran dan NIM/NIP hanya bisa diubah pengelola' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END $$;

-- tugas_submissions: praktikan tidak bisa menulis nilainya.
-- Saat upsert, BEFORE INSERT tetap jalan walau barisnya sudah ada, jadi nilai
-- dibandingkan dengan baris yang tersimpan.
CREATE OR REPLACE FUNCTION public.itlg_guard_tugas()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = public AS $$
DECLARE
    v_old RECORD;
BEGIN
    IF current_user NOT IN ('authenticated', 'anon') OR public.itlg_role() <> 'praktikan' THEN
        RETURN NEW;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        v_old := OLD;
    ELSE
        SELECT * INTO v_old FROM public.tugas_submissions
        WHERE course_id = NEW.course_id AND meeting_number = NEW.meeting_number
          AND user_identifier = NEW.user_identifier;
    END IF;
    IF (TG_OP = 'UPDATE' OR NEW.score IS NOT NULL OR NEW.feedback IS NOT NULL)
       AND (NEW.score, NEW.feedback) IS DISTINCT FROM (v_old.score, v_old.feedback)
       OR (NEW.status = 'graded' AND v_old.status IS DISTINCT FROM 'graded') THEN
        RAISE EXCEPTION 'Nilai hanya bisa diisi asisten atau dosen' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END $$;

-- Presensi yang sudah "hadir" tidak bisa diganti praktikan (misalnya menjadi izin).
CREATE OR REPLACE FUNCTION public.itlg_guard_presensi()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
    IF current_user IN ('authenticated', 'anon') AND public.itlg_role() = 'praktikan'
       AND OLD.status = 'hadir' AND NEW.status <> 'hadir' THEN
        RAISE EXCEPTION 'Kehadiran yang sudah tercatat tidak bisa diubah' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END $$;

-- Setelah dosen memvalidasi nilai, pekerjaan dan presensi praktikum itu terkunci
-- untuk asisten dan praktikan. Dosen masih bisa mengubah lewat sanggahan.
CREATE OR REPLACE FUNCTION public.itlg_guard_validasi()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
    IF current_user IN ('authenticated', 'anon') AND public.itlg_role() <> 'dosen'
       AND EXISTS (SELECT 1 FROM public.grade_validations v
                   WHERE v.course_id = NEW.course_id AND v.status = 'validated') THEN
        RAISE EXCEPTION 'Nilai praktikum ini sudah divalidasi dosen' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END $$;

-- Perubahan jadwal baru berlaku saat laboran menyetujui ruangannya: jadwal rutin
-- dipindah dan pengumuman untuk praktikan diterbitkan bersamaan.
CREATE OR REPLACE FUNCTION public.itlg_terapkan_jadwal()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
    v_old  public.praktikum_schedules%ROWTYPE;
    v_hari TEXT := trim(split_part(NEW.date_label, ',', 1));
    v_idx  INT  := array_position(ARRAY['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'], trim(split_part(NEW.date_label, ',', 1))) - 1;
    v_jam  TEXT[] := regexp_split_to_array(NEW.time_range, '\s*[–-]\s*');
BEGIN
    IF NEW.schedule_id IS NULL OR NEW.status <> 'disetujui' OR OLD.status = 'disetujui' THEN
        RETURN NEW;
    END IF;
    SELECT * INTO v_old FROM public.praktikum_schedules WHERE id = NEW.schedule_id FOR UPDATE;
    IF NOT FOUND OR v_idx IS NULL OR cardinality(v_jam) < 2 THEN
        RAISE EXCEPTION 'Jadwal yang diajukan tidak bisa diterapkan' USING ERRCODE = 'P0001';
    END IF;
    UPDATE public.praktikum_schedules
    SET day_index = v_idx, day_short = v_hari, start_time = v_jam[1], end_time = v_jam[2],
        room = NEW.lab_name, updated_at = NOW()
    WHERE id = NEW.schedule_id;
    -- Jadwal mengajar asisten untuk sesi yang sama ikut pindah.
    IF to_regclass('public.lab_shifts') IS NOT NULL THEN
        UPDATE public.lab_shifts
        SET day_index = v_idx,
            day_label = regexp_replace(trim(NEW.date_label), '\s+\d{4}$', ''),
            time_range = v_jam[1] || '–' || v_jam[2] || ' WIB',
            room = NEW.lab_name, updated_at = NOW()
        WHERE day_index = v_old.day_index
          AND time_range LIKE v_old.start_time || '%'
          AND strpos(course_name, v_old.course_name) > 0;
    END IF;
    INSERT INTO public.announcements
        (course_id, category, tag, tag_red, title, body, author, old_schedule, new_schedule, room)
    VALUES (v_old.course_id, 1, 'Perubahan Jadwal', TRUE, NEW.title, NEW.reason,
            NEW.requester_name || ' • Asisten Lab', v_old.day_short || ' • ' || v_old.start_time,
            NEW.date_label || ' • ' || NEW.time_range, NEW.lab_name);
    RETURN NEW;
END $$;

-- KUNCI JAWABAN & PENILAIAN PILIHAN GANDA
-- Kunci disimpan terpisah dan tidak bisa dibaca langsung dari aplikasi. Asisten dan
-- dosen mendapatkannya lewat itlg_kunci_jawaban(); praktikan hanya untuk kuis yang
-- sudah ia kumpulkan dan ujian yang sudah ditutup. Nilai dihitung di sini, bukan di HP.

CREATE TABLE IF NOT EXISTS public.kunci_jawaban (
    ref     TEXT NOT NULL,  -- 'kuis:<course>:<pertemuan>' atau 'ujian:<id ujian>'
    nomor   INT  NOT NULL,  -- urutan soal, mulai 0
    jawaban INT  NOT NULL,
    PRIMARY KEY (ref, nomor)
);
ALTER TABLE public.kunci_jawaban ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.kunci_jawaban FROM PUBLIC, anon, authenticated;

-- Memindahkan answer_index ke kunci_jawaban saat soal kuis disimpan.
ALTER TABLE public.quiz_questions ALTER COLUMN answer_index DROP NOT NULL;

CREATE OR REPLACE FUNCTION public.itlg_simpan_kunci_kuis()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM public.kunci_jawaban
        WHERE ref = 'kuis:' || OLD.course_id || ':' || OLD.meeting_number AND nomor = OLD.position;
        RETURN OLD;
    END IF;
    IF NEW.answer_index IS NOT NULL THEN
        INSERT INTO public.kunci_jawaban (ref, nomor, jawaban)
        VALUES ('kuis:' || NEW.course_id || ':' || NEW.meeting_number, NEW.position, NEW.answer_index)
        ON CONFLICT (ref, nomor) DO UPDATE SET jawaban = EXCLUDED.jawaban;
        NEW.answer_index := NULL;
    END IF;
    RETURN NEW;
END $$;

-- Memindahkan "answer" dari questions_json ke kunci_jawaban saat ujian disimpan.
CREATE OR REPLACE FUNCTION public.itlg_simpan_kunci_ujian()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM public.kunci_jawaban WHERE ref = 'ujian:' || OLD.id;
        RETURN OLD;
    END IF;
    IF EXISTS (SELECT 1 FROM jsonb_array_elements(NEW.questions_json) q WHERE q ? 'answer') THEN
        DELETE FROM public.kunci_jawaban WHERE ref = 'ujian:' || NEW.id;
        INSERT INTO public.kunci_jawaban (ref, nomor, jawaban)
        SELECT 'ujian:' || NEW.id, (o - 1)::int, (q->>'answer')::int
        FROM jsonb_array_elements(NEW.questions_json) WITH ORDINALITY AS t(q, o)
        WHERE q ? 'answer';
        NEW.questions_json := (
            SELECT jsonb_agg(q - 'answer' ORDER BY o)
            FROM jsonb_array_elements(NEW.questions_json) WITH ORDINALITY AS t(q, o));
    END IF;
    -- Soal yang dibuang saat ujian diedit tidak ikut dinilai.
    DELETE FROM public.kunci_jawaban
    WHERE ref = 'ujian:' || NEW.id AND nomor >= jsonb_array_length(NEW.questions_json);
    RETURN NEW;
END $$;

-- Nilai kuis: dihitung dari kunci, dan pengumpulan pertama tidak bisa diganti.
CREATE OR REPLACE FUNCTION public.itlg_nilai_kuis()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
    v_ref   TEXT := 'kuis:' || NEW.course_id || ':' || NEW.meeting_number;
    v_total INT;
BEGIN
    IF auth.uid() IS NULL THEN  -- SQL Editor / service_role
        RETURN NEW;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        RETURN OLD;
    END IF;
    -- Pertemuan tanpa soal sendiri memakai soal umum praktikum (pertemuan 0).
    IF NOT EXISTS (SELECT 1 FROM public.kunci_jawaban WHERE ref = v_ref) THEN
        v_ref := 'kuis:' || NEW.course_id || ':0';
    END IF;
    SELECT count(*), count(*) FILTER (WHERE NEW.answers_json->>urutan::text = jawaban::text)
    INTO v_total, NEW.correct_count
    FROM (SELECT jawaban, row_number() OVER (ORDER BY nomor) - 1 AS urutan
          FROM public.kunci_jawaban WHERE ref = v_ref) k;
    IF v_total = 0 THEN
        RAISE EXCEPTION 'Soal kuis ini belum ada di server' USING ERRCODE = 'P0001';
    END IF;
    NEW.wrong_count := v_total - NEW.correct_count;
    NEW.score := round(NEW.correct_count * 100.0 / v_total);
    NEW.submitted_at := NOW();
    RETURN NEW;
END $$;

-- exam_submissions: pilihan ganda dinilai dari kunci dan hanya sekali kumpul;
-- nilai project hanya bisa diisi asisten.
CREATE OR REPLACE FUNCTION public.itlg_guard_ujian()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
    v_old   RECORD;
    v_type  TEXT;
    v_total INT;
BEGIN
    IF auth.uid() IS NULL OR public.itlg_role() <> 'praktikan' THEN
        RETURN NEW;
    END IF;
    SELECT exam_type INTO v_type FROM public.praktikum_exams WHERE id = NEW.exam_id;
    IF NEW.submission_type IS DISTINCT FROM v_type THEN
        RAISE EXCEPTION 'Jenis pengumpulan tidak sesuai jenis ujian' USING ERRCODE = '42501';
    END IF;

    IF v_type = 'pilgan' THEN
        IF TG_OP = 'UPDATE' AND OLD.submission_type = 'pilgan' THEN
            RETURN OLD;
        END IF;
        SELECT count(*), count(*) FILTER (WHERE NEW.answers_json->>urutan::text = jawaban::text)
        INTO v_total, NEW.correct_count
        FROM (SELECT jawaban, row_number() OVER (ORDER BY nomor) - 1 AS urutan
              FROM public.kunci_jawaban WHERE ref = 'ujian:' || NEW.exam_id) k;
        IF v_total = 0 THEN
            RAISE EXCEPTION 'Soal ujian ini belum ada di server' USING ERRCODE = 'P0001';
        END IF;
        NEW.wrong_count := v_total - NEW.correct_count;
        NEW.score := round(NEW.correct_count * 100.0 / v_total);
        NEW.status := 'graded';
        NEW.feedback := NULL;
        NEW.submitted_at := NOW();
        RETURN NEW;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        v_old := OLD;
    ELSE
        SELECT * INTO v_old FROM public.exam_submissions
        WHERE exam_id = NEW.exam_id AND user_identifier = NEW.user_identifier;
    END IF;
    IF (TG_OP = 'UPDATE' OR NEW.score IS NOT NULL OR NEW.feedback IS NOT NULL)
       AND (NEW.score, NEW.feedback) IS DISTINCT FROM (v_old.score, v_old.feedback)
       OR (NEW.status = 'graded' AND v_old.status IS DISTINCT FROM 'graded') THEN
        RAISE EXCEPTION 'Nilai hanya bisa diisi asisten' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END $$;

-- Kunci yang boleh dilihat pengguna ini: {"kuis:pemob:5": {"0": 2, "1": 0}, ...}
CREATE OR REPLACE FUNCTION public.itlg_kunci_jawaban()
RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
    v_role TEXT := public.itlg_role();
    v_id   TEXT := public.itlg_id();
    v_refs TEXT[] := '{}';
BEGIN
    IF v_role IN ('aslab', 'dosen') THEN
        SELECT array_agg(DISTINCT ref) INTO v_refs FROM public.kunci_jawaban;
    ELSIF v_role = 'praktikan' THEN
        SELECT array_agg(CASE
            WHEN EXISTS (SELECT 1 FROM public.kunci_jawaban k
                         WHERE k.ref = 'kuis:' || a.course_id || ':' || a.meeting_number)
            THEN 'kuis:' || a.course_id || ':' || a.meeting_number
            ELSE 'kuis:' || a.course_id || ':0' END)
        INTO v_refs FROM public.kuis_attempts a WHERE a.user_identifier = v_id;
        IF to_regclass('public.exam_submissions') IS NOT NULL THEN
            v_refs := COALESCE(v_refs, '{}') || ARRAY(
                SELECT 'ujian:' || e.exam_id FROM public.exam_submissions e
                JOIN public.praktikum_exams x ON x.id = e.exam_id
                WHERE e.user_identifier = v_id AND e.submission_type = 'pilgan'
                  AND x.close_at <= NOW());
        END IF;
    END IF;
    RETURN COALESCE((
        SELECT jsonb_object_agg(ref, kunci) FROM (
            SELECT ref, jsonb_object_agg(nomor::text, jawaban) AS kunci
            FROM public.kunci_jawaban WHERE ref = ANY (v_refs) GROUP BY ref) x), '{}'::jsonb);
END $$;

REVOKE EXECUTE ON FUNCTION public.itlg_kunci_jawaban() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.itlg_kunci_jawaban() TO authenticated, service_role;

-- lab_desks: data inventaris hanya diubah laboran. Praktikan hanya bisa memakai
-- atau melepas mejanya sendiri, dan menandai rusak meja yang ia laporkan.
CREATE OR REPLACE FUNCTION public.itlg_guard_desks()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = public AS $$
DECLARE
    v_role TEXT;
    v_id   TEXT;
BEGIN
    IF current_user NOT IN ('authenticated', 'anon') THEN
        RETURN NEW;
    END IF;
    v_role := public.itlg_role();
    IF v_role = 'laboran' THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'INSERT' THEN
        -- Upsert meja yang sudah ada diperiksa lagi pada langkah UPDATE.
        IF EXISTS (SELECT 1 FROM public.lab_desks
                   WHERE lab_name = NEW.lab_name AND desk_number = NEW.desk_number) THEN
            RETURN NEW;
        END IF;
        RAISE EXCEPTION 'Meja baru hanya bisa ditambah laboran' USING ERRCODE = '42501';
    END IF;

    NEW.lab_name := OLD.lab_name;
    NEW.desk_number := OLD.desk_number;
    NEW.pc_code := OLD.pc_code;
    NEW.row_num := OLD.row_num;
    NEW.col_num := OLD.col_num;
    NEW.spec := OLD.spec;
    IF v_role = 'aslab' THEN
        RETURN NEW;
    END IF;

    v_id := public.itlg_id();
    IF NEW.status = 'broken' THEN
        IF OLD.status <> 'broken' AND NOT EXISTS (
            SELECT 1 FROM public.lab_tickets t
            WHERE t.lab_name = OLD.lab_name AND t.desk_number = OLD.desk_number
              AND t.reporter_id = v_id AND t.status <> 2) THEN
            RAISE EXCEPTION 'Meja hanya bisa ditandai rusak lewat laporan' USING ERRCODE = '42501';
        END IF;
        IF OLD.booked_by_user_id IS DISTINCT FROM v_id THEN
            NEW.booked_by_user_id := OLD.booked_by_user_id;
            NEW.booked_by_name := OLD.booked_by_name;
            NEW.booked_at := OLD.booked_at;
        END IF;
    ELSIF OLD.status = 'broken'
       OR (OLD.booked_by_user_id IS NOT NULL AND OLD.booked_by_user_id <> v_id)
       OR (NEW.booked_by_user_id IS NOT NULL AND NEW.booked_by_user_id <> v_id) THEN
        RAISE EXCEPTION 'Meja ini bukan milik Anda' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END $$;

DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN SELECT * FROM (VALUES
        ('profiles',          'itlg_guard_profiles', 'UPDATE'),
        ('tugas_submissions', 'itlg_guard_tugas',    'INSERT OR UPDATE'),
        ('exam_submissions',  'itlg_guard_ujian',    'INSERT OR UPDATE'),
        ('lab_desks',         'itlg_guard_desks',    'INSERT OR UPDATE'),
        ('kuis_attempts',     'itlg_nilai_kuis',     'INSERT OR UPDATE'),
        ('quiz_questions',    'itlg_simpan_kunci_kuis',  'INSERT OR UPDATE OR DELETE'),
        ('praktikum_exams',   'itlg_simpan_kunci_ujian', 'INSERT OR UPDATE OR DELETE'),
        ('attendance_records', 'itlg_guard_presensi', 'UPDATE'),
        ('attendance_records', 'itlg_guard_validasi', 'INSERT OR UPDATE'),
        ('tugas_submissions',  'itlg_guard_validasi', 'INSERT OR UPDATE'),
        ('exam_submissions',   'itlg_guard_validasi', 'INSERT OR UPDATE'),
        ('kuis_attempts',      'itlg_guard_validasi', 'INSERT OR UPDATE'),
        ('grade_weights',      'itlg_guard_validasi', 'INSERT OR UPDATE'),
        ('room_booking_requests', 'itlg_terapkan_jadwal', 'UPDATE')
    ) AS t(tbl, fn, ev) LOOP
        CONTINUE WHEN to_regclass('public.' || r.tbl) IS NULL;
        EXECUTE format('DROP TRIGGER IF EXISTS %I ON public.%I', r.fn, r.tbl);
        EXECUTE format('CREATE TRIGGER %I BEFORE %s ON public.%I FOR EACH ROW EXECUTE FUNCTION public.%I()',
                       r.fn, r.ev, r.tbl, r.fn);
    END LOOP;
END $$;

DO $$
DECLARE
    tbl TEXT;
    r   RECORD;
    v_using TEXT;
    v_check TEXT;
BEGIN
    FOREACH tbl IN ARRAY ARRAY[
        'praktikum_courses',
        'praktikum_meetings',
        'tugas_submissions',
        'kuis_attempts',
        'asisten_ratings',
        'attendance_sessions',
        'attendance_records',
        'leave_requests',
        'labs',
        'lab_desks',
        'desk_bookings',
        'lab_tickets',
        'lab_software',
        'praktikum_schedules',
        'announcements',
        'room_booking_requests',
        'lab_shifts',
        'shift_swap_requests',
        'assistant_access_codes',
        'grade_validations',
        'grade_appeals',
        'grade_change_logs',
        'assistant_followups',
        'report_downloads',
        'notifications',
        'quiz_questions',
        'notification_reads',
        'praktikum_exams',
        'exam_submissions'
    ] LOOP
        CONTINUE WHEN to_regclass('public.' || tbl) IS NULL;
        EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', tbl);
        -- Semua kebijakan versi sebelumnya dihapus; satu saja yang longgar
        -- membuat pembatasan di bawah tidak berlaku.
        FOR r IN SELECT policyname FROM pg_policies
                 WHERE schemaname = 'public' AND tablename = tbl LOOP
            EXECUTE format('DROP POLICY %I ON public.%I', r.policyname, tbl);
        END LOOP;
        EXECUTE format('CREATE POLICY %I ON public.%I FOR SELECT TO authenticated USING (true)',
                       tbl || '_baca', tbl);

        BEGIN
            EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', tbl);
        EXCEPTION WHEN duplicate_object OR undefined_object THEN NULL;
        END;
    END LOOP;

    -- @role / @id = peran dan NIM/NIP pengguna yang login. Kolom ke-4 (baris baru)
    -- kosong berarti sama dengan kolom ke-3. Tabel/aksi yang tidak tercantum
    -- tidak bisa ditulis dari aplikasi.
    FOR r IN SELECT * FROM (VALUES
        -- Praktikum, kuis, ujian, sesi presensi, pengumuman: asisten.
        ('praktikum_courses',   'UPDATE', $e$@role = 'aslab'$e$, NULL),
        ('praktikum_meetings',  'INSERT', $e$@role = 'aslab'$e$, NULL),
        ('praktikum_meetings',  'UPDATE', $e$@role = 'aslab'$e$, NULL),
        ('quiz_questions',      'INSERT', $e$@role = 'aslab'$e$, NULL),
        ('quiz_questions',      'UPDATE', $e$@role = 'aslab'$e$, NULL),
        ('quiz_questions',      'DELETE', $e$@role = 'aslab'$e$, NULL),
        ('praktikum_exams',     'INSERT', $e$@role = 'aslab'$e$, NULL),
        ('praktikum_exams',     'UPDATE', $e$@role = 'aslab'$e$, NULL),
        ('praktikum_exams',     'DELETE', $e$@role = 'aslab'$e$, NULL),
        ('attendance_sessions', 'INSERT', $e$@role = 'aslab'$e$, NULL),
        ('attendance_sessions', 'UPDATE', $e$@role = 'aslab'$e$, NULL),
        ('announcements',       'INSERT', $e$@role = 'aslab'$e$, NULL),
        ('shift_swap_requests', 'INSERT', $e$@role = 'aslab'$e$, NULL),
        ('shift_swap_requests', 'UPDATE', $e$@role = 'aslab'$e$, NULL),

        -- Pekerjaan praktikan: baris sendiri; penilai mengisi nilai.
        ('tugas_submissions', 'INSERT', $e$@role IN ('aslab', 'dosen') OR (@role = 'praktikan' AND user_identifier = @id)$e$, NULL),
        ('tugas_submissions', 'UPDATE', $e$@role IN ('aslab', 'dosen') OR (@role = 'praktikan' AND user_identifier = @id)$e$, NULL),
        ('exam_submissions',  'INSERT', $e$@role = 'aslab' OR (@role = 'praktikan' AND user_identifier = @id)$e$, NULL),
        ('exam_submissions',  'UPDATE', $e$@role = 'aslab' OR (@role = 'praktikan' AND user_identifier = @id)$e$, NULL),
        ('kuis_attempts',     'INSERT', $e$@role = 'praktikan' AND user_identifier = @id$e$, NULL),
        ('kuis_attempts',     'UPDATE', $e$@role = 'praktikan' AND user_identifier = @id$e$, NULL),
        ('asisten_ratings',   'INSERT', $e$@role = 'praktikan' AND user_identifier = @id$e$, NULL),
        ('asisten_ratings',   'UPDATE', $e$@role = 'praktikan' AND user_identifier = @id$e$, NULL),

        -- Presensi: praktikan hanya "hadir" selama sesinya dibuka (2 menit tambahan untuk
        -- tanda tangan) lewat metode yang diizinkan, atau mengajukan izin.
        ('attendance_records', 'INSERT', NULL, '@hadir'),
        ('attendance_records', 'UPDATE', $e$@role = 'aslab' OR (@role = 'praktikan' AND user_identifier = @id)$e$, '@hadir'),
        ('leave_requests',     'INSERT', $e$@role = 'praktikan' AND user_identifier = @id AND status = 0 AND decided_by IS NULL$e$, NULL),
        ('leave_requests',     'UPDATE', $e$@role = 'aslab'$e$, NULL),

        -- Lab & inventaris (kolom meja dijaga trigger itlg_guard_desks).
        ('lab_desks',     'INSERT', $e$@role IN ('praktikan', 'aslab', 'laboran')$e$, NULL),
        ('lab_desks',     'UPDATE', $e$@role IN ('praktikan', 'aslab', 'laboran')$e$, NULL),
        ('lab_desks',     'DELETE', $e$@role = 'laboran'$e$, NULL),
        ('desk_bookings', 'INSERT', $e$@role = 'praktikan' AND user_identifier = @id$e$, NULL),
        ('desk_bookings', 'UPDATE', $e$@role IN ('aslab', 'laboran') OR (@role = 'praktikan' AND user_identifier = @id)$e$, NULL),
        ('lab_tickets',   'INSERT', $e$@role IN ('praktikan', 'aslab', 'laboran') AND reporter_id = @id AND reporter_role = @role AND status = 0$e$, NULL),
        ('lab_tickets',   'UPDATE', $e$@role = 'laboran'$e$, NULL),
        ('lab_software',  'INSERT', $e$@role = 'laboran'$e$, NULL),
        ('lab_software',  'UPDATE', $e$@role = 'laboran'$e$, NULL),
        ('lab_software',  'DELETE', $e$@role = 'laboran'$e$, NULL),
        ('assistant_access_codes', 'INSERT', $e$@role = 'laboran'$e$, NULL),
        ('assistant_access_codes', 'UPDATE', $e$@role = 'laboran'$e$, NULL),

        -- Jadwal, ruangan, shift.
        ('praktikum_schedules',   'INSERT', $e$@role = 'laboran'$e$, NULL),
        ('praktikum_schedules',   'UPDATE', $e$@role = 'laboran'$e$, NULL),
        ('room_booking_requests', 'INSERT', $e$@role = 'aslab' AND status = 'menunggu'$e$, NULL),
        ('room_booking_requests', 'UPDATE', $e$@role = 'laboran'$e$, NULL),
        ('lab_shifts',            'UPDATE', $e$@role IN ('aslab', 'laboran')$e$, NULL),

        -- Nilai: validasi & keputusan akhir hanya dosen.
        ('grade_validations', 'INSERT', $e$@role = 'dosen' OR (@role = 'aslab' AND status = 'pending')$e$, NULL),
        ('grade_validations', 'UPDATE', $e$@role = 'dosen' OR (@role = 'aslab' AND status <> 'validated')$e$,
                                        $e$@role = 'dosen' OR (@role = 'aslab' AND status = 'pending')$e$),
        ('grade_appeals',     'INSERT', $e$@role = 'praktikan' AND user_identifier = @id AND status = 'pending' AND decided_by IS NULL AND assistant_recommendation IS NULL$e$, NULL),
        ('grade_appeals',     'UPDATE', $e$@role = 'dosen' OR (@role = 'aslab' AND status NOT IN ('approved', 'rejected'))$e$, NULL),
        ('grade_change_logs',   'INSERT', $e$@role = 'dosen'$e$, NULL),
        ('assistant_followups', 'INSERT', $e$@role = 'dosen'$e$, NULL),
        ('assistant_followups', 'UPDATE', $e$@role = 'aslab'$e$, NULL),
        ('report_downloads',    'INSERT', $e$@role = 'dosen'$e$, NULL),

        -- Notifikasi dikirim aplikasi antarperan; status baca milik sendiri.
        ('notifications',      'INSERT', $e$@role IS NOT NULL$e$, NULL),
        ('notification_reads', 'INSERT', $e$user_identifier = @id$e$, NULL),
        ('notification_reads', 'UPDATE', $e$user_identifier = @id$e$, NULL)
    ) AS t(tbl, cmd, lama, baru) LOOP
        CONTINUE WHEN to_regclass('public.' || r.tbl) IS NULL;
        v_using := r.lama;
        v_check := COALESCE(r.baru, r.lama);
        IF v_check = '@hadir' THEN
            v_check := $e$@role = 'aslab' OR (@role = 'praktikan' AND user_identifier = @id AND (
                (status = 'pending' AND method = 'izin')
                OR (status = 'hadir' AND method IN ('qr', 'location') AND EXISTS (
                    SELECT 1 FROM public.attendance_sessions s
                    WHERE s.status = 'active' AND s.course_id = attendance_records.course_id
                      AND s.meeting_number = attendance_records.meeting_number
                      AND NOW() < s.started_at + make_interval(mins => s.duration_minutes + 2)
                      AND CASE method WHEN 'qr' THEN s.allow_qr ELSE s.allow_button END))))$e$;
        END IF;
        v_using := replace(replace(v_using, '@role', '(SELECT public.itlg_role())'), '@id', '(SELECT public.itlg_id())');
        v_check := replace(replace(v_check, '@role', '(SELECT public.itlg_role())'), '@id', '(SELECT public.itlg_id())');
        EXECUTE format('CREATE POLICY %I ON public.%I FOR %s TO authenticated%s%s',
            r.tbl || '_' || lower(r.cmd), r.tbl, r.cmd,
            CASE WHEN r.cmd <> 'INSERT' THEN ' USING (' || v_using || ')' ELSE '' END,
            CASE WHEN r.cmd <> 'DELETE' THEN ' WITH CHECK (' || v_check || ')' ELSE '' END);
    END LOOP;
END $$;

-- Pindahkan kunci yang masih tersimpan di tabel soal.
UPDATE public.quiz_questions SET answer_index = answer_index WHERE answer_index IS NOT NULL;
DO $$
BEGIN
    IF to_regclass('public.praktikum_exams') IS NOT NULL THEN
        UPDATE public.praktikum_exams SET questions_json = questions_json
        WHERE questions_json @? '$[*].answer';
    END IF;
END $$;

-- Soal umum tiap praktikum (sama dengan soal bawaan aplikasi), dipakai pertemuan yang
-- soalnya belum ditulis asisten. Dilewati bila praktikum itu sudah punya soal umum.
INSERT INTO public.quiz_questions (course_id, meeting_number, position, question, options, answer_index)
SELECT v.course_id, 0, v.position, v.question, v.options::jsonb, v.answer_index
FROM (VALUES
    ('pemob', 0, 'Fitur Flutter yang menampilkan perubahan kode tanpa menghilangkan state aplikasi adalah...', '["Hot Restart", "Flutter Doctor", "Hot Reload", "Build Runner"]', 2),
    ('pemob', 1, 'Method yang dipanggil untuk memberi tahu framework bahwa nilai state berubah adalah...', '["setState()", "initState()", "dispose()", "build()"]', 0),
    ('pemob', 2, 'Widget manakah yang digunakan untuk membangun ulang tampilan ketika nilai state berubah?', '["StatelessWidget", "StatefulWidget", "InheritedWidget", "Container"]', 1),
    ('pemob', 3, 'Package state management yang direkomendasikan tim Flutter untuk berbagi state antar-widget adalah...', '["GetX", "Provider", "Redux", "MobX"]', 1),
    ('pemob', 4, 'Method yang dipanggil sekali saat State pertama kali dibuat adalah...', '["build()", "didUpdateWidget()", "initState()", "deactivate()"]', 2),
    ('pemob', 5, 'Kelas pada Provider yang memberi tahu listener ketika data berubah adalah...', '["ChangeNotifier", "StreamBuilder", "FutureBuilder", "BuildContext"]', 0),
    ('pemob', 6, 'Method ChangeNotifier untuk memperbarui widget yang mendengarkan adalah...', '["refresh()", "notifyListeners()", "setState()", "update()"]', 1),
    ('pemob', 7, 'Widget yang membaca nilai Provider dan membangun ulang hanya bagiannya sendiri adalah...', '["Builder", "Consumer", "Container", "Scaffold"]', 1),
    ('pemob', 8, 'State yang hanya dipakai oleh satu widget disebut...', '["App state", "Global state", "Ephemeral state", "Shared state"]', 2),
    ('pemob', 9, 'Method untuk membersihkan controller saat widget dihapus dari tree adalah...', '["dispose()", "reassemble()", "initState()", "build()"]', 0),
    ('desain', 0, 'Fitur Figma yang memungkinkan elemen menyesuaikan ukuran secara dinamis saat kontennya berubah adalah...', '["Constraints", "Auto Layout", "Slice Tool", "Masking"]', 1),
    ('desain', 1, 'Kumpulan variasi dari satu komponen utama (misalnya state Default, Hover, Disabled) disebut...', '["Variants", "Styles", "Frames", "Sections"]', 0),
    ('desain', 2, 'Untuk menjaga konsistensi warna dan tipografi di seluruh desain, desainer menggunakan...', '["Design Tokens / Styles", "Export PNG", "Rasterize", "Flatten"]', 0),
    ('desain', 3, 'Transisi animasi halus antar dua frame dengan nama layer yang sama di Figma disebut...', '["Instant", "Dissolve", "Smart Animate", "Move Out"]', 2),
    ('desain', 4, 'Salinan komponen utama yang tetap mengikuti perubahan master component disebut...', '["Group", "Instance", "Vector", "Boolean"]', 1),
    ('desain', 5, 'Perbedaan utama Frame dan Group di Figma adalah...', '["Frame mendukung layout grid, clipping, dan constraints", "Group memiliki background warna sendiri", "Frame tidak bisa diberi Auto Layout", "Group hanya untuk teks"]', 0),
    ('desain', 6, 'Tahapan sketsa struktur tata letak tanpa warna/detail visual tinggi disebut...', '["High-Fidelity", "Wireframing", "Usability Test", "Handoff"]', 1),
    ('desain', 7, 'Shortcut untuk membuat Auto Layout pada layer terpilih di Figma adalah...', '["Ctrl + G", "Shift + A", "Alt + D", "Ctrl + K"]', 1),
    ('desain', 8, 'Prinsip desain yang memastikan elemen paling penting langsung menarik perhatian pengguna adalah...', '["Visual Hierarchy", "Lorem Ipsum", "Pixelation", "Clipping"]', 0),
    ('desain', 9, 'Fitur untuk membagikan spesifikasi CSS/spacing dari Figma kepada developer disebut...', '["Dev Mode / Inspect", "FigJam", "Outline View", "Comments"]', 0),
    ('adj', 0, 'Standar IEEE yang digunakan untuk VLAN tagging pada link trunk antar switch adalah...', '["IEEE 802.11", "IEEE 802.1Q", "IEEE 802.3af", "IEEE 802.15"]', 1),
    ('adj', 1, 'Tujuan utama pemisahan jaringan menggunakan VLAN pada switch adalah...', '["Memperbesar broadcast domain", "Memisahkan broadcast domain secara logis", "Menghapus kebutuhan alamat IP", "Mengganti kabel fiber optik"]', 1),
    ('adj', 2, 'Metode menghubungkan beberapa VLAN melalui satu interface fisik router dengan sub-interface disebut...', '["Port Security", "Router-on-a-Stick", "Spanning Tree", "NAT Overload"]', 1),
    ('adj', 3, 'Prefix /26 pada IPv4 menyediakan jumlah host usable sebanyak...', '["30 host", "62 host", "126 host", "254 host"]', 1),
    ('adj', 4, 'Protokol yang mencegah terjadinya switching loop pada jaringan Layer 2 adalah...', '["OSPF", "DHCP", "STP (Spanning Tree Protocol)", "ARP"]', 2),
    ('adj', 5, 'Perangkat jaringan yang bekerja pada Layer 3 (Network Layer) model OSI adalah...', '["Hub", "Repeater", "Router", "Bridge"]', 2),
    ('adj', 6, 'Keunggulan utama teknik VLSM dibandingkan subnetting ukuran tetap adalah...', '["Efisiensi pemakaian alamat IP sesuai kebutuhan tiap subnet", "Tidak memerlukan subnet mask", "Hanya bekerja pada kelas A", "Menghilangkan default gateway"]', 0),
    ('adj', 7, 'Perintah Cisco IOS untuk melihat daftar VLAN yang aktif pada switch adalah...', '["show ip route", "show vlan brief", "show arp", "show version"]', 1),
    ('adj', 8, 'Port switch yang dihubungkan langsung ke PC praktikan dikonfigurasi dalam mode...', '["Trunk", "Access", "Dynamic Auto", "Loopback"]', 1),
    ('adj', 9, 'Tools yang umum digunakan untuk menangkap dan menganalisis paket trafik jaringan secara mendalam adalah...', '["Wireshark", "Figma", "Blender", "Audacity"]', 0),
    ('ml', 0, 'Jenis pembelajaran mesin yang dilatih menggunakan data berlabel (input dan target diketahui) disebut...', '["Unsupervised Learning", "Supervised Learning", "Reinforcement Only", "Clustering"]', 1),
    ('ml', 1, 'Algoritma ensemble yang menggabungkan banyak Decision Tree untuk meningkatkan akurasi dan mengurangi overfitting adalah...', '["K-Means", "Random Forest", "PCA", "DBSCAN"]', 1),
    ('ml', 2, 'Kondisi ketika model sangat akurat pada data latih tetapi buruk pada data uji disebut...', '["Underfitting", "Overfitting", "Normalization", "Tokenization"]', 1),
    ('ml', 3, 'Metrik yang merangkum True Positive, False Positive, True Negative, dan False Negative adalah...', '["Elbow Curve", "Confusion Matrix", "Learning Rate", "Dendrogram"]', 1),
    ('ml', 4, 'Library Python yang paling umum digunakan untuk algoritma klasifikasi & regresi klasik adalah...', '["scikit-learn", "Flask", "PyGame", "BeautifulSoup"]', 0),
    ('ml', 5, 'Fungsi train_test_split() digunakan untuk...', '["Menghapus seluruh kolom numerik", "Membagi dataset menjadi data latih dan data uji", "Memvisualisasikan grafik batang", "Menyimpan model ke PDF"]', 1),
    ('ml', 6, 'Teknik mengubah fitur kategorikal menjadi kolom biner (0/1) disebut...', '["One-Hot Encoding", "Gradient Descent", "Dropout", "Pruning"]', 0),
    ('ml', 7, 'Pada Decision Tree, kriteria yang umum dipakai untuk mengukur kemurnian split adalah...', '["Gini Impurity / Entropy", "Euclidean Mean", "Cosine Only", "Batch Size"]', 0),
    ('ml', 8, 'Metrik evaluasi yang merupakan rata-rata harmonik dari Precision dan Recall adalah...', '["R-Squared", "MSE", "F1-Score", "Variance"]', 2),
    ('ml', 9, 'Tahapan menangani missing values dan scaling fitur sebelum melatih model termasuk proses...', '["Data Preprocessing", "Deployment", "Hyperparameter Only", "Inference"]', 0)
) AS v(course_id, position, question, options, answer_index)
WHERE NOT EXISTS (SELECT 1 FROM public.quiz_questions q
                  WHERE q.course_id = v.course_id AND q.meeting_number = 0);

-- BERKAS (bucket itlg-uploads)
-- Menimpa dan menghapus hanya oleh pengunggahnya. Mengunggah hanya ke folder milik
-- perannya; folder izin, sanggah, dan tanda tangan memuat NIM pengunggah.
DROP POLICY IF EXISTS "itlg_uploads_insert_auth" ON storage.objects;
CREATE POLICY "itlg_uploads_insert_auth"
    ON storage.objects FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'itlg-uploads' AND CASE
        WHEN name LIKE 'avatars/%' THEN (SELECT public.itlg_role()) IS NOT NULL
        WHEN name LIKE 'materi/%' OR name LIKE 'tiket/aslab/%' THEN (SELECT public.itlg_role()) = 'aslab'
        WHEN name LIKE 'tugas/%' OR name LIKE 'ujian/%' OR name LIKE 'tiket/praktikan/%'
            THEN (SELECT public.itlg_role()) = 'praktikan'
        WHEN name LIKE 'izin/%' OR name LIKE 'sanggah/%'
            THEN (SELECT public.itlg_role()) = 'praktikan'
                 AND split_part(name, '/', 4) = (SELECT public.itlg_id())
        WHEN name LIKE 'tanda-tangan/%'
            THEN (SELECT public.itlg_role()) = 'praktikan'
                 AND right(name, length((SELECT public.itlg_id())) + 5) = '_' || (SELECT public.itlg_id()) || '.png'
        ELSE FALSE END);

DROP POLICY IF EXISTS "itlg_uploads_update_auth" ON storage.objects;
CREATE POLICY "itlg_uploads_update_auth"
    ON storage.objects FOR UPDATE TO authenticated
    USING (bucket_id = 'itlg-uploads' AND owner_id = (SELECT auth.uid())::text)
    WITH CHECK (bucket_id = 'itlg-uploads' AND owner_id = (SELECT auth.uid())::text);

DROP POLICY IF EXISTS "itlg_uploads_delete_auth" ON storage.objects;
CREATE POLICY "itlg_uploads_delete_auth"
    ON storage.objects FOR DELETE TO authenticated
    USING (bucket_id = 'itlg-uploads' AND owner_id = (SELECT auth.uid())::text);

-- 4. Pilih meja
-- RPC Transaksi Atomik Pilih / Pindah Meja (row lock FOR UPDATE + lepas meja lama dalam 1 transaksi)
CREATE OR REPLACE FUNCTION public.claim_or_move_desk(
    p_lab_name TEXT,
    p_desk_number INT,
    p_user_id TEXT,
    p_user_name TEXT,
    p_session_key TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_target public.lab_desks%ROWTYPE;
BEGIN
    -- Dari aplikasi, meja hanya bisa dipilih untuk diri sendiri.
    IF auth.uid() IS NOT NULL AND p_user_id IS DISTINCT FROM public.itlg_id() THEN
        RETURN jsonb_build_object('success', false, 'error', 'Meja hanya bisa dipilih untuk akun sendiri');
    END IF;

    SELECT * INTO v_target
    FROM public.lab_desks
    WHERE lab_name = p_lab_name AND desk_number = p_desk_number
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Meja tidak ditemukan');
    END IF;

    IF v_target.status = 'broken' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Meja sedang rusak');
    END IF;

    IF v_target.status = 'taken' AND v_target.booked_by_user_id IS DISTINCT FROM p_user_id THEN
        RETURN jsonb_build_object('success', false, 'error', 'Meja sudah ditempati praktikan lain');
    END IF;

    -- Lepaskan meja lama milik praktikan di lab yang sama dalam transaksi ini
    UPDATE public.lab_desks
    SET status = 'available',
        booked_by_user_id = NULL,
        booked_by_name = NULL,
        booked_at = NULL,
        updated_at = NOW()
    WHERE lab_name = p_lab_name
      AND booked_by_user_id = p_user_id
      AND desk_number <> p_desk_number
      AND status = 'taken';

    UPDATE public.desk_bookings
    SET status = 'released'
    WHERE lab_name = p_lab_name
      AND session_key = p_session_key
      AND user_identifier = p_user_id
      AND status = 'active';

    -- Tandai meja baru ditempati praktikan ini
    UPDATE public.lab_desks
    SET status = 'taken',
        booked_by_user_id = p_user_id,
        booked_by_name = p_user_name,
        booked_at = NOW(),
        session_key = p_session_key,
        updated_at = NOW()
    WHERE id = v_target.id;

    INSERT INTO public.desk_bookings (
        lab_name, desk_number, session_key, user_id, user_identifier, user_name, status, booked_at
    ) VALUES (
        p_lab_name, p_desk_number, p_session_key, p_user_id, p_user_id, p_user_name, 'active', NOW()
    );

    RETURN jsonb_build_object('success', true, 'desk_number', p_desk_number);
END;
$$;

REVOKE EXECUTE ON FUNCTION public.claim_or_move_desk(TEXT, INT, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_or_move_desk(TEXT, INT, TEXT, TEXT, TEXT) TO authenticated, service_role;


-- 5. Cek kata sandi hanya untuk akun yang sedang login
CREATE OR REPLACE FUNCTION public.verify_user_password(user_email text, current_password text)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
  SELECT COALESCE((
    SELECT crypt(current_password, encrypted_password) = encrypted_password
    FROM auth.users WHERE id = auth.uid()
  ), false);
$$;
REVOKE EXECUTE ON FUNCTION public.verify_user_password(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.verify_user_password(text, text) TO authenticated, service_role;

COMMIT;

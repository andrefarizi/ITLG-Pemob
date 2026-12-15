    -- MIGRASI BOBOT PERSENTASE NILAI AKHIR PER PRAKTIKUM (ASLAB & DOSEN)
    -- Jalankan di Supabase -> SQL Editor setelah migrasi_2026_12_13_hak_akses.sql. Aman dijalankan ulang (idempoten).
    
    BEGIN;
    
    DO $$
    BEGIN
        IF to_regprocedure('public.itlg_guard_validasi()') IS NULL THEN
            RAISE EXCEPTION 'Jalankan migrasi_2026_12_13_hak_akses.sql dulu, lalu ulangi berkas ini.';
        END IF;
    END $$;
    
    CREATE TABLE IF NOT EXISTS public.grade_weights (
        course_id TEXT PRIMARY KEY REFERENCES public.praktikum_courses(id) ON DELETE CASCADE,
        tugas_pct INT NOT NULL DEFAULT 25 CHECK (tugas_pct BETWEEN 0 AND 100),
        kuis_pct INT NOT NULL DEFAULT 0 CHECK (kuis_pct BETWEEN 0 AND 100),
        uts_pct INT NOT NULL DEFAULT 25 CHECK (uts_pct BETWEEN 0 AND 100),
        uas_pct INT NOT NULL DEFAULT 25 CHECK (uas_pct BETWEEN 0 AND 100),
        presensi_pct INT NOT NULL DEFAULT 25 CHECK (presensi_pct BETWEEN 0 AND 100),
        updated_by TEXT,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        CHECK (tugas_pct + kuis_pct + uts_pct + uas_pct + presensi_pct = 100)
    );
    
    INSERT INTO public.grade_weights (course_id, tugas_pct, kuis_pct, uts_pct, uas_pct, presensi_pct) VALUES
        ('pemob', 25, 0, 25, 25, 25),
        ('desain', 25, 0, 25, 25, 25),
        ('adj', 25, 0, 25, 25, 25),
        ('ml', 25, 0, 25, 25, 25)
    ON CONFLICT (course_id) DO NOTHING;
    
    ALTER TABLE public.grade_weights ENABLE ROW LEVEL SECURITY;
    
    DROP POLICY IF EXISTS "grade_weights_baca" ON public.grade_weights;
    CREATE POLICY "grade_weights_baca"
        ON public.grade_weights FOR SELECT TO authenticated USING (true);
    
    DROP POLICY IF EXISTS "grade_weights_insert" ON public.grade_weights;
    CREATE POLICY "grade_weights_insert"
        ON public.grade_weights FOR INSERT TO authenticated
        WITH CHECK ((SELECT public.itlg_role()) IN ('aslab', 'dosen'));
    
    DROP POLICY IF EXISTS "grade_weights_update" ON public.grade_weights;
    CREATE POLICY "grade_weights_update"
        ON public.grade_weights FOR UPDATE TO authenticated
        USING ((SELECT public.itlg_role()) IN ('aslab', 'dosen'))
        WITH CHECK ((SELECT public.itlg_role()) IN ('aslab', 'dosen'));
    
    -- Bobot ikut terkunci setelah nilai divalidasi dosen.
    DROP TRIGGER IF EXISTS itlg_guard_validasi ON public.grade_weights;
    CREATE TRIGGER itlg_guard_validasi BEFORE INSERT OR UPDATE ON public.grade_weights
        FOR EACH ROW EXECUTE FUNCTION public.itlg_guard_validasi();
    
    DO $$
    BEGIN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.grade_weights;
    EXCEPTION WHEN duplicate_object OR undefined_object THEN NULL;
    END $$;
    
    COMMIT;

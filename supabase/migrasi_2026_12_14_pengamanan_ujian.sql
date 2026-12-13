-- Migrasi 2026-12-14: kolom pencatatan keluar aplikasi untuk Kuis dan UTS/UAS
-- pilihan ganda. Jalankan di Supabase -> SQL Editor setelah
-- migrasi_2026_12_13_hak_akses.sql. Aman dijalankan ulang (idempoten).

BEGIN;

DO $$
BEGIN
    IF to_regprocedure('public.itlg_guard_validasi()') IS NULL THEN
        RAISE EXCEPTION 'Jalankan migrasi_2026_12_13_hak_akses.sql dulu, lalu ulangi berkas ini.';
    END IF;
END $$;

ALTER TABLE public.kuis_attempts
    ADD COLUMN IF NOT EXISTS violation_count INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS auto_submitted_by_violation BOOLEAN NOT NULL DEFAULT FALSE;

ALTER TABLE public.exam_submissions
    ADD COLUMN IF NOT EXISTS violation_count INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS auto_submitted_by_violation BOOLEAN NOT NULL DEFAULT FALSE;

COMMIT;

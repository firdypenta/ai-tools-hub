-- =====================================================================
-- SKEMA DATABASE SUPABASE UNTUK AI TOOLS HUB (STANDALONE BYOK)
-- Cara pakai: Salin & tempel seluruh isi file ini ke SQL Editor Supabase
-- lalu klik "Run".
-- =====================================================================

-- 1. Tabel Kategori
CREATE TABLE IF NOT EXISTS public.categories (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT DEFAULT '',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Tabel AI Tools (40 Tools + System Prompt + Multi-Kategori)
CREATE TABLE IF NOT EXISTS public.tools (
    id INTEGER PRIMARY KEY,
    num TEXT NOT NULL,
    name TEXT NOT NULL,
    type TEXT NOT NULL CHECK (type IN ('text', 'image')),
    icon TEXT DEFAULT 'fa-wand-magic-sparkles',
    description TEXT DEFAULT '',
    system_prompt TEXT NOT NULL,
    categories JSONB DEFAULT '[]'::jsonb,
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. Tabel Users (Admin & Member)
-- Catatan: API Key Gemini member tetap disimpan di browser (BYOK),
-- tidak perlu disimpan di database server demi keamanan & privasi.
CREATE TABLE IF NOT EXISTS public.users (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    email TEXT UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT 'member' CHECK (role IN ('admin', 'member')),
    status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive')),
    categories JSONB DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 4. Tabel Permintaan Reset Password (dari tombol "Lupa Password?")
CREATE TABLE IF NOT EXISTS public.password_reset_requests (
    id BIGSERIAL PRIMARY KEY,
    email TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'resolved')),
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- =====================================================================
-- INDEX UNTUK PERFORMA PENCARIAN
-- =====================================================================
CREATE INDEX IF NOT EXISTS idx_users_email ON public.users (email);
CREATE INDEX IF NOT EXISTS idx_users_role_status ON public.users (role, status);

-- Pastikan kolom 'type' ada jika tabel 'tools' sudah terbuat sebelumnya
ALTER TABLE public.tools
    ADD COLUMN IF NOT EXISTS type TEXT NOT NULL DEFAULT 'text';

CREATE INDEX IF NOT EXISTS idx_tools_type ON public.tools (type);

-- =====================================================================
-- EKSTENSI & FUNGSI BANTU KEAMANAN (PRODUKSI)
-- =====================================================================
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Fungsi pengecekan apakah user yang sedang login (via Supabase Auth) adalah Admin
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.users
        WHERE email = auth.jwt() ->> 'email'
          AND role = 'admin'
          AND status = 'active'
    );
$$;

-- =====================================================================
-- ROW LEVEL SECURITY (RLS) - DIPERKETAT UNTUK PRODUKSI
-- =====================================================================
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tools ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.password_reset_requests ENABLE ROW LEVEL SECURITY;

-- CATEGORIES: Semua user boleh baca, hanya Admin yang boleh tambah/ubah/hapus
DROP POLICY IF EXISTS "Allow read categories" ON public.categories;
DROP POLICY IF EXISTS "Allow all categories" ON public.categories;
DROP POLICY IF EXISTS "Admin manage categories" ON public.categories;
CREATE POLICY "Allow read categories" ON public.categories
    FOR SELECT USING (true);
CREATE POLICY "Admin manage categories" ON public.categories
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

-- TOOLS: Semua user terautentikasi/anon boleh baca katalog, hanya Admin yang boleh ubah
DROP POLICY IF EXISTS "Allow read tools" ON public.tools;
DROP POLICY IF EXISTS "Allow all tools" ON public.tools;
DROP POLICY IF EXISTS "Admin manage tools" ON public.tools;
CREATE POLICY "Allow read tools" ON public.tools
    FOR SELECT USING (true);
CREATE POLICY "Admin manage tools" ON public.tools
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

-- USERS: User hanya bisa membaca datanya sendiri, Admin bisa mengelola semua user
DROP POLICY IF EXISTS "Allow read users" ON public.users;
DROP POLICY IF EXISTS "Allow all users" ON public.users;
DROP POLICY IF EXISTS "Read own user or admin" ON public.users;
DROP POLICY IF EXISTS "Admin manage users" ON public.users;
CREATE POLICY "Read own user or admin" ON public.users
    FOR SELECT USING (email = auth.jwt() ->> 'email' OR public.is_admin());
CREATE POLICY "Admin manage users" ON public.users
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

-- PASSWORD RESET REQUESTS: Siapa saja boleh insert dari halaman login, hanya Admin yang boleh baca/update
DROP POLICY IF EXISTS "Allow insert reset requests" ON public.password_reset_requests;
DROP POLICY IF EXISTS "Allow all reset requests" ON public.password_reset_requests;
DROP POLICY IF EXISTS "Admin manage reset requests" ON public.password_reset_requests;
DROP POLICY IF EXISTS "Admin select reset requests" ON public.password_reset_requests;
DROP POLICY IF EXISTS "Admin update reset requests" ON public.password_reset_requests;
CREATE POLICY "Allow insert reset requests" ON public.password_reset_requests
    FOR INSERT WITH CHECK (true);
CREATE POLICY "Admin select reset requests" ON public.password_reset_requests
    FOR SELECT USING (public.is_admin());
CREATE POLICY "Admin update reset requests" ON public.password_reset_requests
    FOR UPDATE USING (public.is_admin()) WITH CHECK (public.is_admin());

-- =====================================================================
-- SEED DATA AWAL (KATEGORI & AKUN DEMO)
-- Password demo kini di-hash dengan bcrypt menggunakan crypt()
-- =====================================================================
-- SEED DATA AWAL (HANYA KATEGORI & 1 AKUN ADMIN UTAMA)
-- Akun demo member (budi, siti, andi) sudah dihapus agar database bersih.
-- =====================================================================
INSERT INTO public.categories (id, name, description) VALUES
    ('cat_bisnis', 'Bisnis & Konten', 'Tools marketing, copywriting, FYP, dan penjualan.'),
    ('cat_desain', 'Desain & Visual', 'Studio produk, mockup, logo, poster & infografis.'),
    ('cat_islami', 'Islami & Keluarga', 'Kajian, Sirah, Nabi, Ramadhan & hubungan pasutri.'),
    ('cat_edukasi', 'Edukasi & Anak', 'Matematika SD, cerita anak, quiz, anatomi & safety.'),
    ('cat_life', 'Lifestyle & Produktivitas', 'Diet, resep dapur, keuangan, karir & notulensi.')
ON CONFLICT (id) DO NOTHING;

-- Akun Admin Utama: username/email 'firdy' | password 'Farmasi@123'
INSERT INTO public.users (id, name, email, password_hash, role, status, categories) VALUES
    ('u_admin', 'Firdy (Admin)', 'firdy', crypt('Farmasi@123', gen_salt('bf')), 'admin', 'active', '["cat_bisnis","cat_desain","cat_islami","cat_edukasi","cat_life"]'::jsonb)
ON CONFLICT (id) DO UPDATE
SET
    name = EXCLUDED.name,
    email = EXCLUDED.email,
    password_hash = EXCLUDED.password_hash,
    role = 'admin',
    status = 'active',
    categories = EXCLUDED.categories;

-- Jika sebelumnya akun demo sudah terlanjur masuk ke tabel users,
-- hapus komentar (--) pada baris di bawah lalu jalankan untuk membersihkannya:
-- DELETE FROM public.users WHERE email IN ('admin@demo.com', 'budi@demo.com', 'siti@demo.com', 'andi@demo.com');
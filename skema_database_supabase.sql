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
CREATE INDEX IF NOT EXISTS idx_tools_type ON public.tools (type);

-- =====================================================================
-- ROW LEVEL SECURITY (RLS)
-- =====================================================================
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tools ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.password_reset_requests ENABLE ROW LEVEL SECURITY;

-- Policy dasar (izinkan baca/tulis untuk tahap awal integrasi anon/authenticated)
-- Untuk produksi penuh, disarankan membatasi write hanya untuk role admin via Supabase Auth.
CREATE POLICY "Allow read categories" ON public.categories FOR SELECT USING (true);
CREATE POLICY "Allow all categories" ON public.categories FOR ALL USING (true);

CREATE POLICY "Allow read tools" ON public.tools FOR SELECT USING (true);
CREATE POLICY "Allow all tools" ON public.tools FOR ALL USING (true);

CREATE POLICY "Allow read users" ON public.users FOR SELECT USING (true);
CREATE POLICY "Allow all users" ON public.users FOR ALL USING (true);

CREATE POLICY "Allow insert reset requests" ON public.password_reset_requests FOR INSERT WITH CHECK (true);
CREATE POLICY "Allow all reset requests" ON public.password_reset_requests FOR ALL USING (true);

-- =====================================================================
-- SEED DATA AWAL (KATEGORI & AKUN DEMO)
-- =====================================================================
INSERT INTO public.categories (id, name, description) VALUES
    ('cat_bisnis', 'Bisnis & Konten', 'Tools marketing, copywriting, FYP, dan penjualan.'),
    ('cat_desain', 'Desain & Visual', 'Studio produk, mockup, logo, poster & infografis.'),
    ('cat_islami', 'Islami & Keluarga', 'Kajian, Sirah, Nabi, Ramadhan & hubungan pasutri.'),
    ('cat_edukasi', 'Edukasi & Anak', 'Matematika SD, cerita anak, quiz, anatomi & safety.'),
    ('cat_life', 'Lifestyle & Produktivitas', 'Diet, resep dapur, keuangan, karir & notulensi.')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.users (id, name, email, password_hash, role, status, categories) VALUES
    ('u_admin', 'Administrator', 'admin@demo.com', 'admin123', 'admin', 'active', '["cat_bisnis","cat_desain","cat_islami","cat_edukasi","cat_life"]'::jsonb),
    ('u_budi', 'Budi Santoso', 'budi@demo.com', 'member123', 'member', 'active', '["cat_bisnis","cat_desain"]'::jsonb),
    ('u_siti', 'Siti Aminah', 'siti@demo.com', 'member123', 'member', 'active', '["cat_islami","cat_edukasi"]'::jsonb),
    ('u_andi', 'Andi Wijaya', 'andi@demo.com', 'member123', 'member', 'active', '["cat_life","cat_bisnis"]'::jsonb)
ON CONFLICT (email) DO NOTHING;
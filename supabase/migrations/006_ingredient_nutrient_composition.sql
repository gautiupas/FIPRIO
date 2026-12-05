
-- =====================================================
-- MIGRATION 006: INGREDIENT NUTRIENT COMPOSITION
-- =====================================================

-- 1. NUTRITION DATA SOURCES

CREATE TABLE IF NOT EXISTS public.nutrition_data_sources (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    source_code TEXT NOT NULL UNIQUE,
    source_name TEXT NOT NULL,
    source_type TEXT NOT NULL
        CHECK (source_type IN (
            'database',
            'laboratory',
            'supplier',
            'government',
            'research',
            'other'
        )),

    organization_name TEXT,
    reference_url TEXT,
    source_version TEXT,
    description TEXT,

    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_nutrition_sources_status
ON public.nutrition_data_sources(status);

ALTER TABLE public.nutrition_data_sources
ENABLE ROW LEVEL SECURITY;


-- 2. INGREDIENT PREPARATION STATES

CREATE TABLE IF NOT EXISTS public.preparation_states (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    state_code TEXT NOT NULL UNIQUE,
    state_name TEXT NOT NULL,
    description TEXT,

    is_raw BOOLEAN NOT NULL DEFAULT FALSE,

    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    display_order INTEGER NOT NULL DEFAULT 0,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_preparation_states_status
ON public.preparation_states(status);

CREATE TABLE IF NOT EXISTS public.ingredient_preparation_states (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    ingredient_id UUID NOT NULL
        REFERENCES public.ingredients(id) ON DELETE RESTRICT,

    preparation_state_id UUID NOT NULL
        REFERENCES public.preparation_states(id) ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_ingredient_preparation_state
        UNIQUE (ingredient_id, preparation_state_id)
);

CREATE INDEX IF NOT EXISTS idx_ingredient_preparation_ingredient
ON public.ingredient_preparation_states(ingredient_id);

ALTER TABLE public.preparation_states
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.ingredient_preparation_states
ENABLE ROW LEVEL SECURITY;

-- Initial preparation states

INSERT INTO public.preparation_states
    (state_code, state_name, description, is_raw, display_order)
VALUES
    ('RAW', 'Raw', 'Uncooked ingredient in its raw state', TRUE, 1),
    ('BOILED', 'Boiled', 'Ingredient prepared by boiling in water', FALSE, 2),
    ('STEAMED', 'Steamed', 'Ingredient prepared using steam', FALSE, 3),
    ('BAKED', 'Baked', 'Ingredient prepared using dry oven heat', FALSE, 4),
    ('ROASTED', 'Roasted', 'Ingredient prepared using roasting heat', FALSE, 5),
    ('GRILLED', 'Grilled', 'Ingredient prepared using direct grill heat', FALSE, 6),
    ('SAUTEED', 'Sauteed', 'Ingredient cooked in a pan with or without added fat', FALSE, 7),
    ('FRIED', 'Fried', 'Ingredient prepared by frying', FALSE, 8)
ON CONFLICT (state_code) DO NOTHING;

-- 3. INGREDIENT NUTRITION PROFILES

CREATE TABLE IF NOT EXISTS public.ingredient_nutrition_profiles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    ingredient_id UUID NOT NULL
        REFERENCES public.ingredients(id) ON DELETE RESTRICT,

    preparation_state_id UUID NOT NULL
        REFERENCES public.preparation_states(id) ON DELETE RESTRICT,

    source_id UUID NOT NULL
        REFERENCES public.nutrition_data_sources(id) ON DELETE RESTRICT,

    profile_version INTEGER NOT NULL DEFAULT 1
        CHECK (profile_version > 0),

    basis_quantity_g NUMERIC(10,3) NOT NULL DEFAULT 100
        CHECK (basis_quantity_g > 0),

    edible_portion_percentage NUMERIC(5,2)
        CHECK (
            edible_portion_percentage IS NULL
            OR edible_portion_percentage BETWEEN 0 AND 100
        ),

    source_reference TEXT,
    source_notes TEXT,

    verification_status TEXT NOT NULL DEFAULT 'draft'
        CHECK (verification_status IN (
            'draft',
            'pending',
            'verified',
            'rejected'
        )),

    approval_status TEXT NOT NULL DEFAULT 'pending'
        CHECK (approval_status IN (
            'pending',
            'approved',
            'rejected'
        )),

    verified_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    verified_at TIMESTAMPTZ,

    approved_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,

    is_current BOOLEAN NOT NULL DEFAULT TRUE,

    valid_from DATE NOT NULL DEFAULT CURRENT_DATE,
    valid_until DATE,

    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_ingredient_nutrition_profile_version
        UNIQUE (
            ingredient_id,
            preparation_state_id,
            source_id,
            profile_version
        ),

    CONSTRAINT chk_profile_validity_dates
        CHECK (valid_until IS NULL OR valid_until >= valid_from)
);

CREATE INDEX IF NOT EXISTS idx_nutrition_profiles_ingredient
ON public.ingredient_nutrition_profiles(ingredient_id);

CREATE INDEX IF NOT EXISTS idx_nutrition_profiles_preparation
ON public.ingredient_nutrition_profiles(preparation_state_id);

CREATE INDEX IF NOT EXISTS idx_nutrition_profiles_source
ON public.ingredient_nutrition_profiles(source_id);

CREATE INDEX IF NOT EXISTS idx_nutrition_profiles_status
ON public.ingredient_nutrition_profiles(
    verification_status,
    approval_status
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_current_ingredient_nutrition_profile
ON public.ingredient_nutrition_profiles(
    ingredient_id,
    preparation_state_id,
    source_id
)
WHERE is_current = TRUE;

-- 4. INGREDIENT NUTRIENT VALUES

CREATE TABLE IF NOT EXISTS public.ingredient_nutrient_values (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    nutrition_profile_id UUID NOT NULL
        REFERENCES public.ingredient_nutrition_profiles(id)
        ON DELETE RESTRICT,

    nutrient_id BIGINT NOT NULL
        REFERENCES public.nutrients(id)
        ON DELETE RESTRICT,

    nutrient_value NUMERIC(14,6) NOT NULL
        CHECK (nutrient_value >= 0),

    data_notes TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_profile_nutrient
        UNIQUE (nutrition_profile_id, nutrient_id)
);

CREATE INDEX IF NOT EXISTS idx_nutrient_values_profile
ON public.ingredient_nutrient_values(nutrition_profile_id);

CREATE INDEX IF NOT EXISTS idx_nutrient_values_nutrient
ON public.ingredient_nutrient_values(nutrient_id);

ALTER TABLE public.ingredient_nutrient_values
ENABLE ROW LEVEL SECURITY;

-- 5. ROW LEVEL SECURITY POLICIES

-- Nutrition data sources: authenticated users can view sources.
CREATE POLICY "Authenticated users can view nutrition sources"
ON public.nutrition_data_sources
FOR SELECT TO authenticated
USING (true);

CREATE POLICY "Admins can manage nutrition sources"
ON public.nutrition_data_sources
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- Preparation states: authenticated users can view states.
CREATE POLICY "Authenticated users can view preparation states"
ON public.preparation_states
FOR SELECT TO authenticated
USING (true);

CREATE POLICY "Admins can manage preparation states"
ON public.preparation_states
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- Ingredient preparation mappings.
CREATE POLICY "Authenticated users can view ingredient preparation states"
ON public.ingredient_preparation_states
FOR SELECT TO authenticated
USING (true);

CREATE POLICY "Admins can manage ingredient preparation states"
ON public.ingredient_preparation_states
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- Nutrition profiles: users can view only verified and approved profiles.
CREATE POLICY "Users can view approved nutrition profiles"
ON public.ingredient_nutrition_profiles
FOR SELECT TO authenticated
USING (
    (
        verification_status = 'verified'
        AND approval_status = 'approved'
    )
    OR public.has_role('admin')
    OR public.has_role('super_admin')
);

CREATE POLICY "Admins can manage nutrition profiles"
ON public.ingredient_nutrition_profiles
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- Nutrient values: users can view values only when their
-- associated nutrition profile is verified and approved.
CREATE POLICY "Users can view approved nutrient values"
ON public.ingredient_nutrient_values
FOR SELECT TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.ingredient_nutrition_profiles p
        WHERE p.id = nutrition_profile_id
          AND p.verification_status = 'verified'
          AND p.approval_status = 'approved'
    )
    OR public.has_role('admin')
    OR public.has_role('super_admin')
);

CREATE POLICY "Admins can manage nutrient values"
ON public.ingredient_nutrient_values
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- 6. INITIAL NUTRITION DATA SOURCES

INSERT INTO public.nutrition_data_sources
    (
        source_code,
        source_name,
        source_type,
        organization_name,
        source_version,
        description
    )
VALUES
    (
        'IFCT_2017',
        'Indian Food Composition Tables',
        'government',
        'National Institute of Nutrition, India',
        '2017',
        'Indian food composition reference published by NIN'
    ),
    (
        'USDA_FDC',
        'USDA FoodData Central',
        'government',
        'United States Department of Agriculture',
        NULL,
        'USDA food composition and nutrient reference database'
    ),
    (
        'LAB_ANALYSIS',
        'Laboratory Analysis',
        'laboratory',
        NULL,
        NULL,
        'Nutrition values obtained through laboratory analysis'
    ),
    (
        'SUPPLIER_DATA',
        'Supplier Nutrition Data',
        'supplier',
        NULL,
        NULL,
        'Nutrition information supplied by ingredient vendors'
    )
ON CONFLICT (source_code) DO NOTHING;

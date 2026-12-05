
-- =====================================================
-- MIGRATION 007: COOKING METHODS AND NUTRIENT RETENTION
-- =====================================================

-- 1. COOKING METHODS MASTER

CREATE TABLE IF NOT EXISTS public.cooking_methods (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    method_code TEXT NOT NULL UNIQUE,
    method_name TEXT NOT NULL,

    method_category TEXT NOT NULL
        CHECK (method_category IN (
            'moist_heat',
            'dry_heat',
            'fat_based',
            'pressure',
            'other'
        )),

    description TEXT,

    requires_added_water BOOLEAN NOT NULL DEFAULT FALSE,
    requires_added_fat BOOLEAN NOT NULL DEFAULT FALSE,

    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    display_order INTEGER NOT NULL DEFAULT 0,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cooking_methods_status
ON public.cooking_methods(status);

CREATE INDEX IF NOT EXISTS idx_cooking_methods_category
ON public.cooking_methods(method_category);

ALTER TABLE public.cooking_methods
ENABLE ROW LEVEL SECURITY;

-- 2. COOKING PARAMETERS

CREATE TABLE IF NOT EXISTS public.cooking_parameters (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    cooking_method_id UUID NOT NULL
        REFERENCES public.cooking_methods(id) ON DELETE RESTRICT,

    parameter_name TEXT NOT NULL,

    temperature_celsius NUMERIC(7,2)
        CHECK (
            temperature_celsius IS NULL
            OR temperature_celsius >= 0
        ),

    duration_minutes NUMERIC(10,2)
        CHECK (
            duration_minutes IS NULL
            OR duration_minutes >= 0
        ),

    pressure_kpa NUMERIC(10,2)
        CHECK (
            pressure_kpa IS NULL
            OR pressure_kpa >= 0
        ),

    water_ratio NUMERIC(10,4)
        CHECK (
            water_ratio IS NULL
            OR water_ratio >= 0
        ),

    added_fat_ratio NUMERIC(10,4)
        CHECK (
            added_fat_ratio IS NULL
            OR added_fat_ratio >= 0
        ),

    equipment TEXT,
    notes TEXT,

    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cooking_parameters_method
ON public.cooking_parameters(cooking_method_id);

CREATE INDEX IF NOT EXISTS idx_cooking_parameters_status
ON public.cooking_parameters(status);

ALTER TABLE public.cooking_parameters
ENABLE ROW LEVEL SECURITY;

-- 3. COOKING YIELD FACTORS

CREATE TABLE IF NOT EXISTS public.cooking_yield_factors (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    ingredient_id UUID NOT NULL
        REFERENCES public.ingredients(id) ON DELETE RESTRICT,

    cooking_method_id UUID NOT NULL
        REFERENCES public.cooking_methods(id) ON DELETE RESTRICT,

    cooking_parameter_id UUID
        REFERENCES public.cooking_parameters(id) ON DELETE RESTRICT,

    raw_preparation_state_id UUID NOT NULL
        REFERENCES public.preparation_states(id) ON DELETE RESTRICT,

    cooked_preparation_state_id UUID NOT NULL
        REFERENCES public.preparation_states(id) ON DELETE RESTRICT,

    source_id UUID NOT NULL
        REFERENCES public.nutrition_data_sources(id) ON DELETE RESTRICT,

    input_weight_g NUMERIC(12,3) NOT NULL DEFAULT 100
        CHECK (input_weight_g > 0),

    output_weight_g NUMERIC(12,3) NOT NULL
        CHECK (output_weight_g > 0),

    yield_factor NUMERIC(12,6)
        GENERATED ALWAYS AS (
            output_weight_g / input_weight_g
        ) STORED,

    source_reference TEXT,
    notes TEXT,

    record_version INTEGER NOT NULL DEFAULT 1
        CHECK (record_version > 0),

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

    is_current BOOLEAN NOT NULL DEFAULT TRUE,

    valid_from DATE NOT NULL DEFAULT CURRENT_DATE,
    valid_until DATE,

    verified_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    verified_at TIMESTAMPTZ,

    approved_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,

    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_different_preparation_states
        CHECK (
            raw_preparation_state_id <> cooked_preparation_state_id
        ),

    CONSTRAINT chk_yield_validity_dates
        CHECK (valid_until IS NULL OR valid_until >= valid_from)
);

CREATE INDEX IF NOT EXISTS idx_yield_factors_ingredient
ON public.cooking_yield_factors(ingredient_id);

CREATE INDEX IF NOT EXISTS idx_yield_factors_method
ON public.cooking_yield_factors(cooking_method_id);

CREATE INDEX IF NOT EXISTS idx_yield_factors_status
ON public.cooking_yield_factors(
    verification_status,
    approval_status
);
 
ALTER TABLE public.cooking_yield_factors
ENABLE ROW LEVEL SECURITY;

-- 4. NUTRIENT RETENTION FACTORS

CREATE TABLE IF NOT EXISTS public.nutrient_retention_factors (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    ingredient_id UUID NOT NULL
        REFERENCES public.ingredients(id) ON DELETE RESTRICT,

    nutrient_id BIGINT NOT NULL
        REFERENCES public.nutrients(id) ON DELETE RESTRICT,

    cooking_method_id UUID NOT NULL
        REFERENCES public.cooking_methods(id) ON DELETE RESTRICT,

    cooking_parameter_id UUID
        REFERENCES public.cooking_parameters(id) ON DELETE RESTRICT,

    raw_preparation_state_id UUID NOT NULL
        REFERENCES public.preparation_states(id) ON DELETE RESTRICT,

    cooked_preparation_state_id UUID NOT NULL
        REFERENCES public.preparation_states(id) ON DELETE RESTRICT,

    source_id UUID NOT NULL
        REFERENCES public.nutrition_data_sources(id) ON DELETE RESTRICT,

    retention_percentage NUMERIC(7,4) NOT NULL
        CHECK (retention_percentage BETWEEN 0 AND 100),

    source_reference TEXT,
    notes TEXT,

    record_version INTEGER NOT NULL DEFAULT 1
        CHECK (record_version > 0),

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

    is_current BOOLEAN NOT NULL DEFAULT TRUE,

    valid_from DATE NOT NULL DEFAULT CURRENT_DATE,
    valid_until DATE,

    verified_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    verified_at TIMESTAMPTZ,

    approved_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,

    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_nutrient_retention_version
        UNIQUE (
            ingredient_id,
            nutrient_id,
            cooking_method_id,
            raw_preparation_state_id,
            cooked_preparation_state_id,
            source_id,
            record_version
        ),

    CONSTRAINT chk_retention_different_states
        CHECK (
            raw_preparation_state_id <> cooked_preparation_state_id
        ),

    CONSTRAINT chk_retention_validity_dates
        CHECK (valid_until IS NULL OR valid_until >= valid_from)
);

CREATE INDEX IF NOT EXISTS idx_retention_ingredient
ON public.nutrient_retention_factors(ingredient_id);

CREATE INDEX IF NOT EXISTS idx_retention_nutrient
ON public.nutrient_retention_factors(nutrient_id);

CREATE INDEX IF NOT EXISTS idx_retention_method
ON public.nutrient_retention_factors(cooking_method_id);

CREATE INDEX IF NOT EXISTS idx_retention_status
ON public.nutrient_retention_factors(
    verification_status,
    approval_status
);

ALTER TABLE public.nutrient_retention_factors
ENABLE ROW LEVEL SECURITY;

-- 5. ROW LEVEL SECURITY POLICIES

-- Cooking methods
CREATE POLICY "Authenticated users can view cooking methods"
ON public.cooking_methods
FOR SELECT TO authenticated
USING (true);

CREATE POLICY "Admins can manage cooking methods"
ON public.cooking_methods
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- Cooking parameters
CREATE POLICY "Authenticated users can view cooking parameters"
ON public.cooking_parameters
FOR SELECT TO authenticated
USING (true);

CREATE POLICY "Admins can manage cooking parameters"
ON public.cooking_parameters
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- Cooking yield factors
CREATE POLICY "Users can view approved cooking yield factors"
ON public.cooking_yield_factors
FOR SELECT TO authenticated
USING (
    (
        verification_status = 'verified'
        AND approval_status = 'approved'
    )
    OR public.has_role('admin')
    OR public.has_role('super_admin')
);

CREATE POLICY "Admins can manage cooking yield factors"
ON public.cooking_yield_factors
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- Nutrient retention factors
CREATE POLICY "Users can view approved nutrient retention factors"
ON public.nutrient_retention_factors
FOR SELECT TO authenticated
USING (
    (
        verification_status = 'verified'
        AND approval_status = 'approved'
    )
    OR public.has_role('admin')
    OR public.has_role('super_admin')
);

CREATE POLICY "Admins can manage nutrient retention factors"
ON public.nutrient_retention_factors
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- 6. INITIAL COOKING METHODS

INSERT INTO public.cooking_methods
    (
        method_code,
        method_name,
        method_category,
        description,
        requires_added_water,
        requires_added_fat,
        display_order
    )
VALUES
    ('BOILING', 'Boiling', 'moist_heat',
     'Cooking food in boiling liquid', TRUE, FALSE, 1),

    ('STEAMING', 'Steaming', 'moist_heat',
     'Cooking food using steam', TRUE, FALSE, 2),

    ('BLANCHING', 'Blanching', 'moist_heat',
     'Brief cooking in boiling water followed by cooling', TRUE, FALSE, 3),

    ('BAKING', 'Baking', 'dry_heat',
     'Cooking food using dry oven heat', FALSE, FALSE, 4),

    ('ROASTING', 'Roasting', 'dry_heat',
     'Cooking food using dry radiant heat', FALSE, FALSE, 5),

    ('GRILLING', 'Grilling', 'dry_heat',
     'Cooking food using direct heat', FALSE, FALSE, 6),

    ('SAUTEING', 'Sauteing', 'fat_based',
     'Cooking food quickly in a pan with a small amount of fat', FALSE, TRUE, 7),

    ('DEEP_FRYING', 'Deep Frying', 'fat_based',
     'Cooking food immersed in hot oil', FALSE, TRUE, 8),

    ('PRESSURE_COOKING', 'Pressure Cooking', 'pressure',
     'Cooking food under elevated pressure', TRUE, FALSE, 9)

ON CONFLICT (method_code) DO NOTHING;

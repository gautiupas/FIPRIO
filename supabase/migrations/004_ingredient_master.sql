
-- =====================================================
-- FIPRIO DATABASE
-- Migration: 004_ingredient_master
-- Purpose: Ingredient and measurement master
-- =====================================================

-- 1. INGREDIENT CATEGORIES

CREATE TABLE public.ingredient_categories (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_code TEXT NOT NULL UNIQUE,
    category_name TEXT NOT NULL,
    description TEXT,
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. MEASUREMENT UNITS

CREATE TABLE public.measurement_units (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    unit_code TEXT NOT NULL UNIQUE,
    unit_name TEXT NOT NULL,
    unit_type TEXT NOT NULL
        CHECK (
            unit_type IN (
                'weight',
                'volume',
                'count',
                'other'
            )
        ),
    base_unit_code TEXT,
    conversion_factor NUMERIC(18,8),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. INGREDIENT MASTER

CREATE TABLE public.ingredients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ingredient_code TEXT NOT NULL UNIQUE,
    ingredient_name TEXT NOT NULL,
    category_id BIGINT REFERENCES public.ingredient_categories(id)
        ON DELETE RESTRICT,
    description TEXT,
    scientific_name TEXT,
    common_names TEXT[],
    default_unit_id BIGINT REFERENCES public.measurement_units(id)
        ON DELETE RESTRICT,
    edible_portion_percentage NUMERIC(5,2)
        CHECK (
            edible_portion_percentage >= 0
            AND edible_portion_percentage <= 100
        ),
    storage_type TEXT
        CHECK (
            storage_type IN (
                'ambient',
                'refrigerated',
                'frozen',
                'other'
            )
        ),
    shelf_life_days INTEGER
        CHECK (shelf_life_days IS NULL OR shelf_life_days >= 0),
    allergen_flag BOOLEAN NOT NULL DEFAULT FALSE,
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (
            status IN (
                'active',
                'inactive',
                'discontinued'
            )
        ),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. INGREDIENT-SPECIFIC UNITS

CREATE TABLE public.ingredient_units (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ingredient_id UUID NOT NULL REFERENCES public.ingredients(id)
        ON DELETE CASCADE,
    unit_id BIGINT NOT NULL REFERENCES public.measurement_units(id)
        ON DELETE RESTRICT,
    grams_equivalent NUMERIC(18,6),
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (ingredient_id, unit_id),
    CHECK (grams_equivalent IS NULL OR grams_equivalent > 0)
);

-- Only one default unit per ingredient.

CREATE UNIQUE INDEX idx_ingredient_units_default
ON public.ingredient_units(ingredient_id)
WHERE is_default = TRUE;

-- 5. PERFORMANCE INDEXES

CREATE INDEX idx_ingredients_name
ON public.ingredients(ingredient_name);

CREATE INDEX idx_ingredients_category
ON public.ingredients(category_id);

CREATE INDEX idx_ingredients_status
ON public.ingredients(status);

CREATE INDEX idx_ingredient_units_ingredient
ON public.ingredient_units(ingredient_id);

-- 6. INITIAL INGREDIENT CATEGORIES

INSERT INTO public.ingredient_categories
    (category_code, category_name, description)
VALUES
    ('vegetables', 'Vegetables', 'Fresh and processed vegetables'),
    ('fruits', 'Fruits', 'Fresh and processed fruits'),
    ('grains', 'Grains and Cereals', 'Rice, wheat and other grains'),
    ('pulses', 'Pulses and Legumes', 'Lentils, beans and legumes'),
    ('nuts_seeds', 'Nuts and Seeds', 'Nuts and edible seeds'),
    ('dairy', 'Dairy Products', 'Milk and dairy ingredients'),
    ('herbs_spices', 'Herbs and Spices', 'Fresh herbs and dried spices'),
    ('oils_fats', 'Oils and Fats', 'Cooking oils and edible fats'),
    ('other', 'Other Ingredients', 'Other food ingredients')
ON CONFLICT (category_code) DO NOTHING;

-- 7. INITIAL MEASUREMENT UNITS

INSERT INTO public.measurement_units
    (unit_code, unit_name, unit_type, base_unit_code, conversion_factor)
VALUES
    ('g', 'Gram', 'weight', 'g', 1),
    ('kg', 'Kilogram', 'weight', 'g', 1000),
    ('mg', 'Milligram', 'weight', 'g', 0.001),
    ('ml', 'Millilitre', 'volume', 'ml', 1),
    ('l', 'Litre', 'volume', 'ml', 1000),
    ('piece', 'Piece', 'count', NULL, NULL),
    ('bunch', 'Bunch', 'count', NULL, NULL),
    ('cup', 'Cup', 'volume', 'ml', 240),
    ('tbsp', 'Tablespoon', 'volume', 'ml', 15),
    ('tsp', 'Teaspoon', 'volume', 'ml', 5)
ON CONFLICT (unit_code) DO NOTHING;

-- 8. ENABLE ROW LEVEL SECURITY

ALTER TABLE public.ingredient_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.measurement_units ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ingredients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ingredient_units ENABLE ROW LEVEL SECURITY;

-- 9. INITIAL ACCESS POLICIES

CREATE POLICY "Authenticated users can view ingredient categories"
ON public.ingredient_categories
FOR SELECT TO authenticated
USING (true);

CREATE POLICY "Authenticated users can view measurement units"
ON public.measurement_units
FOR SELECT TO authenticated
USING (true);

CREATE POLICY "Authenticated users can view ingredients"
ON public.ingredients
FOR SELECT TO authenticated
USING (true);

CREATE POLICY "Authenticated users can view ingredient units"
ON public.ingredient_units
FOR SELECT TO authenticated
USING (true);

CREATE POLICY "Admins can manage ingredient categories"
ON public.ingredient_categories
FOR ALL TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
)
WITH CHECK (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

CREATE POLICY "Admins can manage measurement units"
ON public.measurement_units
FOR ALL TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
)
WITH CHECK (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

CREATE POLICY "Admins can manage ingredients"
ON public.ingredients
FOR ALL TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
)
WITH CHECK (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

CREATE POLICY "Admins can manage ingredient units"
ON public.ingredient_units
FOR ALL TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
)
WITH CHECK (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

-- END OF MIGRATION 004

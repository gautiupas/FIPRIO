
-- =====================================================
-- FIPRIO DATABASE
-- Migration: 005_nutrient_master
-- Purpose: Nutrient categories and nutrient definitions
-- =====================================================

-- 1. NUTRIENT CATEGORIES

CREATE TABLE public.nutrient_categories (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_code TEXT NOT NULL UNIQUE,
    category_name TEXT NOT NULL,
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. NUTRIENT MASTER

CREATE TABLE public.nutrients (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nutrient_code TEXT NOT NULL UNIQUE,
    nutrient_name TEXT NOT NULL,
    category_id BIGINT NOT NULL
        REFERENCES public.nutrient_categories(id)
        ON DELETE RESTRICT,
    unit_code TEXT NOT NULL
        REFERENCES public.measurement_units(unit_code)
        ON DELETE RESTRICT,
    description TEXT,
    data_type TEXT NOT NULL DEFAULT 'numeric'
        CHECK (data_type IN ('numeric', 'boolean')),
    is_energy BOOLEAN NOT NULL DEFAULT FALSE,
    display_order INTEGER NOT NULL DEFAULT 0,
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. INDEXES

CREATE INDEX idx_nutrients_category
ON public.nutrients(category_id);

CREATE INDEX idx_nutrients_name
ON public.nutrients(nutrient_name);

CREATE INDEX idx_nutrients_status
ON public.nutrients(status);

-- 4. INITIAL NUTRIENT CATEGORIES

INSERT INTO public.nutrient_categories
    (category_code, category_name, description)
VALUES
    ('energy', 'Energy', 'Energy content of food'),
    ('macronutrients', 'Macronutrients', 'Protein, carbohydrates and fats'),
    ('fibre', 'Dietary Fibre', 'Soluble and insoluble fibre'),
    ('vitamins', 'Vitamins', 'Essential vitamins'),
    ('minerals', 'Minerals', 'Essential dietary minerals'),
    ('fatty_acids', 'Fatty Acids', 'Individual fatty acid composition'),
    ('amino_acids', 'Amino Acids', 'Individual amino acid composition'),
    ('other', 'Other Nutrients', 'Other nutritional components')
ON CONFLICT (category_code) DO NOTHING;

-- 4A. ADDITIONAL NUTRITION MEASUREMENT UNITS

INSERT INTO public.measurement_units
    (unit_code, unit_name, unit_type, base_unit_code, conversion_factor)
VALUES
    ('kcal', 'Kilocalorie', 'other', NULL, NULL),
    ('mcg', 'Microgram', 'weight', 'g', 0.000001)
ON CONFLICT (unit_code) DO NOTHING;

-- 5. INITIAL NUTRIENT DEFINITIONS

INSERT INTO public.nutrients
    (nutrient_code, nutrient_name, category_id, unit_code, description, is_energy, display_order)
VALUES
    ('ENERGY_KCAL', 'Energy', (SELECT id FROM public.nutrient_categories WHERE category_code = 'energy'), 'kcal', 'Energy content in kilocalories', TRUE, 1),

    ('PROTEIN', 'Protein', (SELECT id FROM public.nutrient_categories WHERE category_code = 'macronutrients'), 'g', 'Total protein', FALSE, 2),

    ('CARBS', 'Total Carbohydrates', (SELECT id FROM public.nutrient_categories WHERE category_code = 'macronutrients'), 'g', 'Total carbohydrates', FALSE, 3),

    ('TOTAL_SUGARS', 'Total Sugars', (SELECT id FROM public.nutrient_categories WHERE category_code = 'macronutrients'), 'g', 'Total sugars', FALSE, 4),

    ('ADDED_SUGARS', 'Added Sugars', (SELECT id FROM public.nutrient_categories WHERE category_code = 'macronutrients'), 'g', 'Added sugars', FALSE, 5),

    ('TOTAL_FAT', 'Total Fat', (SELECT id FROM public.nutrient_categories WHERE category_code = 'macronutrients'), 'g', 'Total fat content', FALSE, 6),

    ('SATURATED_FAT', 'Saturated Fat', (SELECT id FROM public.nutrient_categories WHERE category_code = 'fatty_acids'), 'g', 'Saturated fatty acids', FALSE, 7),

    ('MONOUNSAT_FAT', 'Monounsaturated Fat', (SELECT id FROM public.nutrient_categories WHERE category_code = 'fatty_acids'), 'g', 'Monounsaturated fatty acids', FALSE, 8),

    ('POLYUNSAT_FAT', 'Polyunsaturated Fat', (SELECT id FROM public.nutrient_categories WHERE category_code = 'fatty_acids'), 'g', 'Polyunsaturated fatty acids', FALSE, 9),

    ('TRANS_FAT', 'Trans Fat', (SELECT id FROM public.nutrient_categories WHERE category_code = 'fatty_acids'), 'g', 'Trans fatty acids', FALSE, 10),

    ('FIBRE', 'Dietary Fibre', (SELECT id FROM public.nutrient_categories WHERE category_code = 'fibre'), 'g', 'Total dietary fibre', FALSE, 11),

    ('VITAMIN_A', 'Vitamin A', (SELECT id FROM public.nutrient_categories WHERE category_code = 'vitamins'), 'mcg', 'Vitamin A expressed in micrograms RAE', FALSE, 12),

    ('VITAMIN_C', 'Vitamin C', (SELECT id FROM public.nutrient_categories WHERE category_code = 'vitamins'), 'mg', 'Ascorbic acid', FALSE, 13),

    ('VITAMIN_D', 'Vitamin D', (SELECT id FROM public.nutrient_categories WHERE category_code = 'vitamins'), 'mcg', 'Vitamin D', FALSE, 14),

    ('VITAMIN_E', 'Vitamin E', (SELECT id FROM public.nutrient_categories WHERE category_code = 'vitamins'), 'mg', 'Vitamin E', FALSE, 15),

    ('VITAMIN_K', 'Vitamin K', (SELECT id FROM public.nutrient_categories WHERE category_code = 'vitamins'), 'mcg', 'Vitamin K', FALSE, 16),

    ('VITAMIN_B1', 'Vitamin B1 - Thiamin', (SELECT id FROM public.nutrient_categories WHERE category_code = 'vitamins'), 'mg', 'Thiamin', FALSE, 17),

    ('VITAMIN_B2', 'Vitamin B2 - Riboflavin', (SELECT id FROM public.nutrient_categories WHERE category_code = 'vitamins'), 'mg', 'Riboflavin', FALSE, 18),

    ('VITAMIN_B3', 'Vitamin B3 - Niacin', (SELECT id FROM public.nutrient_categories WHERE category_code = 'vitamins'), 'mg', 'Niacin', FALSE, 19),

    ('VITAMIN_B6', 'Vitamin B6', (SELECT id FROM public.nutrient_categories WHERE category_code = 'vitamins'), 'mg', 'Vitamin B6', FALSE, 20),

    ('VITAMIN_B9', 'Vitamin B9 - Folate', (SELECT id FROM public.nutrient_categories WHERE category_code = 'vitamins'), 'mcg', 'Folate', FALSE, 21),

    ('VITAMIN_B12', 'Vitamin B12 - Cobalamin', (SELECT id FROM public.nutrient_categories WHERE category_code = 'vitamins'), 'mcg', 'Cobalamin', FALSE, 22),

    ('CALCIUM', 'Calcium', (SELECT id FROM public.nutrient_categories WHERE category_code = 'minerals'), 'mg', 'Calcium', FALSE, 23),

    ('IRON', 'Iron', (SELECT id FROM public.nutrient_categories WHERE category_code = 'minerals'), 'mg', 'Iron', FALSE, 24),

    ('MAGNESIUM', 'Magnesium', (SELECT id FROM public.nutrient_categories WHERE category_code = 'minerals'), 'mg', 'Magnesium', FALSE, 25),

    ('PHOSPHORUS', 'Phosphorus', (SELECT id FROM public.nutrient_categories WHERE category_code = 'minerals'), 'mg', 'Phosphorus', FALSE, 26),

    ('POTASSIUM', 'Potassium', (SELECT id FROM public.nutrient_categories WHERE category_code = 'minerals'), 'mg', 'Potassium', FALSE, 27),

    ('SODIUM', 'Sodium', (SELECT id FROM public.nutrient_categories WHERE category_code = 'minerals'), 'mg', 'Sodium', FALSE, 28),

    ('ZINC', 'Zinc', (SELECT id FROM public.nutrient_categories WHERE category_code = 'minerals'), 'mg', 'Zinc', FALSE, 29),

    ('SELENIUM', 'Selenium', (SELECT id FROM public.nutrient_categories WHERE category_code = 'minerals'), 'mcg', 'Selenium', FALSE, 30),

    ('CHOLESTEROL', 'Cholesterol', (SELECT id FROM public.nutrient_categories WHERE category_code = 'other'), 'mg', 'Cholesterol', FALSE, 31),

    ('WATER', 'Water', (SELECT id FROM public.nutrient_categories WHERE category_code = 'other'), 'g', 'Water content', FALSE, 32)

ON CONFLICT (nutrient_code) DO NOTHING;

-- 6. ENABLE ROW LEVEL SECURITY

ALTER TABLE public.nutrient_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.nutrients ENABLE ROW LEVEL SECURITY;

-- 7. READ POLICIES

CREATE POLICY "Authenticated users can view nutrient categories"
ON public.nutrient_categories
FOR SELECT TO authenticated
USING (true);

CREATE POLICY "Authenticated users can view nutrients"
ON public.nutrients
FOR SELECT TO authenticated
USING (true);

-- 8. ADMIN MANAGEMENT POLICIES

CREATE POLICY "Admins can manage nutrient categories"
ON public.nutrient_categories
FOR ALL TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
)
WITH CHECK (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

CREATE POLICY "Admins can manage nutrients"
ON public.nutrients
FOR ALL TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
)
WITH CHECK (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

-- END OF MIGRATION 005

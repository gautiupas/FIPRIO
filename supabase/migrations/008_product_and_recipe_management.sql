
-- =====================================================
-- MIGRATION 008: PRODUCT AND RECIPE MANAGEMENT
-- =====================================================

-- 1. PRODUCT CATEGORIES

CREATE TABLE IF NOT EXISTS public.product_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    category_code TEXT NOT NULL UNIQUE,
    category_name TEXT NOT NULL,

    parent_category_id UUID
        REFERENCES public.product_categories(id)
        ON DELETE RESTRICT,

    description TEXT,

    display_order INTEGER NOT NULL DEFAULT 0,

    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_product_categories_parent
ON public.product_categories(parent_category_id);

CREATE INDEX IF NOT EXISTS idx_product_categories_status
ON public.product_categories(status);

ALTER TABLE public.product_categories
ENABLE ROW LEVEL SECURITY;

-- 2. PRODUCT MASTER

CREATE TABLE IF NOT EXISTS public.products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    product_code TEXT NOT NULL UNIQUE,
    product_name TEXT NOT NULL,
    description TEXT,

    category_id UUID NOT NULL
        REFERENCES public.product_categories(id)
        ON DELETE RESTRICT,

    product_type TEXT NOT NULL DEFAULT 'standard'
        CHECK (product_type IN (
            'fresh_cut',
            'ready_to_eat',
            'ready_to_cook',
            'meal_kit',
            'nutrition_bowl',
            'kitchen_essential',
            'standard'
        )),

    dietary_classification TEXT NOT NULL DEFAULT 'vegetarian'
        CHECK (dietary_classification IN (
            'vegetarian',
            'vegan',
            'contains_egg',
            'other'
        )),

    selling_unit_code TEXT NOT NULL
        REFERENCES public.measurement_units(unit_code)
        ON DELETE RESTRICT,

    selling_price NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (selling_price >= 0),

    mrp NUMERIC(12,2)
        CHECK (mrp IS NULL OR mrp >= 0),

    net_weight_g NUMERIC(12,3)
        CHECK (net_weight_g IS NULL OR net_weight_g > 0),

    image_url TEXT,

    is_featured BOOLEAN NOT NULL DEFAULT FALSE,

    status TEXT NOT NULL DEFAULT 'draft'
        CHECK (status IN (
            'draft',
            'active',
            'inactive',
            'discontinued'
        )),

    display_order INTEGER NOT NULL DEFAULT 0,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_product_mrp
        CHECK (mrp IS NULL OR mrp >= selling_price)
);

CREATE INDEX IF NOT EXISTS idx_products_category
ON public.products(category_id);

CREATE INDEX IF NOT EXISTS idx_products_status
ON public.products(status);

CREATE INDEX IF NOT EXISTS idx_products_type
ON public.products(product_type);

CREATE INDEX IF NOT EXISTS idx_products_name
ON public.products(product_name);

-- 3. RECIPE MASTER

CREATE TABLE IF NOT EXISTS public.recipes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    recipe_code TEXT NOT NULL UNIQUE,
    recipe_name TEXT NOT NULL,

    description TEXT,
    recipe_type TEXT NOT NULL DEFAULT 'standard'
        CHECK (recipe_type IN (
            'nutrition_bowl',
            'meal',
            'snack',
            'beverage',
            'preparation',
            'standard'
        )),

    preparation_instructions TEXT,

    preparation_time_minutes INTEGER NOT NULL DEFAULT 0
        CHECK (preparation_time_minutes >= 0),

    cooking_time_minutes INTEGER NOT NULL DEFAULT 0
        CHECK (cooking_time_minutes >= 0),

    standard_servings NUMERIC(8,2) NOT NULL DEFAULT 1
        CHECK (standard_servings > 0),

    expected_yield_weight_g NUMERIC(12,3)
        CHECK (
            expected_yield_weight_g IS NULL
            OR expected_yield_weight_g > 0
        ),

    recipe_version INTEGER NOT NULL DEFAULT 1
        CHECK (recipe_version > 0),

    status TEXT NOT NULL DEFAULT 'draft'
        CHECK (status IN (
            'draft',
            'under_review',
            'approved',
            'inactive',
            'discontinued'
        )),

    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_recipes_name
ON public.recipes(recipe_name);

CREATE INDEX IF NOT EXISTS idx_recipes_type
ON public.recipes(recipe_type);

CREATE INDEX IF NOT EXISTS idx_recipes_status
ON public.recipes(status);

-- 4. RECIPE INGREDIENTS

CREATE TABLE IF NOT EXISTS public.recipe_ingredients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    recipe_id UUID NOT NULL
        REFERENCES public.recipes(id) ON DELETE RESTRICT,

    ingredient_id UUID NOT NULL
        REFERENCES public.ingredients(id) ON DELETE RESTRICT,

    quantity NUMERIC(12,4) NOT NULL
        CHECK (quantity > 0),

    unit_code TEXT NOT NULL
        REFERENCES public.measurement_units(unit_code)
        ON DELETE RESTRICT,

    preparation_state_id UUID
        REFERENCES public.preparation_states(id)
        ON DELETE RESTRICT,

    cooking_method_id UUID
        REFERENCES public.cooking_methods(id)
        ON DELETE RESTRICT,

    cooking_parameter_id UUID
        REFERENCES public.cooking_parameters(id)
        ON DELETE RESTRICT,

    is_optional BOOLEAN NOT NULL DEFAULT FALSE,

    preparation_notes TEXT,

    display_order INTEGER NOT NULL DEFAULT 0,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_recipe_ingredients_recipe
ON public.recipe_ingredients(recipe_id);

CREATE INDEX IF NOT EXISTS idx_recipe_ingredients_ingredient
ON public.recipe_ingredients(ingredient_id);

CREATE INDEX IF NOT EXISTS idx_recipe_ingredients_cooking_method
ON public.recipe_ingredients(cooking_method_id);

CREATE INDEX IF NOT EXISTS idx_recipe_ingredients_preparation
ON public.recipe_ingredients(preparation_state_id);

CREATE UNIQUE INDEX IF NOT EXISTS uq_recipe_ingredient_order
ON public.recipe_ingredients(recipe_id, display_order);

-- 5. PRODUCT RECIPE MAPPING

CREATE TABLE IF NOT EXISTS public.product_recipes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    product_id UUID NOT NULL
        REFERENCES public.products(id) ON DELETE RESTRICT,

    recipe_id UUID NOT NULL
        REFERENCES public.recipes(id) ON DELETE RESTRICT,

    component_name TEXT NOT NULL DEFAULT 'Main',

    quantity_multiplier NUMERIC(10,4) NOT NULL DEFAULT 1
        CHECK (quantity_multiplier > 0),

    is_primary BOOLEAN NOT NULL DEFAULT FALSE,

    display_order INTEGER NOT NULL DEFAULT 0,

    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    valid_from DATE NOT NULL DEFAULT CURRENT_DATE,
    valid_until DATE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_product_recipe_component
        UNIQUE (product_id, recipe_id, component_name),

    CONSTRAINT chk_product_recipe_validity
        CHECK (valid_until IS NULL OR valid_until >= valid_from)
);

CREATE INDEX IF NOT EXISTS idx_product_recipes_product
ON public.product_recipes(product_id);

CREATE INDEX IF NOT EXISTS idx_product_recipes_recipe
ON public.product_recipes(recipe_id);

CREATE INDEX IF NOT EXISTS idx_product_recipes_status
ON public.product_recipes(status);

-- 6. RECIPE PREPARATION STEPS

CREATE TABLE IF NOT EXISTS public.recipe_steps (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    recipe_id UUID NOT NULL
        REFERENCES public.recipes(id) ON DELETE RESTRICT,

    step_number INTEGER NOT NULL
        CHECK (step_number > 0),

    step_title TEXT,
    instructions TEXT NOT NULL,

    cooking_method_id UUID
        REFERENCES public.cooking_methods(id)
        ON DELETE RESTRICT,

    cooking_parameter_id UUID
        REFERENCES public.cooking_parameters(id)
        ON DELETE RESTRICT,

    duration_minutes NUMERIC(10,2)
        CHECK (
            duration_minutes IS NULL
            OR duration_minutes >= 0
        ),

    temperature_celsius NUMERIC(7,2)
        CHECK (
            temperature_celsius IS NULL
            OR temperature_celsius >= 0
        ),

    equipment TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_recipe_step_number
        UNIQUE (recipe_id, step_number)
);

CREATE INDEX IF NOT EXISTS idx_recipe_steps_recipe
ON public.recipe_steps(recipe_id);

-- 7. PRODUCT NUTRITION PROFILES

CREATE TABLE IF NOT EXISTS public.product_nutrition_profiles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    product_id UUID NOT NULL
        REFERENCES public.products(id) ON DELETE RESTRICT,

    recipe_id UUID
        REFERENCES public.recipes(id) ON DELETE RESTRICT,

    product_recipe_id UUID
        REFERENCES public.product_recipes(id) ON DELETE RESTRICT,

    profile_version INTEGER NOT NULL DEFAULT 1
        CHECK (profile_version > 0),

    serving_quantity_g NUMERIC(12,4) NOT NULL
        CHECK (serving_quantity_g > 0),

    calculation_basis TEXT NOT NULL DEFAULT 'per_serving'
        CHECK (calculation_basis IN ('per_serving', 'per_100g')),

    calculation_version TEXT NOT NULL,

    calculation_notes TEXT,

    verification_status TEXT NOT NULL DEFAULT 'draft'
        CHECK (
            verification_status IN (
                'draft',
                'pending',
                'verified',
                'rejected'
            )
        ),

    approval_status TEXT NOT NULL DEFAULT 'pending'
        CHECK (
            approval_status IN (
                'pending',
                'approved',
                'rejected'
            )
        ),

    is_current BOOLEAN NOT NULL DEFAULT TRUE,

    valid_from DATE NOT NULL DEFAULT CURRENT_DATE,
    valid_until DATE,

    verified_by UUID REFERENCES auth.users(id),
    verified_at TIMESTAMPTZ,

    approved_by UUID REFERENCES auth.users(id),
    approved_at TIMESTAMPTZ,

    created_by UUID REFERENCES auth.users(id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_product_nutrition_profile_version
        UNIQUE (product_id, profile_version),

    CONSTRAINT chk_product_nutrition_validity
        CHECK (valid_until IS NULL OR valid_until >= valid_from)
);

CREATE INDEX IF NOT EXISTS idx_product_nutrition_profiles_product
ON public.product_nutrition_profiles(product_id);

CREATE INDEX IF NOT EXISTS idx_product_nutrition_profiles_status
ON public.product_nutrition_profiles(
    verification_status,
    approval_status
);

CREATE INDEX IF NOT EXISTS idx_product_nutrition_profiles_current
ON public.product_nutrition_profiles(product_id, is_current);

-- 8. PRODUCT NUTRIENT VALUES

CREATE TABLE IF NOT EXISTS public.product_nutrient_values (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    product_nutrition_profile_id UUID NOT NULL
        REFERENCES public.product_nutrition_profiles(id)
        ON DELETE RESTRICT,

    nutrient_id BIGINT NOT NULL
        REFERENCES public.nutrients(id)
        ON DELETE RESTRICT,

    nutrient_value NUMERIC(14,6) NOT NULL
        CHECK (nutrient_value >= 0),

    unit_code TEXT NOT NULL
        REFERENCES public.measurement_units(unit_code)
        ON DELETE RESTRICT,

    calculation_notes TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_product_nutrient_value
        UNIQUE (product_nutrition_profile_id, nutrient_id)
);

CREATE INDEX IF NOT EXISTS idx_product_nutrient_values_profile
ON public.product_nutrient_values(product_nutrition_profile_id);

CREATE INDEX IF NOT EXISTS idx_product_nutrient_values_nutrient
ON public.product_nutrient_values(nutrient_id);

-- 9. PRODUCT VARIANTS

CREATE TABLE IF NOT EXISTS public.product_variants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    product_id UUID NOT NULL
        REFERENCES public.products(id) ON DELETE RESTRICT,

    variant_code TEXT NOT NULL UNIQUE,

    variant_name TEXT NOT NULL,

    selling_unit_code TEXT NOT NULL
        REFERENCES public.measurement_units(unit_code)
        ON DELETE RESTRICT,

    net_weight_g NUMERIC(12,4)
        CHECK (net_weight_g IS NULL OR net_weight_g > 0),

    serving_quantity_g NUMERIC(12,4)
        CHECK (
            serving_quantity_g IS NULL
            OR serving_quantity_g > 0
        ),

    selling_price NUMERIC(12,2) NOT NULL
        CHECK (selling_price >= 0),

    mrp NUMERIC(12,2)
        CHECK (mrp IS NULL OR mrp >= selling_price),

    barcode TEXT UNIQUE,

    is_default BOOLEAN NOT NULL DEFAULT FALSE,

    display_order INTEGER NOT NULL DEFAULT 0,

    status TEXT NOT NULL DEFAULT 'active'
        CHECK (
            status IN (
                'draft',
                'active',
                'inactive',
                'discontinued'
            )
        ),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_product_variants_product
ON public.product_variants(product_id);

CREATE INDEX IF NOT EXISTS idx_product_variants_status
ON public.product_variants(status);

-- 10. PRODUCT INVENTORY

CREATE TABLE IF NOT EXISTS public.product_inventory (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    product_variant_id UUID NOT NULL
        REFERENCES public.product_variants(id)
        ON DELETE RESTRICT,

    hub_id UUID NOT NULL
        REFERENCES public.hubs(id)
        ON DELETE RESTRICT,

    quantity_on_hand NUMERIC(12,4) NOT NULL DEFAULT 0
        CHECK (quantity_on_hand >= 0),

    quantity_reserved NUMERIC(12,4) NOT NULL DEFAULT 0
        CHECK (quantity_reserved >= 0),

    reorder_level NUMERIC(12,4) NOT NULL DEFAULT 0
        CHECK (reorder_level >= 0),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_product_inventory_variant_hub
        UNIQUE (product_variant_id, hub_id),

    CONSTRAINT chk_product_inventory_reserved
        CHECK (quantity_reserved <= quantity_on_hand)
);

CREATE INDEX IF NOT EXISTS idx_product_inventory_hub
ON public.product_inventory(hub_id);

CREATE INDEX IF NOT EXISTS idx_product_inventory_variant
ON public.product_inventory(product_variant_id);


-- 11. PRODUCT MEDIA

CREATE TABLE IF NOT EXISTS public.product_media (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    product_id UUID NOT NULL
        REFERENCES public.products(id)
        ON DELETE RESTRICT,

    product_variant_id UUID
        REFERENCES public.product_variants(id)
        ON DELETE RESTRICT,

    media_type TEXT NOT NULL DEFAULT 'image'
        CHECK (media_type IN ('image', 'video')),

    media_url TEXT NOT NULL,

    alt_text TEXT,

    is_primary BOOLEAN NOT NULL DEFAULT FALSE,

    display_order INTEGER NOT NULL DEFAULT 0,

    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_product_media_product
ON public.product_media(product_id);

CREATE INDEX IF NOT EXISTS idx_product_media_variant
ON public.product_media(product_variant_id);


-- 12. ENABLE RLS ON PRODUCT AND RECIPE TABLES

ALTER TABLE public.product_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.recipes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.recipe_ingredients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_recipes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.recipe_steps ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_nutrition_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_nutrient_values ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_variants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_inventory ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_media ENABLE ROW LEVEL SECURITY;


-- PRODUCT CATEGORIES

CREATE POLICY "Authenticated users view active product categories"
ON public.product_categories
FOR SELECT TO authenticated
USING (status = 'active');

CREATE POLICY "Admins manage product categories"
ON public.product_categories
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);


-- PRODUCTS

CREATE POLICY "Authenticated users view active products"
ON public.products
FOR SELECT TO authenticated
USING (status = 'active');

CREATE POLICY "Admins manage products"
ON public.products
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);


-- RECIPES

CREATE POLICY "Authorized users view recipes"
ON public.recipes
FOR SELECT TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('nutritionist')
);

CREATE POLICY "Admins manage recipes"
ON public.recipes
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);


-- RECIPE INGREDIENTS

CREATE POLICY "Authorized users view recipe ingredients"
ON public.recipe_ingredients
FOR SELECT TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('nutritionist')
);

CREATE POLICY "Admins manage recipe ingredients"
ON public.recipe_ingredients
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);


-- PRODUCT RECIPE MAPPING

CREATE POLICY "Authorized users view product recipe mappings"
ON public.product_recipes
FOR SELECT TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('nutritionist')
);

CREATE POLICY "Admins manage product recipe mappings"
ON public.product_recipes
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);


-- RECIPE STEPS

CREATE POLICY "Authorized users view recipe steps"
ON public.recipe_steps
FOR SELECT TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('nutritionist')
);

CREATE POLICY "Admins manage recipe steps"
ON public.recipe_steps
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);


-- PRODUCT NUTRITION PROFILES

CREATE POLICY "Users view approved product nutrition profiles"
ON public.product_nutrition_profiles
FOR SELECT TO authenticated
USING (
    (
        verification_status = 'verified'
        AND approval_status = 'approved'
    )
    OR public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('nutritionist')
);

CREATE POLICY "Admins manage product nutrition profiles"
ON public.product_nutrition_profiles
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);


-- PRODUCT NUTRIENT VALUES

CREATE POLICY "Users view approved product nutrient values"
ON public.product_nutrient_values
FOR SELECT TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.product_nutrition_profiles pnp
        WHERE pnp.id = product_nutrition_profile_id
        AND (
            (
                pnp.verification_status = 'verified'
                AND pnp.approval_status = 'approved'
            )
            OR public.has_role('admin')
            OR public.has_role('super_admin')
            OR public.has_role('nutritionist')
        )
    )
);

CREATE POLICY "Admins manage product nutrient values"
ON public.product_nutrient_values
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);


-- PRODUCT VARIANTS

CREATE POLICY "Authenticated users view active product variants"
ON public.product_variants
FOR SELECT TO authenticated
USING (status = 'active');

CREATE POLICY "Admins manage product variants"
ON public.product_variants
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);


-- PRODUCT INVENTORY

CREATE POLICY "Authorized users view product inventory"
ON public.product_inventory
FOR SELECT TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('operations_manager')
    OR public.has_role('hub_manager')
);

CREATE POLICY "Admins manage product inventory"
ON public.product_inventory
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);


-- PRODUCT MEDIA

CREATE POLICY "Authenticated users view active product media"
ON public.product_media
FOR SELECT TO authenticated
USING (status = 'active');

CREATE POLICY "Admins manage product media"
ON public.product_media
FOR ALL TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
)
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- =====================================================
-- 13. DATA INTEGRITY SAFEGUARDS
-- =====================================================

-- Only one current nutrition profile per product
CREATE UNIQUE INDEX IF NOT EXISTS
uq_product_nutrition_one_current
ON public.product_nutrition_profiles(product_id)
WHERE is_current = TRUE;


-- Only one active default variant per product
CREATE UNIQUE INDEX IF NOT EXISTS
uq_product_variants_one_default
ON public.product_variants(product_id)
WHERE is_default = TRUE
AND status = 'active';


-- Only one active primary recipe per product
CREATE UNIQUE INDEX IF NOT EXISTS
uq_product_recipes_one_primary
ON public.product_recipes(product_id)
WHERE is_primary = TRUE
AND status = 'active';


-- =====================================================
-- FIPRIO DATABASE
-- Migration: 001_core_foundation
-- Purpose: Core users, roles, organizations and hubs
-- =====================================================

-- 1. USER PROFILES
-- Connected to Supabase authentication users.

CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    phone TEXT UNIQUE,
    email TEXT,
    profile_image_url TEXT,
    account_status TEXT NOT NULL DEFAULT 'active'
        CHECK (account_status IN ('active', 'inactive', 'suspended')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. ROLES
-- Defines the different access roles in FIPRIO.

CREATE TABLE public.roles (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    role_code TEXT NOT NULL UNIQUE,
    role_name TEXT NOT NULL,
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. USER ROLES
-- A user can have multiple roles.

CREATE TABLE public.user_roles (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    role_id BIGINT NOT NULL REFERENCES public.roles(id) ON DELETE RESTRICT,
    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, role_id)
);

-- 4. ORGANIZATIONS
-- Represents schools, clinics, gyms and communities.

CREATE TABLE public.organizations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_name TEXT NOT NULL,
    organization_type TEXT NOT NULL
        CHECK (
            organization_type IN (
                'community',
                'school',
                'clinic',
                'gym',
                'corporate',
                'other'
            )
        ),
    contact_person TEXT,
    contact_phone TEXT,
    contact_email TEXT,
    address_line1 TEXT,
    address_line2 TEXT,
    city TEXT,
    state TEXT,
    postal_code TEXT,
    country TEXT DEFAULT 'India',
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive', 'suspended')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. HUBS
-- Represents FIPRIO delivery and fulfilment locations.

CREATE TABLE public.hubs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES public.organizations(id)
        ON DELETE SET NULL,
    hub_name TEXT NOT NULL,
    hub_type TEXT NOT NULL
        CHECK (
            hub_type IN (
                'community',
                'school',
                'clinic',
                'gym',
                'warehouse',
                'central_kitchen',
                'other'
            )
        ),
    address_line1 TEXT,
    address_line2 TEXT,
    city TEXT,
    state TEXT,
    postal_code TEXT,
    country TEXT DEFAULT 'India',
    latitude NUMERIC(10,7),
    longitude NUMERIC(10,7),
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive', 'suspended')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 6. HUB MEMBERS
-- Connects users to hubs and defines their hub-level role.

CREATE TABLE public.hub_members (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    hub_id UUID NOT NULL REFERENCES public.hubs(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    member_role TEXT NOT NULL
        CHECK (
            member_role IN (
                'hub_admin',
                'hub_manager',
                'hub_staff',
                'delivery_partner',
                'member'
            )
        ),
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (hub_id, user_id)
);

-- 7. INDEXES
-- Improve common lookup performance.

CREATE INDEX idx_profiles_phone
    ON public.profiles(phone);

CREATE INDEX idx_user_roles_user_id
    ON public.user_roles(user_id);

CREATE INDEX idx_user_roles_role_id
    ON public.user_roles(role_id);

CREATE INDEX idx_hubs_organization_id
    ON public.hubs(organization_id);

CREATE INDEX idx_hub_members_user_id
    ON public.hub_members(user_id);

CREATE INDEX idx_hub_members_hub_id
    ON public.hub_members(hub_id);

-- 8. INITIAL SYSTEM ROLES

INSERT INTO public.roles (role_code, role_name, description)
VALUES
    ('super_admin', 'Super Administrator', 'Full platform access'),
    ('admin', 'Administrator', 'Platform administration'),
    ('operations_manager', 'Operations Manager', 'Operations management'),
    ('hub_manager', 'Hub Manager', 'Hub-level management'),
    ('hub_staff', 'Hub Staff', 'Hub operational access'),
    ('nutritionist', 'Nutritionist', 'Nutrition and wellness management'),
    ('customer', 'Customer', 'Customer application access'),
    ('delivery_partner', 'Delivery Partner', 'Delivery operations')
ON CONFLICT (role_code) DO NOTHING;

-- END OF MIGRATION 001

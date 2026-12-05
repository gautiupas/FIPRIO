
-- =====================================================
-- FIPRIO DATABASE
-- Migration: 002_row_level_security
-- Purpose: Enable RLS and establish access policies
-- =====================================================

-- 1. SECURITY HELPER
-- Checks the current authenticated user's system role.
-- SECURITY DEFINER avoids recursive RLS checks on user_roles.

CREATE OR REPLACE FUNCTION public.has_role(_role_code TEXT)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.user_roles ur
        JOIN public.roles r ON r.id = ur.role_id
        WHERE ur.user_id = (SELECT auth.uid())
          AND r.role_code = _role_code
    );
$$;

REVOKE ALL ON FUNCTION public.has_role(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.has_role(TEXT) TO authenticated;

-- 2. ENABLE ROW LEVEL SECURITY

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.organizations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.hubs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.hub_members ENABLE ROW LEVEL SECURITY;

-- 3. PROFILES POLICIES

CREATE POLICY "Users can view their own profile"
ON public.profiles
FOR SELECT
TO authenticated
USING (
    id = (SELECT auth.uid())
);

CREATE POLICY "Users can create their own profile"
ON public.profiles
FOR INSERT
TO authenticated
WITH CHECK (
    id = (SELECT auth.uid())
);

CREATE POLICY "Users can update their own profile"
ON public.profiles
FOR UPDATE
TO authenticated
USING (
    id = (SELECT auth.uid())
)
WITH CHECK (
    id = (SELECT auth.uid())
);

CREATE POLICY "Admins can manage profiles"
ON public.profiles
FOR ALL
TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
)
WITH CHECK (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

-- 4. ROLES POLICIES

CREATE POLICY "Authenticated users can view roles"
ON public.roles
FOR SELECT
TO authenticated
USING (true);

CREATE POLICY "Super admins can manage roles"
ON public.roles
FOR ALL
TO authenticated
USING (public.has_role('super_admin'))
WITH CHECK (public.has_role('super_admin'));

-- 5. USER ROLES POLICIES

CREATE POLICY "Users can view their own assigned roles"
ON public.user_roles
FOR SELECT
TO authenticated
USING (
    user_id = (SELECT auth.uid())
    OR public.has_role('super_admin')
    OR public.has_role('admin')
);

CREATE POLICY "Only super admins can manage user roles"
ON public.user_roles
FOR ALL
TO authenticated
USING (public.has_role('super_admin'))
WITH CHECK (public.has_role('super_admin'));

-- 6. ORGANIZATIONS POLICIES

CREATE POLICY "Admins can view all organizations"
ON public.organizations
FOR SELECT
TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

CREATE POLICY "Hub members can view their organizations"
ON public.organizations
FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.hubs h
        JOIN public.hub_members hm ON hm.hub_id = h.id
        WHERE h.organization_id = organizations.id
          AND hm.user_id = (SELECT auth.uid())
    )
);

CREATE POLICY "Admins can manage organizations"
ON public.organizations
FOR ALL
TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
)
WITH CHECK (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

-- 7. HUBS POLICIES

CREATE POLICY "Admins can view all hubs"
ON public.hubs
FOR SELECT
TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

CREATE POLICY "Members can view their assigned hubs"
ON public.hubs
FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.hub_members hm
        WHERE hm.hub_id = hubs.id
          AND hm.user_id = (SELECT auth.uid())
    )
);

CREATE POLICY "Admins can manage hubs"
ON public.hubs
FOR ALL
TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
)
WITH CHECK (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

-- 8. HUB MEMBERS POLICIES

CREATE POLICY "Members can view their own hub membership"
ON public.hub_members
FOR SELECT
TO authenticated
USING (
    user_id = (SELECT auth.uid())
);

CREATE POLICY "Admins can view all hub memberships"
ON public.hub_members
FOR SELECT
TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

CREATE POLICY "Admins can manage hub memberships"
ON public.hub_members
FOR ALL
TO authenticated
USING (
    public.has_role('super_admin')
    OR public.has_role('admin')
)
WITH CHECK (
    public.has_role('super_admin')
    OR public.has_role('admin')
);

-- END OF MIGRATION 002

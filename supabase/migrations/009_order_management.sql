
-- =====================================================
-- MIGRATION 009: ORDER MANAGEMENT
-- =====================================================

-- 1. CUSTOMER ORDER MASTER


CREATE TABLE IF NOT EXISTS public.customer_orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    order_number TEXT NOT NULL UNIQUE,

    customer_id UUID NOT NULL
        REFERENCES public.profiles(id)
        ON DELETE RESTRICT,

    hub_id UUID
        REFERENCES public.hubs(id)
        ON DELETE RESTRICT,

    order_status TEXT NOT NULL DEFAULT 'pending'
        CHECK (order_status IN (
            'pending',
            'confirmed',
            'processing',
            'ready_for_dispatch',
            'out_for_delivery',
            'delivered',
            'cancelled',
            'failed'
        )),

    payment_status TEXT NOT NULL DEFAULT 'pending'
        CHECK (payment_status IN (
            'pending',
            'paid',
            'failed',
            'refunded',
            'partially_refunded'
        )),

    order_channel TEXT NOT NULL DEFAULT 'mobile_app'
        CHECK (order_channel IN (
            'mobile_app',
            'admin_portal',
            'web',
            'other'
        )),

    order_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    requested_delivery_date DATE,
    requested_delivery_slot TEXT,

    delivery_address_snapshot JSONB NOT NULL,

    subtotal NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (subtotal >= 0),

    discount_amount NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (discount_amount >= 0),

    delivery_charge NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (delivery_charge >= 0),

    tax_amount NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (tax_amount >= 0),

    total_amount NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (total_amount >= 0),

    currency_code TEXT NOT NULL DEFAULT 'INR'
        CHECK (currency_code = 'INR'),

    customer_notes TEXT,

    cancellation_reason TEXT,
    cancelled_at TIMESTAMPTZ,
    cancelled_by UUID REFERENCES auth.users(id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_customer_order_total
        CHECK (
            total_amount = subtotal - discount_amount
            + delivery_charge + tax_amount
        ),

    CONSTRAINT chk_customer_order_discount
        CHECK (discount_amount <= subtotal),

    CONSTRAINT chk_customer_order_cancellation
        CHECK (
            (
                order_status = 'cancelled'
                AND cancelled_at IS NOT NULL
            )
            OR
            (
                order_status <> 'cancelled'
                AND cancelled_at IS NULL
            )
        )
);


-- 2. CUSTOMER ORDER ITEMS

CREATE TABLE IF NOT EXISTS public.order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    order_id UUID NOT NULL
        REFERENCES public.customer_orders(id)
        ON DELETE RESTRICT,

    product_id UUID NOT NULL
        REFERENCES public.products(id)
        ON DELETE RESTRICT,

    product_variant_id UUID,

    product_code_snapshot TEXT NOT NULL,
    product_name_snapshot TEXT NOT NULL,
    variant_name_snapshot TEXT,

    quantity NUMERIC(12,4) NOT NULL
        CHECK (quantity > 0),

    unit_code TEXT NOT NULL
        REFERENCES public.measurement_units(unit_code)
        ON DELETE RESTRICT,

    unit_price NUMERIC(12,2) NOT NULL
        CHECK (unit_price >= 0),

    discount_amount NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (discount_amount >= 0),

    tax_amount NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (tax_amount >= 0),

    line_total NUMERIC(12,2) NOT NULL
        CHECK (line_total >= 0),

    item_notes TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_order_items_order
ON public.order_items(order_id);

CREATE INDEX IF NOT EXISTS idx_order_items_product
ON public.order_items(product_id);

CREATE INDEX IF NOT EXISTS idx_order_items_variant
ON public.order_items(product_variant_id);

-- 3. ORDER STATUS HISTORY

CREATE TABLE IF NOT EXISTS public.order_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    order_id UUID NOT NULL
        REFERENCES public.customer_orders(id)
        ON DELETE RESTRICT,

    previous_status TEXT,

    new_status TEXT NOT NULL
        CHECK (new_status IN (
            'pending',
            'confirmed',
            'processing',
            'ready_for_dispatch',
            'out_for_delivery',
            'delivered',
            'cancelled',
            'failed'
        )),

    changed_by UUID REFERENCES auth.users(id),

    change_reason TEXT,

    changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_order_status_history_order
ON public.order_status_history(order_id);

CREATE INDEX IF NOT EXISTS idx_order_status_history_changed_at
ON public.order_status_history(changed_at);

-- 4. ORDER DELIVERY DETAILS

CREATE TABLE IF NOT EXISTS public.order_deliveries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    order_id UUID NOT NULL UNIQUE
        REFERENCES public.customer_orders(id)
        ON DELETE RESTRICT,

    hub_id UUID NOT NULL
        REFERENCES public.hubs(id)
        ON DELETE RESTRICT,

    delivery_partner_id UUID
        REFERENCES public.profiles(id)
        ON DELETE RESTRICT,

    delivery_status TEXT NOT NULL DEFAULT 'pending'
        CHECK (delivery_status IN (
            'pending',
            'assigned',
            'picked_up',
            'in_transit',
            'delivered',
            'failed',
            'returned'
        )),

    scheduled_delivery_date DATE,
    scheduled_delivery_slot TEXT,

    dispatched_at TIMESTAMPTZ,
    picked_up_at TIMESTAMPTZ,
    delivered_at TIMESTAMPTZ,

    delivery_address_snapshot JSONB NOT NULL,

    recipient_name TEXT,
    recipient_phone TEXT,

    proof_of_delivery_url TEXT,

    delivery_attempts INTEGER NOT NULL DEFAULT 0
        CHECK (delivery_attempts >= 0),

    delivery_notes TEXT,
    failure_reason TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_order_deliveries_hub
ON public.order_deliveries(hub_id);

CREATE INDEX IF NOT EXISTS idx_order_deliveries_partner
ON public.order_deliveries(delivery_partner_id);

CREATE INDEX IF NOT EXISTS idx_order_deliveries_status
ON public.order_deliveries(delivery_status);

CREATE INDEX IF NOT EXISTS idx_order_deliveries_scheduled_date
ON public.order_deliveries(scheduled_delivery_date);

-- 5. PAYMENT TRANSACTIONS

CREATE TABLE IF NOT EXISTS public.payment_transactions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    order_id UUID NOT NULL
        REFERENCES public.customer_orders(id)
        ON DELETE RESTRICT,

    transaction_reference TEXT NOT NULL UNIQUE,

    payment_gateway TEXT,

    gateway_transaction_id TEXT,

    payment_method TEXT NOT NULL
        CHECK (payment_method IN (
            'upi',
            'credit_card',
            'debit_card',
            'net_banking',
            'wallet',
            'cash',
            'other'
        )),

    transaction_type TEXT NOT NULL DEFAULT 'payment'
    CHECK (transaction_type = 'payment'),

    transaction_status TEXT NOT NULL DEFAULT 'initiated'
        CHECK (transaction_status IN (
            'initiated',
            'pending',
            'successful',
            'failed',
            'cancelled'
        )),

    amount NUMERIC(12,2) NOT NULL
        CHECK (amount > 0),

    currency_code TEXT NOT NULL DEFAULT 'INR'
    CHECK (currency_code = 'INR'),

    gateway_response JSONB,

    initiated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,

    created_by UUID REFERENCES auth.users(id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_payment_transactions_order
ON public.payment_transactions(order_id);

CREATE INDEX IF NOT EXISTS idx_payment_transactions_status
ON public.payment_transactions(transaction_status);

CREATE INDEX IF NOT EXISTS idx_payment_transactions_gateway_id
ON public.payment_transactions(gateway_transaction_id);

CREATE INDEX IF NOT EXISTS idx_payment_transactions_type
ON public.payment_transactions(transaction_type);

-- 6. ORDER REFUNDS


CREATE TABLE IF NOT EXISTS public.order_refunds (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    order_id UUID NOT NULL
        REFERENCES public.customer_orders(id)
        ON DELETE RESTRICT,

    payment_transaction_id UUID NOT NULL,

    refund_reference TEXT NOT NULL UNIQUE,

    refund_amount NUMERIC(12,2) NOT NULL
        CHECK (refund_amount > 0),

    refund_reason TEXT NOT NULL,

    refund_status TEXT NOT NULL DEFAULT 'requested'
        CHECK (refund_status IN (
            'requested',
            'approved',
            'processing',
            'completed',
            'rejected',
            'failed'
        )),

    gateway_refund_id TEXT,

    requested_by UUID REFERENCES auth.users(id),

    approved_by UUID REFERENCES auth.users(id),

    requested_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    processed_at TIMESTAMPTZ,

    rejection_reason TEXT,

    internal_notes TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_completed_refund_timestamp
        CHECK (
            refund_status <> 'completed'
            OR processed_at IS NOT NULL
        )
);


-- 7. ORDER PAYMENT SUMMARY


CREATE TABLE IF NOT EXISTS public.order_payment_summaries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    order_id UUID NOT NULL UNIQUE
        REFERENCES public.customer_orders(id)
        ON DELETE RESTRICT,

    payable_amount NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (payable_amount >= 0),

    total_paid NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (total_paid >= 0),

    total_refunded NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (total_refunded >= 0),

    balance_amount NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (balance_amount >= 0),

    payment_status TEXT NOT NULL DEFAULT 'pending'
        CHECK (payment_status IN (
            'pending',
            'paid',
            'failed',
            'refunded',
            'partially_refunded'
        )),

    last_payment_at TIMESTAMPTZ,

    last_refund_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_payment_summary_no_partial_payment
        CHECK (
            total_paid = 0
            OR total_paid = payable_amount
        ),

    CONSTRAINT chk_payment_summary_balance
        CHECK (
            balance_amount = GREATEST(payable_amount - total_paid, 0)
        ),

    CONSTRAINT chk_payment_summary_refund_limit
        CHECK (total_refunded <= total_paid)
);

CREATE INDEX IF NOT EXISTS idx_order_payment_summaries_status
ON public.order_payment_summaries(payment_status);


-- 8. DELIVERY STATUS HISTORY

CREATE TABLE IF NOT EXISTS public.delivery_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    delivery_id UUID NOT NULL
        REFERENCES public.order_deliveries(id)
        ON DELETE RESTRICT,

    previous_status TEXT,

    new_status TEXT NOT NULL
        CHECK (new_status IN (
            'pending',
            'assigned',
            'picked_up',
            'in_transit',
            'delivered',
            'failed',
            'returned'
        )),

    changed_by UUID REFERENCES auth.users(id),

    change_reason TEXT,

    changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_delivery_status_history_delivery
ON public.delivery_status_history(delivery_id);

CREATE INDEX IF NOT EXISTS idx_delivery_status_history_changed_at
ON public.delivery_status_history(changed_at);

-- 9. ORDER DISCOUNTS

CREATE TABLE IF NOT EXISTS public.order_discounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    order_id UUID NOT NULL
        REFERENCES public.customer_orders(id)
        ON DELETE RESTRICT,

    discount_code TEXT,

    discount_name TEXT NOT NULL,

    discount_type TEXT NOT NULL
        CHECK (discount_type IN (
            'percentage',
            'fixed_amount',
            'free_delivery',
            'manual_adjustment'
        )),

    discount_value NUMERIC(12,2)
        CHECK (discount_value IS NULL OR discount_value >= 0),

    discount_amount NUMERIC(12,2) NOT NULL
        CHECK (discount_amount > 0),

    applied_by UUID REFERENCES auth.users(id),

    discount_notes TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_order_discounts_order
ON public.order_discounts(order_id);

CREATE INDEX IF NOT EXISTS idx_order_discounts_code
ON public.order_discounts(discount_code);

-- 10. INTERNAL ORDER NOTES

CREATE TABLE IF NOT EXISTS public.order_internal_notes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    order_id UUID NOT NULL
        REFERENCES public.customer_orders(id)
        ON DELETE RESTRICT,

    note_type TEXT NOT NULL DEFAULT 'general'
        CHECK (note_type IN (
            'general',
            'customer_support',
            'hub_operations',
            'delivery',
            'payment',
            'quality_issue'
        )),

    note TEXT NOT NULL,

    created_by UUID REFERENCES auth.users(id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_order_internal_notes_order
ON public.order_internal_notes(order_id);

CREATE INDEX IF NOT EXISTS idx_order_internal_notes_type
ON public.order_internal_notes(note_type);

CREATE INDEX IF NOT EXISTS idx_order_internal_notes_created_at
ON public.order_internal_notes(created_at);

-- 11. ENABLE ROW LEVEL SECURITY

ALTER TABLE public.customer_orders
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.order_items
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.order_status_history
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.order_deliveries
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.payment_transactions
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.order_refunds
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.order_payment_summaries
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.delivery_status_history
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.order_discounts
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.order_internal_notes
ENABLE ROW LEVEL SECURITY;



-- =====================================================
-- SECTION 12: CUSTOMER ORDER ACCESS POLICIES
-- =====================================================

-- Customer order information will be exposed through
-- a customer-safe database view or backend API.

-- Hub-manager order information will be exposed through
-- a hub-scoped backend API with role-appropriate fields.


-- ADMINISTRATORS: VIEW ORDERS

CREATE POLICY "Order administrators can view orders"
ON public.customer_orders
FOR SELECT
TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('operations_manager')
);


-- Order creation and updates must happen through
-- controlled backend workflows.

-- No direct INSERT, UPDATE or DELETE policies.
-- Orders must be retained for audit and reconciliation.
    



-- =====================================================
-- SECTION 13: ORDER ITEM ACCESS POLICIES
-- =====================================================

-- Customer order-item information will be exposed through
-- a customer-safe database view or backend API.

-- Hub-manager order-item information will be exposed through
-- a hub-scoped backend API with role-appropriate fields.


-- ADMINISTRATORS: VIEW ORDER ITEMS

CREATE POLICY "Order administrators can view order items"
ON public.order_items
FOR SELECT
TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('operations_manager')
);


-- Order-item creation and updates must happen through
-- controlled backend workflows.

-- No direct INSERT, UPDATE or DELETE policies.
-- Order items must be retained for audit and reconciliation.



-- 14. ORDER STATUS HISTORY ACCESS POLICIES

-- Customer order tracking history will be exposed through
-- a customer-safe database view or backend API.
-- Hub-manager order history will be exposed through
-- a hub-scoped backend API with role-appropriate fields.

-- Administrators and operations managers can view order status history
CREATE POLICY "Order administrators can view order status history"
ON public.order_status_history
FOR SELECT
TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('operations_manager')
);



-- =====================================================
-- SECTION 15: ORDER DELIVERY ACCESS POLICIES
-- =====================================================

-- Customer delivery information will be exposed through
-- a customer-safe database view or backend API.

-- Delivery partner information will be exposed through
-- a role-specific, delivery-safe database view or backend API.

-- Hub-manager delivery information will be exposed through
-- a hub-scoped backend API with role-appropriate fields.


-- ADMINISTRATORS: VIEW DELIVERIES

CREATE POLICY "Order administrators can view deliveries"
ON public.order_deliveries
FOR SELECT
TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('operations_manager')
);


-- Delivery creation and updates must happen through
-- controlled backend workflows.

-- No direct INSERT, UPDATE or DELETE policies.
-- Delivery records must be retained for audit purposes.



-- =====================================================
-- SECTION 16: PAYMENT TRANSACTION ACCESS POLICIES
-- =====================================================

-- Payment transactions contain sensitive financial
-- and payment gateway information.

-- Customers will receive payment confirmation and
-- transaction status through a customer-safe backend API.

-- Operations managers will receive payment summaries
-- through controlled backend workflows.

-- Direct transaction access is restricted to the
-- policy created in Section 32.

-- Payment transaction records must not be directly
-- modified or deleted by application users.


-- =====================================================
-- SECTION 17: ORDER REFUND ACCESS POLICIES
-- =====================================================


-- 17. REFUND ACCESS POLICIES

-- Admins and Super Admins can view refund records
CREATE POLICY "Refund administrators can view refunds"
ON public.order_refunds
FOR SELECT
TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- Refund creation and updates must happen
-- through controlled backend workflows.
-- No direct INSERT, UPDATE or DELETE policies.


-- =====================================================
-- SECTION 18: ORDER PAYMENT SUMMARY ACCESS POLICIES
-- =====================================================

-- Customer payment summaries will be exposed through
-- a customer-safe database view or backend API.

-- Operations managers can view payment summaries
CREATE POLICY "Operations managers can view payment summaries"
ON public.order_payment_summaries
FOR SELECT
TO authenticated
USING (
    public.has_role('operations_manager')
);

-- Admins and Super Admins can view payment summaries
CREATE POLICY "Payment summary administrators can view summaries"
ON public.order_payment_summaries
FOR SELECT
TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
);

-- No direct INSERT, UPDATE or DELETE policies.
-- Trusted backend workflows will maintain payment
-- summaries and synchronize payment statuses.


-- =====================================================
-- SECTION 19: DELIVERY STATUS HISTORY ACCESS POLICIES
-- =====================================================

-- Customer delivery history will be exposed through
-- a customer-safe database view or backend API.

-- Delivery partner status history will be exposed through
-- a role-specific, delivery-safe database view or backend API.

-- Hub-manager delivery history will be exposed through
-- a hub-scoped backend API with role-appropriate fields.

-- Administrators and operations managers can view delivery status history
CREATE POLICY "Order administrators can view delivery status history"
ON public.delivery_status_history
FOR SELECT
TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('operations_manager')
);

-- No direct INSERT, UPDATE or DELETE policies.
-- Delivery status history is maintained by database triggers.



-- =====================================================
-- SECTION 20: ORDER DISCOUNT ACCESS POLICIES
-- =====================================================


-- 20. ORDER DISCOUNT ACCESS POLICIES

-- Customer discount details are exposed through
-- customer-safe application responses, not direct table access.

-- Admins, Super Admins and Operations Managers
-- can view order discount records
CREATE POLICY "Order administrators can view discounts"
ON public.order_discounts
FOR SELECT
TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('operations_manager')
);

-- Discount creation and updates must happen
-- through controlled backend workflows.
-- No direct INSERT, UPDATE or DELETE policies.



-- 21. ORDER INTERNAL NOTES ACCESS POLICIES

-- Admins, Super Admins and Operations Managers
-- can view internal order notes
CREATE POLICY "Order administrators can view internal notes"
ON public.order_internal_notes
FOR SELECT
TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('operations_manager')
);

-- Authorized administrators and operations managers
-- can create internal order notes
CREATE POLICY "Order administrators can create internal notes"
ON public.order_internal_notes
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_role('admin')
    OR public.has_role('super_admin')
    OR public.has_role('operations_manager')
);

-- No direct UPDATE or DELETE policies.
-- Internal notes remain append-only for audit purposes.
-- Corrections must be recorded as new notes.


-- 22. DATABASE INTEGRITY SAFEGUARDS


-- =====================================================
-- SECTION 22: DATA INTEGRITY CONSTRAINTS
-- =====================================================

-- ORDER ITEM TOTAL VALIDATION

ALTER TABLE public.order_items
ADD CONSTRAINT chk_order_item_discount_within_value
CHECK (
    discount_amount <= quantity * unit_price
);

ALTER TABLE public.order_items
ADD CONSTRAINT chk_order_item_total_calculation
CHECK (
    line_total = ROUND(
        (quantity * unit_price)
        - discount_amount
        + tax_amount,
        2
    )
);

-- DISCOUNT PERCENTAGE VALIDATION

ALTER TABLE public.order_discounts
ADD CONSTRAINT chk_order_discount_percentage
CHECK (
    discount_type <> 'percentage'
    OR (
        discount_value IS NOT NULL
        AND discount_value <= 100
    )
);

-- FIXED AMOUNT AND PERCENTAGE DISCOUNT VALUE VALIDATION

ALTER TABLE public.order_discounts
ADD CONSTRAINT chk_order_discount_value_required
CHECK (
    discount_type NOT IN ('percentage', 'fixed_amount')
    OR discount_value IS NOT NULL
);
-- 23. AUTOMATIC UPDATED_AT TIMESTAMPS

-- Create reusable timestamp update function
CREATE OR REPLACE FUNCTION public.set_order_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

-- CUSTOMER ORDERS
DROP TRIGGER IF EXISTS trg_customer_orders_updated_at
ON public.customer_orders;

CREATE TRIGGER trg_customer_orders_updated_at
BEFORE UPDATE ON public.customer_orders
FOR EACH ROW
EXECUTE FUNCTION public.set_order_updated_at();

-- ORDER ITEMS
DROP TRIGGER IF EXISTS trg_order_items_updated_at
ON public.order_items;

CREATE TRIGGER trg_order_items_updated_at
BEFORE UPDATE ON public.order_items
FOR EACH ROW
EXECUTE FUNCTION public.set_order_updated_at();

-- ORDER DELIVERIES
DROP TRIGGER IF EXISTS trg_order_deliveries_updated_at
ON public.order_deliveries;

CREATE TRIGGER trg_order_deliveries_updated_at
BEFORE UPDATE ON public.order_deliveries
FOR EACH ROW
EXECUTE FUNCTION public.set_order_updated_at();

-- PAYMENT TRANSACTIONS
DROP TRIGGER IF EXISTS trg_payment_transactions_updated_at
ON public.payment_transactions;

CREATE TRIGGER trg_payment_transactions_updated_at
BEFORE UPDATE ON public.payment_transactions
FOR EACH ROW
EXECUTE FUNCTION public.set_order_updated_at();

-- ORDER REFUNDS
DROP TRIGGER IF EXISTS trg_order_refunds_updated_at
ON public.order_refunds;

CREATE TRIGGER trg_order_refunds_updated_at
BEFORE UPDATE ON public.order_refunds
FOR EACH ROW
EXECUTE FUNCTION public.set_order_updated_at();

-- ORDER PAYMENT SUMMARIES
DROP TRIGGER IF EXISTS trg_order_payment_summaries_updated_at
ON public.order_payment_summaries;

CREATE TRIGGER trg_order_payment_summaries_updated_at
BEFORE UPDATE ON public.order_payment_summaries
FOR EACH ROW
EXECUTE FUNCTION public.set_order_updated_at();



-- 23A. PREVENT MODIFICATION OF INTERNAL ORDER NOTES

CREATE OR REPLACE FUNCTION public.prevent_order_internal_note_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    RAISE EXCEPTION
        'Order internal notes are append-only. Create a new note instead.';
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_order_internal_note_mutation
ON public.order_internal_notes;

CREATE TRIGGER trg_prevent_order_internal_note_mutation
BEFORE UPDATE OR DELETE
ON public.order_internal_notes
FOR EACH ROW
EXECUTE FUNCTION public.prevent_order_internal_note_mutation();


-- 24. AUTOMATIC ORDER STATUS HISTORY

CREATE OR REPLACE FUNCTION public.record_order_status_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN

        INSERT INTO public.order_status_history (
            order_id,
            previous_status,
            new_status,
            changed_by
        )
        VALUES (
            NEW.id,
            NULL,
            NEW.order_status,
            auth.uid()
        );

    ELSIF OLD.order_status IS DISTINCT FROM NEW.order_status THEN

        INSERT INTO public.order_status_history (
            order_id,
            previous_status,
            new_status,
            changed_by
        )
        VALUES (
            NEW.id,
            OLD.order_status,
            NEW.order_status,
            auth.uid()
        );

    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_record_order_status_change
ON public.customer_orders;

CREATE TRIGGER trg_record_order_status_change
AFTER INSERT OR UPDATE OF order_status
ON public.customer_orders
FOR EACH ROW
EXECUTE FUNCTION public.record_order_status_change();

-- 25. AUTOMATIC DELIVERY STATUS HISTORY

CREATE OR REPLACE FUNCTION public.record_delivery_status_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN

        INSERT INTO public.delivery_status_history (
            delivery_id,
            previous_status,
            new_status,
            changed_by
        )
        VALUES (
            NEW.id,
            NULL,
            NEW.delivery_status,
            auth.uid()
        );

    ELSIF OLD.delivery_status IS DISTINCT FROM NEW.delivery_status THEN

        INSERT INTO public.delivery_status_history (
            delivery_id,
            previous_status,
            new_status,
            changed_by
        )
        VALUES (
            NEW.id,
            OLD.delivery_status,
            NEW.delivery_status,
            auth.uid()
        );

    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_record_delivery_status_change
ON public.order_deliveries;

CREATE TRIGGER trg_record_delivery_status_change
AFTER INSERT OR UPDATE OF delivery_status
ON public.order_deliveries
FOR EACH ROW
EXECUTE FUNCTION public.record_delivery_status_change();

-- 26. AUTOMATIC ORDER NUMBER GENERATION

-- Create a sequence for unique order numbers
CREATE SEQUENCE IF NOT EXISTS public.fiprio_order_number_seq
START WITH 1
INCREMENT BY 1;

-- Generate an order number before inserting an order
CREATE OR REPLACE FUNCTION public.generate_fiprio_order_number()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_sequence_number BIGINT;
    v_sequence_text TEXT;
BEGIN
    IF NEW.order_number IS NULL
       OR BTRIM(NEW.order_number) = '' THEN

        v_sequence_number :=
            NEXTVAL('public.fiprio_order_number_seq');

        v_sequence_text := v_sequence_number::TEXT;

        NEW.order_number :=
            'FIP-'
            || TO_CHAR(
                (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::DATE,
                'YYYYMMDD'
            )
            || '-'
            || LPAD(
                v_sequence_text,
                GREATEST(6, LENGTH(v_sequence_text)),
                '0'
            );

    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_generate_fiprio_order_number
ON public.customer_orders;

CREATE TRIGGER trg_generate_fiprio_order_number
BEFORE INSERT ON public.customer_orders
FOR EACH ROW
EXECUTE FUNCTION public.generate_fiprio_order_number();

-- 27. AUTOMATIC DELIVERY MILESTONE TIMESTAMPS

CREATE OR REPLACE FUNCTION public.set_delivery_milestone_timestamps()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
    IF NEW.delivery_status = 'picked_up'
       AND NEW.picked_up_at IS NULL THEN
        NEW.picked_up_at = NOW();
    END IF;

    IF NEW.delivery_status = 'in_transit'
       AND NEW.dispatched_at IS NULL THEN
        NEW.dispatched_at = NOW();
    END IF;

    IF NEW.delivery_status = 'delivered'
       AND NEW.delivered_at IS NULL THEN
        NEW.delivered_at = NOW();
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_set_delivery_milestone_timestamps
ON public.order_deliveries;

CREATE TRIGGER trg_set_delivery_milestone_timestamps
BEFORE INSERT OR UPDATE OF delivery_status
ON public.order_deliveries
FOR EACH ROW
EXECUTE FUNCTION public.set_delivery_milestone_timestamps();

-- 28. PAYMENT GATEWAY DUPLICATE PROTECTION


-- =====================================================
-- SECTION 28: PAYMENT AND REFUND UNIQUE INDEXES
-- =====================================================

-- Prevent duplicate payment gateway transactions

CREATE UNIQUE INDEX IF NOT EXISTS
uq_payment_gateway_transaction
ON public.payment_transactions (
    payment_gateway,
    gateway_transaction_id
)
WHERE payment_gateway IS NOT NULL
  AND gateway_transaction_id IS NOT NULL;


-- Prevent duplicate gateway refund references

CREATE UNIQUE INDEX IF NOT EXISTS
uq_gateway_refund_reference
ON public.order_refunds (
    gateway_refund_id
)
WHERE gateway_refund_id IS NOT NULL;


-- Allow only one successful payment per order

CREATE UNIQUE INDEX IF NOT EXISTS
uq_one_successful_payment_per_order
ON public.payment_transactions (order_id)
WHERE transaction_status = 'successful';


-- 29. REMOVE UNRESTRICTED HUB MANAGER UPDATE ACCESS

-- Hub managers will access hub orders through controlled backend operations.
-- Direct table updates are not permitted.
DROP POLICY IF EXISTS
"Hub managers can update hub orders"
ON public.customer_orders;

-- Hub managers will access hub deliveries through controlled backend operations.
-- Direct table updates are not permitted.
DROP POLICY IF EXISTS
"Hub managers can update hub deliveries"
ON public.order_deliveries;

-- 30. RESTRICT DIRECT CUSTOMER PAYMENT ACCESS

DROP POLICY IF EXISTS
"Customers can view own payment transactions"
ON public.payment_transactions;

-- 31. RESTRICT DIRECT REFUND ACCESS

DROP POLICY IF EXISTS
"Customers can view own order refunds"
ON public.order_refunds;

DROP POLICY IF EXISTS
"Operations managers can view refunds"
ON public.order_refunds;

-- 32. RESTRICT PAYMENT TRANSACTION MANAGEMENT

DROP POLICY IF EXISTS
"Order administrators can manage payment transactions"
ON public.payment_transactions;

DROP POLICY IF EXISTS
"Payment administrators can manage transactions"
ON public.payment_transactions;

CREATE POLICY "Payment administrators can view transactions"
ON public.payment_transactions
FOR SELECT
TO authenticated
USING (
    public.has_role('admin')
    OR public.has_role('super_admin')
);
-- 33. ENSURE ORDER ITEM VARIANT MATCHES PRODUCT

CREATE UNIQUE INDEX IF NOT EXISTS uq_product_variants_id_product
ON public.product_variants(id, product_id);

ALTER TABLE public.order_items
ADD CONSTRAINT fk_order_items_variant_product
FOREIGN KEY (product_variant_id, product_id)
REFERENCES public.product_variants(id, product_id)
ON DELETE RESTRICT;
-- 34. ENSURE REFUND PAYMENT BELONGS TO THE SAME ORDER

CREATE UNIQUE INDEX IF NOT EXISTS uq_payment_transactions_id_order
ON public.payment_transactions(id, order_id);

ALTER TABLE public.order_refunds
ADD CONSTRAINT fk_order_refunds_payment_order
FOREIGN KEY (payment_transaction_id, order_id)
REFERENCES public.payment_transactions(id, order_id)
ON DELETE RESTRICT;
-- 35. ENSURE DELIVERY HUB MATCHES CUSTOMER ORDER HUB

CREATE UNIQUE INDEX IF NOT EXISTS uq_customer_orders_id_hub
ON public.customer_orders(id, hub_id);
ALTER TABLE public.order_deliveries
ADD CONSTRAINT fk_order_deliveries_order_hub
FOREIGN KEY (order_id, hub_id)
REFERENCES public.customer_orders(id, hub_id)
ON DELETE RESTRICT;
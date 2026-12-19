-- MEMBER 4  |  Packaging and pallet management  |  PostgreSQL
-- Install once after Members 1-3 and before Members 5-6.
-- Run database/seeds/member4_packaging.sql after this file.
-- Stop on errors. Existing Member 4 tables are never overwritten.
BEGIN;
SET LOCAL search_path = pg_catalog, public;

DO $preflight$
BEGIN
    IF to_regclass('public.pack') IS NOT NULL OR to_regclass('public.pallet') IS NOT NULL
       OR to_regclass('public.pallet_pack') IS NOT NULL THEN
        RAISE EXCEPTION 'Member 4 tables already exist. Use a fresh test database or a reviewed migration.';
    END IF;
    IF to_regclass('public.uom') IS NULL OR to_regclass('public.production_batch') IS NULL THEN
        RAISE EXCEPTION 'Load public.uom and public.production_batch from Members 1 and 3 first.';
    END IF;
END $preflight$;

CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;

CREATE TABLE public.pack (
    pack_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    pack_code varchar(50) NOT NULL UNIQUE,
    production_batch_id integer NOT NULL REFERENCES public.production_batch ON DELETE RESTRICT,
    packed_at timestamptz NOT NULL,
    net_quantity numeric(14,3) NOT NULL CHECK (net_quantity > 0 AND net_quantity <> 'NaN'::numeric),
    uom_id integer NOT NULL REFERENCES public.uom ON DELETE RESTRICT,
    status varchar(20) NOT NULL CHECK (status IN ('PACKED','RELEASED','QUARANTINED','DISPOSED')),
    packaging_line varchar(50) NOT NULL
);
CREATE TABLE public.pallet (
    pallet_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    pallet_code varchar(50) NOT NULL UNIQUE,
    created_at timestamptz NOT NULL,
    status varchar(20) NOT NULL CHECK (status IN ('STORED','SHIPPED','RETURNED','QUARANTINED')),
    warehouse_location varchar(50)
);
CREATE TABLE public.pallet_pack (
    pallet_pack_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    pallet_id integer NOT NULL REFERENCES public.pallet ON DELETE RESTRICT,
    pack_id integer NOT NULL REFERENCES public.pack ON DELETE RESTRICT,
    loaded_at timestamptz NOT NULL,
    unloaded_at timestamptz CHECK (unloaded_at > loaded_at),
    loaded_quantity numeric(14,3) NOT NULL CHECK (loaded_quantity > 0 AND loaded_quantity <> 'NaN'::numeric),
    UNIQUE (pallet_id, pack_id, loaded_at),
    CONSTRAINT pack_membership_no_overlap EXCLUDE USING gist
      (pack_id WITH =, tstzrange(loaded_at, unloaded_at, '[)') WITH &&)
);
CREATE INDEX ON public.pack (production_batch_id);
CREATE INDEX ON public.pack (uom_id);
CREATE INDEX ON public.pallet_pack (pallet_id, loaded_at);

CREATE FUNCTION public.member4_check_pack() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    -- A later edit to the parent must not rewrite a pack's origin or invalidate a load.
    IF TG_OP = 'UPDATE' THEN
        IF ROW(NEW.pack_id, NEW.production_batch_id, NEW.packed_at, NEW.net_quantity, NEW.uom_id)
           IS DISTINCT FROM
           ROW(OLD.pack_id, OLD.production_batch_id, OLD.packed_at, OLD.net_quantity, OLD.uom_id) THEN
            RAISE EXCEPTION 'Pack identity, origin, pack time and measured quantity are immutable';
        END IF;
        RETURN NEW;
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM public.production_batch b
        JOIN public.uom bu ON bu.uom_id = b.output_uom_id
        JOIN public.uom pu ON pu.uom_id = NEW.uom_id
        WHERE b.production_batch_id = NEW.production_batch_id
          AND b.status = 'COMPLETED' AND b.end_time <= NEW.packed_at
          AND bu.dimension = pu.dimension
    ) THEN
        RAISE EXCEPTION 'Pack requires a completed batch, valid packed time and compatible UOM';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER member4_check_pack BEFORE INSERT OR UPDATE OF pack_id, production_batch_id, packed_at, net_quantity, uom_id
ON public.pack FOR EACH ROW EXECUTE FUNCTION public.member4_check_pack();

CREATE FUNCTION public.member4_check_pallet() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF ROW(NEW.pallet_id, NEW.created_at) IS DISTINCT FROM ROW(OLD.pallet_id, OLD.created_at) THEN
        RAISE EXCEPTION 'Pallet identity and creation time are immutable';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER member4_check_pallet BEFORE UPDATE OF pallet_id, created_at
ON public.pallet FOR EACH ROW EXECUTE FUNCTION public.member4_check_pallet();

-- Quality integration. Before Member 6 is installed, local holds still block release.
-- A non-null result refers to a direct target in the agreed quarantine_event model.
CREATE FUNCTION public.member4_hold_state(kind text, object_id integer)
RETURNS text LANGUAGE plpgsql STABLE SET search_path = pg_catalog, public AS $body$
DECLARE
    decision text;
BEGIN
    IF to_regclass('public.quarantine_event') IS NULL THEN
        RETURN NULL;
    END IF;
    SELECT CASE WHEN q.released_at IS NOT NULL AND q.released_at >= q.quarantined_at
                      AND q.released_at <= statement_timestamp()
                      AND q.status = 'RELEASED' AND nullif(btrim(q.authorized_by::text),'') IS NOT NULL
                 THEN 'RELEASED' ELSE 'HELD' END
      INTO decision
      FROM public.quarantine_event q
     WHERE q.target_type = kind AND q.target_id = object_id
     ORDER BY (q.released_at IS NULL OR q.status = 'ACTIVE') DESC NULLS FIRST,
              q.quarantined_at DESC, q.quarantine_id DESC
     LIMIT 1;
    RETURN decision;
END $body$;

-- Direct status edits cannot bypass an unresolved quality hold.
CREATE FUNCTION public.member4_check_status() RETURNS trigger LANGUAGE plpgsql AS $body$
DECLARE
    kind text := upper(TG_TABLE_NAME);
    object_id integer;
    decision text;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'Preserve packaging records. Use status changes.' USING ERRCODE='23514';
    END IF;
    IF TG_TABLE_NAME = 'pack' THEN
        object_id := NEW.pack_id;
    ELSE
        object_id := NEW.pallet_id;
    END IF;
    decision := public.member4_hold_state(kind,object_id);
    IF TG_OP = 'UPDATE' THEN
        IF OLD.status <> 'QUARANTINED' AND NEW.status = 'QUARANTINED' AND decision = 'RELEASED' THEN
            RAISE EXCEPTION 'Record a new active quality event before repeating a hold' USING ERRCODE='23514';
        END IF;
        IF OLD.status = 'QUARANTINED' AND NEW.status <> 'QUARANTINED'
           AND decision IS DISTINCT FROM 'RELEASED' THEN
            RAISE EXCEPTION 'Member 6 must record an authorized release first' USING ERRCODE='23514';
        END IF;
        IF OLD.status = 'DISPOSED' AND NEW.status <> 'DISPOSED' THEN
            RAISE EXCEPTION 'Disposed stock cannot be reused' USING ERRCODE='23514';
        END IF;
    END IF;
    IF NEW.status IN ('RELEASED','SHIPPED') AND decision = 'HELD' THEN
        RAISE EXCEPTION 'Active quality hold on % %',kind,object_id USING ERRCODE='23514';
    END IF;
    IF TG_TABLE_NAME = 'pack' AND NEW.status = 'RELEASED' THEN
        IF public.member4_hold_state('BATCH',NEW.production_batch_id) = 'HELD'
           OR NOT EXISTS (SELECT FROM public.production_batch b
                          WHERE b.production_batch_id=NEW.production_batch_id AND b.status='COMPLETED') THEN
            RAISE EXCEPTION 'The source batch is not released for packaging' USING ERRCODE='23514';
        END IF;
    END IF;
    IF TG_TABLE_NAME = 'pallet' AND NEW.status = 'SHIPPED' THEN
        IF TG_OP = 'INSERT' THEN
            RAISE EXCEPTION 'Build the pallet before shipping it' USING ERRCODE='23514';
        END IF;
        IF OLD.status <> 'SHIPPED' AND NOT public.member4_packaging_ready(NEW.pallet_id, statement_timestamp()) THEN
            RAISE EXCEPTION 'Pallet empty, unavailable or under a quality hold' USING ERRCODE='23514';
        END IF;
    END IF;
    RETURN NEW;
END $body$;

-- Evaluates membership at the requested instant against current quality/status data.
-- Member 5 still checks active shipments. Member 6 propagates upstream lot and rework holds.
CREATE FUNCTION public.member4_packaging_ready(id_to_check integer, as_of_time timestamptz)
RETURNS boolean LANGUAGE sql STABLE STRICT AS $body$
    SELECT EXISTS (
        SELECT 1
          FROM public.pallet pl
          JOIN public.pallet_pack pp ON pp.pallet_id=pl.pallet_id
          JOIN public.pack p ON p.pack_id=pp.pack_id
          JOIN public.production_batch b ON b.production_batch_id=p.production_batch_id
         WHERE pl.pallet_id=id_to_check AND pl.status IN ('STORED','RETURNED')
           AND pp.loaded_at <= as_of_time AND (pp.unloaded_at IS NULL OR as_of_time < pp.unloaded_at)
           AND public.member4_hold_state('PALLET',pl.pallet_id) IS DISTINCT FROM 'HELD'
         GROUP BY pl.pallet_id
        HAVING bool_and(p.status='RELEASED' AND b.status IS NOT DISTINCT FROM 'COMPLETED'
                 AND public.member4_hold_state('PACK',p.pack_id) IS DISTINCT FROM 'HELD'
                 AND public.member4_hold_state('BATCH',p.production_batch_id) IS DISTINCT FROM 'HELD')
    );
$body$;

CREATE TRIGGER member4_pack_status BEFORE INSERT OR DELETE OR UPDATE OF status
ON public.pack FOR EACH ROW EXECUTE FUNCTION public.member4_check_status();
CREATE TRIGGER member4_pallet_status BEFORE INSERT OR DELETE OR UPDATE OF status
ON public.pallet FOR EACH ROW EXECUTE FUNCTION public.member4_check_status();

CREATE FUNCTION public.member4_check_membership() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'Retain membership history and record an unload time';
    END IF;
    IF TG_OP = 'UPDATE' THEN
        IF OLD.unloaded_at IS NOT NULL OR
           ROW(NEW.pallet_pack_id, NEW.pallet_id, NEW.pack_id, NEW.loaded_at, NEW.loaded_quantity)
           IS DISTINCT FROM ROW(OLD.pallet_pack_id, OLD.pallet_id, OLD.pack_id, OLD.loaded_at, OLD.loaded_quantity)
           OR NEW.unloaded_at IS NULL THEN
            RAISE EXCEPTION 'An existing assignment can only be closed once';
        END IF;
    END IF;
    -- Serialize membership changes with the status transition used at dispatch.
    PERFORM 1 FROM public.pallet
     WHERE pallet_id=NEW.pallet_id AND status IN ('STORED','RETURNED') FOR UPDATE;
    IF NOT FOUND OR public.member4_hold_state('PALLET',NEW.pallet_id) = 'HELD' THEN
        RAISE EXCEPTION 'Pallet unavailable for loading or unloading' USING ERRCODE='23514';
    END IF;
    IF TG_OP = 'INSERT' THEN
        PERFORM 1 FROM public.pack p
         WHERE p.pack_id=NEW.pack_id AND p.status IN ('PACKED','RELEASED')
           AND public.member4_hold_state('PACK',p.pack_id) IS DISTINCT FROM 'HELD'
           AND public.member4_hold_state('BATCH',p.production_batch_id) IS DISTINCT FROM 'HELD'
         FOR UPDATE;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Pack unavailable or on hold' USING ERRCODE='23514';
        END IF;
    END IF;
    -- Each membership represents one whole pack, in the same UOM as pack.net_quantity.
    IF NEW.loaded_quantity IS DISTINCT FROM
       (SELECT net_quantity FROM public.pack WHERE pack_id = NEW.pack_id) THEN
        RAISE EXCEPTION 'A whole-pack load requires a valid pack and its exact net quantity';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM public.pack p CROSS JOIN public.pallet pl
        WHERE p.pack_id = NEW.pack_id AND pl.pallet_id = NEW.pallet_id
          AND p.packed_at <= NEW.loaded_at AND pl.created_at <= NEW.loaded_at
    ) THEN
        RAISE EXCEPTION 'Load time must follow packing and pallet creation';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER member4_check_membership BEFORE INSERT OR UPDATE OR DELETE
ON public.pallet_pack FOR EACH ROW EXECUTE FUNCTION public.member4_check_membership();

COMMIT;

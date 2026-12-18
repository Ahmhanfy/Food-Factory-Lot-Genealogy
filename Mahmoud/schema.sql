BEGIN;
CREATE TABLE public.product (
    product_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_name varchar(100) NOT NULL UNIQUE,
    product_description text,
    product_category varchar(50) NOT NULL,
    status varchar(20) NOT NULL CHECK (status IN ('ACTIVE','INACTIVE'))
);
CREATE TABLE public.recipe (
    recipe_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id integer NOT NULL REFERENCES public.product ON DELETE RESTRICT,
    recipe_name varchar(100) NOT NULL,
    description text,
    status varchar(20) NOT NULL CHECK (status IN ('ACTIVE','INACTIVE')),
    UNIQUE (product_id, recipe_name)
);
CREATE TABLE public.recipe_version (
    recipe_version_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    recipe_id integer NOT NULL REFERENCES public.recipe ON DELETE RESTRICT,
    version_number integer NOT NULL CHECK (version_number > 0),
    effective_from timestamptz NOT NULL,
    effective_to timestamptz,
    created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status varchar(20) NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','APPROVED')),
    CHECK (effective_to IS NULL OR effective_to > effective_from),
    UNIQUE (recipe_id, version_number)
);
CREATE TABLE public.recipe_version_ingredient (
    recipe_version_id integer NOT NULL REFERENCES public.recipe_version ON DELETE RESTRICT,
    ingredient_id integer NOT NULL REFERENCES public.ingredient ON DELETE RESTRICT,
    required_quantity numeric(14,3) NOT NULL CHECK (required_quantity > 0),
    uom_id integer NOT NULL REFERENCES public.uom ON DELETE RESTRICT,
    sequence_no integer NOT NULL CHECK (sequence_no > 0),
    PRIMARY KEY (recipe_version_id, ingredient_id),
    UNIQUE (recipe_version_id, sequence_no)
);
CREATE INDEX ON public.recipe_version (recipe_id, effective_from) WHERE status = 'APPROVED';
CREATE INDEX ON public.recipe_version_ingredient (ingredient_id);
CREATE INDEX ON public.recipe_version_ingredient (uom_id);

CREATE FUNCTION public.member2_guard_ingredient() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'UPDATE' AND NEW.recipe_version_id <> OLD.recipe_version_id THEN
        RAISE EXCEPTION 'Move ingredients by deleting and inserting draft rows';
    END IF;
    PERFORM 1 FROM public.recipe_version
    WHERE recipe_version_id = CASE WHEN TG_OP = 'DELETE' THEN OLD.recipe_version_id ELSE NEW.recipe_version_id END
      AND status = 'DRAFT' FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Ingredients can only change on draft versions'; END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    IF NOT EXISTS (
        SELECT 1 FROM public.ingredient i JOIN public.uom base ON base.uom_id = i.base_uom_id
        JOIN public.uom chosen ON chosen.uom_id = NEW.uom_id
        WHERE i.ingredient_id = NEW.ingredient_id AND base.dimension = chosen.dimension
    ) THEN RAISE EXCEPTION 'Ingredient and recipe UOM dimensions must match'; END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER member2_guard_ingredient BEFORE INSERT OR UPDATE OR DELETE
ON public.recipe_version_ingredient FOR EACH ROW EXECUTE FUNCTION public.member2_guard_ingredient();

CREATE FUNCTION public.member2_guard_version() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'DRAFT' THEN RAISE EXCEPTION 'Create a draft before approval'; END IF;
        RETURN NEW;
    END IF;
    IF OLD.status = 'APPROVED' THEN RAISE EXCEPTION 'Approved recipe versions are immutable'; END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    IF NEW.status = 'APPROVED' AND NOT EXISTS (
        SELECT 1 FROM public.recipe_version_ingredient WHERE recipe_version_id = OLD.recipe_version_id
    ) THEN RAISE EXCEPTION 'A recipe needs ingredients before approval'; END IF;
    IF NEW.recipe_version_id <> OLD.recipe_version_id THEN RAISE EXCEPTION 'Version ID is immutable'; END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER member2_guard_version BEFORE INSERT OR UPDATE OR DELETE
ON public.recipe_version FOR EACH ROW EXECUTE FUNCTION public.member2_guard_version();
COMMIT;

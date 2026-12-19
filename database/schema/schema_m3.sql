BEGIN;
CREATE TABLE public.production_batch (
 production_batch_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 batch_code varchar(50) NOT NULL UNIQUE,
 recipe_version_id integer NOT NULL REFERENCES public.recipe_version ON DELETE RESTRICT,
 start_time timestamptz NOT NULL,
 end_time timestamptz CHECK (end_time >= start_time),
 planned_quantity numeric(14,3) NOT NULL CHECK (planned_quantity > 0),
 actual_quantity numeric(14,3) CHECK (actual_quantity >= 0),
 output_uom_id integer NOT NULL REFERENCES public.uom ON DELETE RESTRICT,
 status varchar(20) NOT NULL CHECK (status IN ('PLANNED','IN_PROGRESS','COMPLETED','CANCELLED')),
 production_line varchar(50) NOT NULL,
 CHECK (status <> 'COMPLETED' OR (end_time IS NOT NULL AND actual_quantity IS NOT NULL))
);
CREATE TABLE public.batch_ingredient_usage (
 usage_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 production_batch_id integer NOT NULL REFERENCES public.production_batch ON DELETE RESTRICT,
 ingredient_lot_id integer NOT NULL REFERENCES public.ingredient_lot ON DELETE RESTRICT,
 used_quantity numeric(14,3) NOT NULL CHECK (used_quantity > 0),
 uom_id integer NOT NULL REFERENCES public.uom ON DELETE RESTRICT,
 usage_timestamp timestamptz NOT NULL,
 recorded_by varchar(100) NOT NULL,
 UNIQUE (production_batch_id, ingredient_lot_id, usage_timestamp)
);
CREATE TABLE public.rework_event (
 rework_event_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 source_batch_id integer NOT NULL REFERENCES public.production_batch ON DELETE RESTRICT,
 target_batch_id integer NOT NULL REFERENCES public.production_batch ON DELETE RESTRICT,
 rework_quantity numeric(14,3) NOT NULL CHECK (rework_quantity > 0),
 uom_id integer NOT NULL REFERENCES public.uom ON DELETE RESTRICT,
 rework_date timestamptz NOT NULL,
 reason text NOT NULL,
 approved_by varchar(100) NOT NULL CHECK (btrim(approved_by) <> ''),
 CHECK (source_batch_id <> target_batch_id)
);
CREATE INDEX ON public.production_batch (recipe_version_id);
CREATE INDEX ON public.batch_ingredient_usage (ingredient_lot_id);
CREATE INDEX ON public.rework_event (source_batch_id);
CREATE INDEX ON public.rework_event (target_batch_id);

CREATE FUNCTION public.member3_check_batch() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NOT EXISTS (SELECT 1 FROM public.recipe_version v
 WHERE v.recipe_version_id = NEW.recipe_version_id AND v.status = 'APPROVED'
 AND v.effective_from <= NEW.start_time
 AND (v.effective_to IS NULL OR NEW.start_time < v.effective_to)) THEN
  RAISE EXCEPTION 'Recipe version must be approved and effective at batch start';
 END IF;
 IF TG_OP = 'UPDATE' THEN
  IF ROW(NEW.recipe_version_id, NEW.start_time, NEW.end_time, NEW.actual_quantity, NEW.output_uom_id, NEW.status)
     IS DISTINCT FROM ROW(OLD.recipe_version_id, OLD.start_time, OLD.end_time, OLD.actual_quantity, OLD.output_uom_id, OLD.status)
     AND EXISTS (SELECT 1 FROM public.rework_event WHERE OLD.production_batch_id IN (source_batch_id,target_batch_id)) THEN
   RAISE EXCEPTION 'Batch genealogy fields are locked after rework is recorded';
  END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER member3_check_batch BEFORE INSERT OR UPDATE ON public.production_batch
FOR EACH ROW EXECUTE FUNCTION public.member3_check_batch();

CREATE FUNCTION public.member3_check_usage() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NOT EXISTS (SELECT 1 FROM public.ingredient_lot l JOIN public.uom lu ON lu.uom_id = l.uom_id
 JOIN public.uom uu ON uu.uom_id = NEW.uom_id WHERE l.ingredient_lot_id = NEW.ingredient_lot_id
 AND lu.dimension = uu.dimension) THEN
  RAISE EXCEPTION 'Usage UOM dimension must match the lot';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER member3_check_usage BEFORE INSERT OR UPDATE ON public.batch_ingredient_usage
FOR EACH ROW EXECUTE FUNCTION public.member3_check_usage();

CREATE FUNCTION public.member3_record_rework() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
 source_batch public.production_batch%ROWTYPE;
 target_batch public.production_batch%ROWTYPE;
 already_used numeric;
BEGIN
 IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Rework history is append only'; END IF;
 PERFORM 1 FROM public.production_batch
 WHERE production_batch_id IN (NEW.source_batch_id, NEW.target_batch_id)
 ORDER BY production_batch_id FOR UPDATE;
 SELECT * INTO source_batch FROM public.production_batch WHERE production_batch_id = NEW.source_batch_id;
 SELECT * INTO target_batch FROM public.production_batch WHERE production_batch_id = NEW.target_batch_id;
 IF source_batch.status IS DISTINCT FROM 'COMPLETED'
 OR target_batch.start_time IS NULL
 OR source_batch.start_time >= target_batch.start_time
 OR source_batch.end_time > target_batch.start_time
 OR NEW.rework_date < source_batch.end_time OR NEW.rework_date < target_batch.start_time
 OR NEW.rework_date > target_batch.end_time
 OR NEW.uom_id <> source_batch.output_uom_id
 OR NEW.uom_id <> target_batch.output_uom_id THEN
  RAISE EXCEPTION 'Rework requires a completed earlier batch, valid usage time and matching output UOM';
 END IF;
 SELECT COALESCE(sum(rework_quantity),0) INTO already_used FROM public.rework_event
 WHERE source_batch_id = NEW.source_batch_id;
 IF already_used + NEW.rework_quantity > source_batch.actual_quantity THEN
  RAISE EXCEPTION 'Rework quantity exceeds remaining recorded batch output';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER member3_record_rework BEFORE INSERT OR UPDATE OR DELETE ON public.rework_event
FOR EACH ROW EXECUTE FUNCTION public.member3_record_rework();
COMMIT;

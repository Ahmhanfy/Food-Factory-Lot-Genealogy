-- PRACTICE ONLY. Run in an empty, disposable database instead of the real parent modules.
-- These small fixtures are deliberately incomplete. Never merge them into the team schema.
BEGIN;
DO $guard$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_tables WHERE schemaname='public') THEN
        RAISE EXCEPTION 'Practice setup requires an empty public schema';
    END IF;
END $guard$;
CREATE TABLE public.uom (
    uom_id integer PRIMARY KEY, code text NOT NULL UNIQUE, dimension text NOT NULL
);
CREATE TABLE public.production_batch (
    production_batch_id integer PRIMARY KEY, batch_code text UNIQUE,
    output_uom_id integer REFERENCES public.uom, end_time timestamptz, status text
);
INSERT INTO public.uom VALUES (1,'KG','MASS'),(6,'L','VOLUME');
INSERT INTO public.production_batch
SELECT 4000+n, 'B-DEMO-'||n, 1, timestamptz '2026-12-04 12:00+02' + (n-1)*interval '4 hours',
       'COMPLETED'
FROM generate_series(1,20) AS g(n);
COMMIT;

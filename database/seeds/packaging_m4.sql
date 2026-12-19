-- Run once on empty Member 4 tables after upstream demo data.
BEGIN;
SET LOCAL search_path = pg_catalog, public;
DO $$
BEGIN
    IF EXISTS (SELECT FROM public.pack) OR EXISTS (SELECT FROM public.pallet) THEN
        RAISE EXCEPTION 'Demo requires empty packaging tables';
    END IF;
END $$;

-- Seed: 60 packs, 15 pallets and 61 membership rows (136 rows).
-- Use real completed parent rows. Require two different batches for a mixed pallet.
CREATE TEMP TABLE member4_seed_batches ON COMMIT DROP AS
SELECT row_number() OVER (ORDER BY b.production_batch_id) AS seq,
       b.production_batch_id, b.end_time, b.output_uom_id, u.dimension
FROM public.production_batch b
JOIN public.uom u ON u.uom_id = b.output_uom_id
WHERE b.status = 'COMPLETED' AND b.end_time IS NOT NULL AND u.dimension IS NOT NULL
  AND public.member4_hold_state('BATCH',b.production_batch_id::integer) IS DISTINCT FROM 'HELD'
ORDER BY b.production_batch_id
LIMIT 20;

DO $$
BEGIN
    IF (SELECT count(*) FROM member4_seed_batches) < 2 THEN
        RAISE EXCEPTION 'Demo needs at least two COMPLETED batches with end times and defined UOM dimensions';
    END IF;
END $$;

INSERT INTO public.pack (pack_id, pack_code, production_batch_id, packed_at,
                         net_quantity, uom_id, status, packaging_line)
OVERRIDING SYSTEM VALUE
SELECT 9000 + n, 'PK-DEMO-' || (9000+n), b.production_batch_id,
       b.end_time + (15 + n % 17) * interval '1 minute',
       CASE WHEN upper(b.dimension) IN ('COUNT','PACKAGING') THEN 1
            ELSE (ARRAY[0.125,0.180,0.250,0.400,0.500])[1 + n % 5] END,
       b.output_uom_id, 'RELEASED', 'PACK-' || (1 + n % 3)
FROM generate_series(1,60) AS g(n)
JOIN member4_seed_batches b
  ON b.seq = 1 + ((n-1)/3) % (SELECT count(*) FROM member4_seed_batches);

-- Create each pallet ten minutes after its first pack is made.
INSERT INTO public.pallet (pallet_id, pallet_code, created_at, status, warehouse_location)
OVERRIDING SYSTEM VALUE
SELECT 10000+n, 'PL-DEMO-' || (10000+n), min(packed_at) + interval '10 minutes',
       'STORED', 'WH-' || (ARRAY['A','B','C'])[1+n%3] || '-' || lpad(n::text,2,'0')
FROM (SELECT 1+(pack_id-9001)/4 AS n, packed_at FROM public.pack) AS groups_of_four
GROUP BY n ORDER BY n;

-- After all initial loads, close 9001's first interval and start the second at the same instant.
INSERT INTO public.pallet_pack (pallet_id, pack_id, loaded_at, unloaded_at, loaded_quantity)
SELECT 10001 + (pack_id-9001)/4, pack_id, packed_at + interval '25 minutes',
       CASE WHEN pack_id=9001 THEN max(packed_at) OVER () + interval '2 hours 25 minutes' END,
       net_quantity
FROM public.pack WHERE pack_id BETWEEN 9001 AND 9060;

INSERT INTO public.pallet_pack (pallet_id, pack_id, loaded_at, loaded_quantity)
SELECT 10002, pack_id, unloaded_at, loaded_quantity
FROM public.pallet_pack WHERE pack_id=9001 AND pallet_id=10001;

SELECT setval(pg_get_serial_sequence('public.pack','pack_id'),max(pack_id)) FROM public.pack;
SELECT setval(pg_get_serial_sequence('public.pallet','pallet_id'),max(pallet_id)) FROM public.pallet;
COMMIT;

-- Before Member 5 seeds shipments. Read-only. Run after the Member 4 demo.
-- Recommended sample dispatch happens one hour after the last recorded load or unload.
-- Times reflect the team's actual seed data. Use the same instant for each shipment line
-- in one shipment, or choose a later time and recheck eligibility.
WITH example AS (
    SELECT max(coalesce(unloaded_at,loaded_at)) + interval '1 hour' AS suggested_loaded_at
    FROM public.pallet_pack
)
SELECT pl.pallet_id, pl.pallet_code, pl.status AS pallet_status, e.suggested_loaded_at,
       e.suggested_loaded_at + interval '1 day' AS example_delivery_at,
       count(*) AS pack_count,
       array_agg(p.pack_id ORDER BY p.pack_id) AS pack_ids,
       array_agg(DISTINCT p.production_batch_id ORDER BY p.production_batch_id) AS batch_ids,
       public.member4_packaging_ready(pl.pallet_id,e.suggested_loaded_at) AS packaging_ready
FROM public.pallet pl
CROSS JOIN example e
JOIN public.pallet_pack pp ON pp.pallet_id=pl.pallet_id
    AND pp.loaded_at <= e.suggested_loaded_at
    AND (pp.unloaded_at IS NULL OR e.suggested_loaded_at < pp.unloaded_at)
JOIN public.pack p ON p.pack_id=pp.pack_id
GROUP BY pl.pallet_id,pl.pallet_code,pl.status,e.suggested_loaded_at
ORDER BY pl.pallet_id;

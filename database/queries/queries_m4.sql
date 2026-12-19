-- Query 1: pallet contents an hour before the move and exactly at the move.
-- The timestamps are examples, not actual shipment records.
WITH movement AS (
    SELECT unloaded_at AS moved_at FROM public.pallet_pack
    WHERE pack_id=9001 AND pallet_id=10001 AND unloaded_at IS NOT NULL
    ORDER BY loaded_at LIMIT 1
), shipment_examples(pallet_id, shipment_loaded_at) AS (
    SELECT 10001, moved_at - interval '1 hour' FROM movement
    UNION ALL
    SELECT 10002, moved_at FROM movement
)
SELECT s.pallet_id, s.shipment_loaded_at, p.pack_id, p.pack_code, p.production_batch_id
FROM shipment_examples s
JOIN public.pallet_pack pp ON pp.pallet_id=s.pallet_id
    AND pp.loaded_at <= s.shipment_loaded_at
    AND (pp.unloaded_at IS NULL OR s.shipment_loaded_at < pp.unloaded_at)
JOIN public.pack p USING (pack_id)
ORDER BY s.shipment_loaded_at, p.pack_id;

-- Operational assumption: record movements before dispatch or after return.
-- Member 5 must control changes during shipment and coordinate quarantine checks with Member 6.

-- Query 2: movement history, including the batch of origin.
SELECT p.pack_code, p.production_batch_id, pl.pallet_code, pp.loaded_at, pp.unloaded_at,
       pp.loaded_quantity, p.uom_id
FROM public.pallet_pack pp
JOIN public.pack p USING (pack_id)
JOIN public.pallet pl USING (pallet_id)
WHERE p.pack_id = 9001
ORDER BY pp.loaded_at;

-- Query 3: mixed pallets at the end of the recorded movements.
SELECT pp.pallet_id, count(*) AS packs,
       array_agg(DISTINCT p.production_batch_id ORDER BY p.production_batch_id) AS batch_ids
FROM public.pallet_pack pp
JOIN public.pack p USING (pack_id)
WHERE pp.unloaded_at IS NULL
GROUP BY pp.pallet_id
HAVING count(DISTINCT p.production_batch_id) > 1
ORDER BY pp.pallet_id;

-- Query 4: batches to packs and historical pallet IDs for Member 6.
-- Replace the example batch selection with the affected batch ID during integration.
SELECT p.production_batch_id, p.pack_id, pp.pallet_id, pp.loaded_at, pp.unloaded_at
FROM public.pack p
LEFT JOIN public.pallet_pack pp USING (pack_id)
WHERE p.production_batch_id = (SELECT production_batch_id FROM public.pack WHERE pack_id=9001)
ORDER BY p.pack_id, pp.loaded_at;

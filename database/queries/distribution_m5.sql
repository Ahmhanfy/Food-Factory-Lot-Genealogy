-- Recall example. Pack 9001 travelled on two pallets with different recipients.
SELECT m.shipment_code, m.pallet_id, m.loaded_at, m.production_batch_id,
       m.shipment_status, d.distributor_id, d.distributor_name, d.email, d.phone
FROM public.member5_manifest m JOIN public.distributor d USING(distributor_id)
WHERE m.pack_id=9001 ORDER BY m.loaded_at;
-- Recall handoff. Replace the example subquery with Member 6's affected pallet IDs.
WITH affected AS (
    SELECT pallet_id FROM public.shipment_pallet
    GROUP BY pallet_id HAVING count(*) > 1
)
SELECT sp.pallet_id, s.shipment_code, s.shipment_status, s.tracking_number,
       sp.loaded_at, sp.delivered_at, sp.condition_on_delivery,
       d.distributor_id, d.distributor_name, d.address, d.email, d.phone
FROM affected a JOIN public.shipment_pallet sp USING (pallet_id)
JOIN public.shipment s USING (shipment_id)
JOIN public.distributor d USING (distributor_id)
WHERE s.shipment_status IN ('IN_TRANSIT','DELIVERED','RETURNED')
ORDER BY sp.pallet_id, sp.loaded_at;

-- Outstanding deliveries, one row per pallet.
SELECT s.shipment_code, sp.pallet_id, d.distributor_name, s.planned_delivery_at
FROM public.shipment s JOIN public.distributor d USING (distributor_id)
JOIN public.shipment_pallet sp USING (shipment_id)
WHERE s.shipment_status = 'IN_TRANSIT' AND sp.delivered_at IS NULL
ORDER BY s.planned_delivery_at, sp.pallet_id;

-- Dispatch audit. Expect no rows.
SELECT shipment_code FROM public.shipment s
WHERE shipment_status IN ('IN_TRANSIT','DELIVERED','RETURNED')
AND NOT EXISTS (SELECT 1 FROM public.shipment_pallet sp WHERE sp.shipment_id=s.shipment_id);


-- Optional read-only integration checks. Run after Member 5 creates and seeds the three shipping tables.
-- A. Historical manifest. A pack that moved later still belongs to its original shipment.
SELECT sp.shipment_pallet_id, s.shipment_code, sp.pallet_id, sp.loaded_at AS dispatched_at,
       p.pack_id, p.production_batch_id, d.distributor_id, d.distributor_name
FROM public.shipment_pallet sp
JOIN public.shipment s ON s.shipment_id=sp.shipment_id
JOIN public.distributor d ON d.distributor_id=s.distributor_id
JOIN public.pallet_pack pp ON pp.pallet_id=sp.pallet_id
 AND pp.loaded_at <= sp.loaded_at AND (pp.unloaded_at IS NULL OR sp.loaded_at < pp.unloaded_at)
JOIN public.pack p ON p.pack_id=pp.pack_id
ORDER BY sp.shipment_pallet_id,p.pack_id;

-- B. Exceptions. Expect zero rows for valid shipments. Make sure A is nonempty too.
SELECT sp.shipment_pallet_id,sp.pallet_id,sp.loaded_at,
       count(pp.pack_id) AS membership_count, count(b.production_batch_id) AS traced_packs,
       d.distributor_id
FROM public.shipment_pallet sp
LEFT JOIN public.shipment s ON s.shipment_id=sp.shipment_id
LEFT JOIN public.distributor d ON d.distributor_id=s.distributor_id
LEFT JOIN public.pallet_pack pp ON pp.pallet_id=sp.pallet_id AND pp.loaded_at<=sp.loaded_at
 AND (pp.unloaded_at IS NULL OR sp.loaded_at<pp.unloaded_at)
LEFT JOIN public.pack p ON p.pack_id=pp.pack_id
LEFT JOIN public.production_batch b ON b.production_batch_id=p.production_batch_id
GROUP BY sp.shipment_pallet_id,sp.pallet_id,sp.loaded_at,d.distributor_id
HAVING count(pp.pack_id)=0 OR count(b.production_batch_id)<>count(pp.pack_id)
    OR d.distributor_id IS NULL
ORDER BY sp.shipment_pallet_id;

-- Member 6 | Ten team reports. Change the example keys in the first CTE of each report.
-- Q1 Forward pallet trace. Includes unshipped or unpacked batches, transformations and rework.
WITH input AS (SELECT 1 AS lot_id),
affected AS (
 SELECT input.lot_id,t.node_id AS production_batch_id FROM input
 CROSS JOIN LATERAL public.member6_trace('LOT',input.lot_id) t WHERE t.node_type='BATCH'
)
SELECT a.lot_id,b.batch_code,p.pack_id,pp.pallet_id,pp.loaded_at AS pack_loaded_at,
       pp.unloaded_at,m.shipment_code,m.loaded_at AS dispatch_time,m.shipment_status,d.distributor_name
FROM affected a JOIN public.production_batch b USING(production_batch_id)
LEFT JOIN public.pack p USING(production_batch_id)
LEFT JOIN public.pallet_pack pp USING(pack_id)
LEFT JOIN public.member5_manifest m ON m.pallet_id=pp.pallet_id AND m.pack_id=pp.pack_id
 AND m.loaded_at>=pp.loaded_at AND (pp.unloaded_at IS NULL OR m.loaded_at<pp.unloaded_at)
 AND m.shipment_status IN ('IN_TRANSIT','DELIVERED','RETURNED')
LEFT JOIN public.distributor d ON d.distributor_id=m.distributor_id
ORDER BY b.production_batch_id,p.pack_id,pp.loaded_at,m.loaded_at;

-- Q2 Backward pack trace. Show each actual usage and all its source lots, including rework ancestry.
WITH input AS (SELECT 9007 AS pack_id)
SELECT DISTINCT p.pack_id,p.production_batch_id AS final_batch,u.production_batch_id AS consuming_batch,
       u.ingredient_lot_id AS used_lot,l.ingredient_lot_id AS source_or_used_lot,l.lot_code,s.supplier_name
FROM input JOIN public.pack p USING(pack_id)
CROSS JOIN LATERAL public.member6_trace('PACK',p.pack_id,true) b
JOIN public.batch_ingredient_usage u ON b.node_type='BATCH' AND u.production_batch_id=b.node_id
CROSS JOIN LATERAL public.member6_trace('LOT',u.ingredient_lot_id,true) a
JOIN public.ingredient_lot l ON a.node_type='LOT' AND l.ingredient_lot_id=a.node_id
LEFT JOIN public.supplier s ON s.supplier_id=l.supplier_id
ORDER BY consuming_batch,used_lot,source_or_used_lot;

-- Q3 Allergen by approved recipe version. Include negative versions for comparison.
WITH input AS (SELECT 'Milk' AS allergen)
SELECT p.product_name,r.recipe_name,v.recipe_version_id,v.version_number,x.allergen,
       bool_or(a.allergen_id IS NOT NULL) AS exposure
FROM public.product p JOIN public.recipe r USING(product_id)
JOIN public.recipe_version v USING(recipe_id)
JOIN public.recipe_version_ingredient vi USING(recipe_version_id)
CROSS JOIN input x LEFT JOIN public.ingredient_allergen ia USING(ingredient_id)
LEFT JOIN public.allergen a ON a.allergen_id=ia.allergen_id AND a.allergen_name=x.allergen
WHERE v.status='APPROVED'
GROUP BY p.product_name,r.recipe_name,v.recipe_version_id,v.version_number,x.allergen
ORDER BY v.recipe_version_id;

-- Q4 Total rework received by batch. Keep units separate. Retain batches with no incoming events.
SELECT b.production_batch_id,b.batch_code,u.code AS unit,
       coalesce(sum(e.rework_quantity),0) AS incoming_rework
FROM public.production_batch b LEFT JOIN public.rework_event e ON e.target_batch_id=b.production_batch_id
JOIN public.uom u ON u.uom_id=coalesce(e.uom_id,b.output_uom_id)
GROUP BY b.production_batch_id,b.batch_code,u.code ORDER BY b.production_batch_id,u.code;

-- Q5 Approaching expiry. Use current_date for live operations.
WITH input AS (SELECT DATE '2026-12-16' AS as_of,30 AS days)
SELECT i.ingredient_name,s.supplier_name,l.ingredient_lot_id,l.expiry_date,l.expiry_date-x.as_of AS days_left,
 EXISTS(SELECT FROM public.member6_blocked h WHERE h.node_type='LOT' AND h.node_id=l.ingredient_lot_id) AS held_now
FROM public.ingredient_lot l JOIN public.ingredient i USING(ingredient_id)
LEFT JOIN public.supplier s USING(supplier_id) CROSS JOIN input x
WHERE l.status='AVAILABLE' AND l.expiry_date BETWEEN x.as_of AND x.as_of+x.days
ORDER BY i.ingredient_name,s.supplier_name,l.expiry_date;

-- Q6 Active holds and distinct affected packs. Direct pallet holds block the whole pallet.
SELECT q.quarantine_code,i.incident_number,q.target_type,q.target_id,q.quarantined_at,q.reason,
       count(DISTINCT h.node_id) FILTER (WHERE h.node_type='PACK') AS downstream_packs
FROM public.quarantine_event q JOIN public.quality_incident i USING(incident_id)
JOIN public.member6_blocked h USING(quarantine_id)
WHERE q.status='ACTIVE' GROUP BY q.quarantine_id,i.incident_number ORDER BY q.quarantine_id;

-- Q7 Recall action report. Separate lists prevent a pallet-by-distributor Cartesian product.
WITH input AS (SELECT 'RC-M6-001' AS recall_number)
SELECT r.recall_number,p.pallet_id,p.affected_quantity,u.code,p.recovery_status,p.recovered_at,
       p.disposition,d.distributor_name,rd.notification_date,rd.acknowledgment_status,rd.response_date
FROM input JOIN public.recall_case r USING(recall_number)
JOIN public.recall_pallet p USING(recall_id) JOIN public.uom u ON u.uom_id=p.uom_id
LEFT JOIN LATERAL (
 SELECT DISTINCT e.distributor_id FROM public.member6_exposure(r.incident_id,r.scope_at) e
 WHERE e.pallet_id=p.pallet_id AND e.distributor_id IS NOT NULL
) x ON true
LEFT JOIN public.recall_distributor rd ON rd.recall_id=r.recall_id AND rd.distributor_id=x.distributor_id
LEFT JOIN public.distributor d ON d.distributor_id=rd.distributor_id
ORDER BY p.pallet_id,d.distributor_id;

-- Q8 Batch genealogy. Aggregate each child collection independently to avoid multiplying amounts.
WITH input AS (SELECT 4002 AS production_batch_id)
SELECT b.batch_code,b.recipe_version_id,
 (SELECT jsonb_agg(jsonb_build_array(ingredient_lot_id,used_quantity,uom_id) ORDER BY ingredient_lot_id)
  FROM public.batch_ingredient_usage WHERE production_batch_id=b.production_batch_id) AS lot_qty_unit,
 (SELECT array_agg(pack_id ORDER BY pack_id) FROM public.pack
  WHERE production_batch_id=b.production_batch_id) AS packs,
 (SELECT jsonb_agg(jsonb_build_array(source_batch_id,rework_quantity,uom_id) ORDER BY source_batch_id)
  FROM public.rework_event WHERE target_batch_id=b.production_batch_id) AS received_from_qty_unit,
 (SELECT jsonb_agg(jsonb_build_array(target_batch_id,rework_quantity,uom_id) ORDER BY target_batch_id)
  FROM public.rework_event WHERE source_batch_id=b.production_batch_id) AS sent_to_qty_unit
FROM input JOIN public.production_batch b USING(production_batch_id);

-- Q9 Upstream and downstream transformation history for the selected lot.
WITH input AS (SELECT 16 AS lot_id)
SELECT DISTINCT CASE WHEN a.node_id=x.lot_id THEN 'START' WHEN dir.back THEN 'UPSTREAM'
                     ELSE 'DOWNSTREAM' END AS direction,l.ingredient_lot_id,l.lot_code
FROM input x CROSS JOIN (VALUES(true),(false)) dir(back)
CROSS JOIN LATERAL public.member6_trace('LOT',x.lot_id,dir.back) a
JOIN public.ingredient_lot l ON a.node_type='LOT' AND a.node_id=l.ingredient_lot_id
ORDER BY direction,l.ingredient_lot_id;

-- Q10 Completeness exceptions. Zero rows expected. Check actual inputs, membership and destination.
SELECT s.shipment_code,sp.pallet_id,pp.pack_id,p.production_batch_id,d.distributor_id
FROM public.shipment s LEFT JOIN public.shipment_pallet sp USING(shipment_id)
LEFT JOIN public.distributor d USING(distributor_id)
LEFT JOIN public.pallet_pack pp ON pp.pallet_id=sp.pallet_id AND pp.loaded_at<=sp.loaded_at
 AND (pp.unloaded_at IS NULL OR sp.loaded_at<pp.unloaded_at)
LEFT JOIN public.pack p ON p.pack_id=pp.pack_id
LEFT JOIN public.production_batch b ON b.production_batch_id=p.production_batch_id
WHERE s.shipment_status IN ('IN_TRANSIT','DELIVERED','RETURNED') AND
 (d.distributor_id IS NULL OR b.production_batch_id IS NULL OR NOT EXISTS (
   SELECT FROM public.batch_ingredient_usage u JOIN public.ingredient_lot l USING(ingredient_lot_id)
   WHERE u.production_batch_id=b.production_batch_id))
ORDER BY s.shipment_code,sp.pallet_id,pp.pack_id;

-- Additional integration dashboard. Four hours are measured from detection to calculated scope.
SELECT * FROM public.member6_recall_progress ORDER BY recall_id;

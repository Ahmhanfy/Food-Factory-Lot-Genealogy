-- Q4. Total incoming rework per batch in its output UOM.
SELECT b.production_batch_id, b.batch_code, u.code,
       COALESCE(sum(r.rework_quantity),0) AS incoming_rework
FROM public.production_batch b
JOIN public.uom u ON u.uom_id = b.output_uom_id
LEFT JOIN public.rework_event r ON r.target_batch_id = b.production_batch_id
GROUP BY b.production_batch_id, u.code ORDER BY b.production_batch_id;

-- Actual lot usage, alongside the version referenced at production.
SELECT b.batch_code, b.recipe_version_id, l.lot_code, i.ingredient_name,
       a.used_quantity, u.code, a.usage_timestamp
FROM public.production_batch b
JOIN public.batch_ingredient_usage a USING (production_batch_id)
JOIN public.ingredient_lot l USING (ingredient_lot_id)
JOIN public.ingredient i USING (ingredient_id)
JOIN public.uom u ON u.uom_id = a.uom_id
WHERE b.production_batch_id = 4001 ORDER BY a.usage_timestamp;

-- Production segment of forward trace. Demo starts at source lot 1.
WITH RECURSIVE lots(lot_id) AS (
 SELECT 1
 UNION
 SELECT o.ingredient_lot_id FROM lots l
 JOIN public.lot_transformation_input i ON i.ingredient_lot_id = l.lot_id
 JOIN public.lot_transformation t USING (transformation_id)
 JOIN public.lot_transformation_output o USING (transformation_id)
 WHERE t.status = 'COMPLETED'
), impacted(batch_id) AS (
 SELECT a.production_batch_id FROM lots l
 JOIN public.batch_ingredient_usage a ON a.ingredient_lot_id = l.lot_id
 UNION
 SELECT r.target_batch_id FROM impacted b JOIN public.rework_event r ON r.source_batch_id = b.batch_id
)
SELECT b.production_batch_id, b.batch_code FROM impacted i
JOIN public.production_batch b ON b.production_batch_id = i.batch_id
ORDER BY b.production_batch_id;

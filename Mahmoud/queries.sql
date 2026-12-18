-- Plan Q3. Replace Milk with the allergen to look up.
SELECT DISTINCT p.product_name, r.recipe_name, v.recipe_version_id,
       v.version_number, a.allergen_name, ia.source_type
FROM public.product p
JOIN public.recipe r USING (product_id)
JOIN public.recipe_version v USING (recipe_id)
JOIN public.recipe_version_ingredient vi USING (recipe_version_id)
JOIN public.ingredient_allergen ia USING (ingredient_id)
JOIN public.allergen a USING (allergen_id)
WHERE a.allergen_name = 'Milk' AND v.status = 'APPROVED'
ORDER BY p.product_name, r.recipe_name, v.version_number, ia.source_type;

-- Planned formulation for one version.
SELECT vi.sequence_no, i.ingredient_name, vi.required_quantity, u.code AS uom
FROM public.recipe_version_ingredient vi
JOIN public.ingredient i USING (ingredient_id)
JOIN public.uom u ON u.uom_id = vi.uom_id
WHERE vi.recipe_version_id = 3001
ORDER BY vi.sequence_no;

-- Member 3 handoff. Look up versions eligible at the example batch start.
SELECT recipe_id, recipe_version_id, version_number
FROM public.recipe_version
WHERE status = 'APPROVED'
  AND effective_from <= TIMESTAMPTZ '2026-12-18 08:00:00+02'
  AND (effective_to IS NULL OR TIMESTAMPTZ '2026-12-18 08:00:00+02' < effective_to)
ORDER BY recipe_id, version_number;

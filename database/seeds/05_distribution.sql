-- Historical demo on a fresh Member 4 seed. Never change pack membership.
BEGIN;
SET LOCAL TIME ZONE 'Africa/Cairo';
CREATE TEMP TABLE demo_trips ON COMMIT DROP AS
WITH times AS (
 SELECT max(coalesce(unloaded_at, loaded_at)) + interval '1 hour' AS departure,
        max(unloaded_at) FILTER (WHERE pack_id=9001 AND pallet_id=10001) AS transfer
 FROM public.pallet_pack
)
SELECT 1 AS n, 10001 AS pallet_id, transfer - interval '1 hour' AS departure,
       transfer - interval '30 minutes' AS arrival, 'RETURNED' AS state FROM times
UNION ALL
SELECT i+1,10000+i,departure,CASE WHEN i<=13 THEN departure + interval '1 day' END,
       CASE WHEN i<=13 THEN 'DELIVERED' ELSE 'IN_TRANSIT' END
FROM times CROSS JOIN generate_series(1,15) g(i);
INSERT INTO public.distributor(distributor_name, contact_person, phone, email, address)
SELECT city || ' Foods Distribution', 'Contact ' || n, '011' || lpad(n::text,8,'0'),
       'ops' || n || '@distribution.example', city
FROM unnest(ARRAY['Giza','Cairo','Alexandria','Suez','Mansoura','Tanta','Aswan',
    'Luxor','Ismailia','Port Said','Fayoum','Minya','Zagazig','Banha','Damietta'])
    WITH ORDINALITY AS cities(city,n);

INSERT INTO public.shipment(shipment_code, distributor_id, shipment_date,
    planned_delivery_at, actual_delivery_at, shipment_status, tracking_number)
SELECT 'SH-M5-' || n, distributor_id, departure::date,
       coalesce(arrival,departure + interval '1 day'), arrival, state, 'TRK-M5-' || n
FROM demo_trips JOIN public.distributor ON email='ops' || (1+(n-1)%15) || '@distribution.example'
ORDER BY n;

INSERT INTO public.shipment_pallet(shipment_id,pallet_id,loaded_at,delivered_at,condition_on_delivery)
SELECT shipment_id,t.pallet_id,departure,arrival,CASE WHEN arrival IS NOT NULL THEN 'GOOD' END
FROM demo_trips t JOIN public.shipment ON shipment_code='SH-M5-' || n ORDER BY n;

-- Leave future simulated departures out of the live warehouse status.
UPDATE public.pallet SET status='SHIPPED'
WHERE pallet_id IN (SELECT pallet_id FROM demo_trips WHERE state <> 'RETURNED' AND departure<=now());
COMMIT;

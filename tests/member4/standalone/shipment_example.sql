-- Run only in the disposable practice database after installing Member 4.
-- Stand-in shipping tables exist only inside this test transaction.
-- Two completed trips for pallet 10001, with a return and a pack transfer between them.
-- A third trip takes pallet 10002 to a different distributor.
BEGIN;
CREATE TEMP TABLE demo_distributor(distributor_id integer PRIMARY KEY, distributor_name text);
CREATE TEMP TABLE demo_shipment(shipment_id integer PRIMARY KEY,shipment_code text,
    distributor_id integer REFERENCES demo_distributor);
CREATE TEMP TABLE demo_shipment_pallet(
    shipment_pallet_id integer PRIMARY KEY, shipment_id integer REFERENCES demo_shipment,
    pallet_id integer NOT NULL, loaded_at timestamptz, delivered_at timestamptz);
INSERT INTO demo_distributor VALUES(12001,'Delta Foods'),(12002,'Harbor Foods');
INSERT INTO demo_shipment VALUES (13001,'DEMO-A',12001),(13002,'DEMO-B',12001),(13003,'DEMO-C',12002);
WITH movement AS (
    SELECT unloaded_at AS t FROM public.pallet_pack WHERE pack_id=9001 AND pallet_id=10001
)
INSERT INTO demo_shipment_pallet
SELECT 14001,13001,10001,t-interval '90 minutes',t-interval '60 minutes' FROM movement
UNION ALL SELECT 14002,13002,10001,t+interval '1 hour',t+interval '2 hours' FROM movement
UNION ALL SELECT 14003,13003,10002,t+interval '1 hour',t+interval '2 hours' FROM movement;
SELECT s.shipment_code,sp.pallet_id,sp.loaded_at,d.distributor_name,
       array_agg(pp.pack_id ORDER BY pp.pack_id) AS packs_at_dispatch,
       bool_or(pp.pack_id=9001) AS includes_9001
FROM demo_shipment_pallet sp JOIN demo_shipment s USING(shipment_id)
JOIN demo_distributor d USING(distributor_id)
JOIN public.pallet_pack pp ON pp.pallet_id=sp.pallet_id
 AND pp.loaded_at<=sp.loaded_at AND (pp.unloaded_at IS NULL OR sp.loaded_at<pp.unloaded_at)
GROUP BY s.shipment_code,sp.pallet_id,sp.loaded_at,d.distributor_name
ORDER BY s.shipment_code;
ROLLBACK;

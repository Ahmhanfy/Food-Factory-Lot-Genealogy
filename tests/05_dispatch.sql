-- Run after Member 4 demo and Member 5 schema, before Member 5 seed.
-- Requires demo packs that have already been loaded as of the database clock.
BEGIN;
DO $$
DECLARE
    dest bigint;
    trip bigint;
    other_trip bigint;
    today date := (statement_timestamp() AT TIME ZONE 'Africa/Cairo')::date;
BEGIN
    INSERT INTO public.distributor(distributor_name) VALUES ('Dispatch test') RETURNING distributor_id INTO dest;
    INSERT INTO public.shipment(shipment_code,distributor_id,shipment_date,planned_delivery_at,shipment_status)
    VALUES ('TEST-A',dest,today,statement_timestamp()+interval '1 day','PLANNED') RETURNING shipment_id INTO trip;
    INSERT INTO public.shipment(shipment_code,distributor_id,shipment_date,planned_delivery_at,shipment_status)
    VALUES ('TEST-B',dest,today,statement_timestamp()+interval '1 day','PLANNED') RETURNING shipment_id INTO other_trip;
    CALL public.member5_dispatch(trip,ARRAY[10002]);
    IF (SELECT status FROM public.pallet WHERE pallet_id=10002) <> 'SHIPPED' THEN
        RAISE EXCEPTION 'Pallet status did not change';
    END IF;
    BEGIN
        CALL public.member5_dispatch(other_trip,ARRAY[10001,10002]);
        RAISE EXCEPTION 'Active pallet dispatched twice';
    EXCEPTION WHEN check_violation OR exclusion_violation THEN NULL;
    END;
    IF EXISTS (SELECT FROM public.shipment_pallet WHERE shipment_id=other_trip)
       OR (SELECT shipment_status FROM public.shipment WHERE shipment_id=other_trip) <> 'PLANNED' THEN
        RAISE EXCEPTION 'Failed dispatch was partially saved';
    END IF;
END $$;
ROLLBACK;

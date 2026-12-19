-- Run immediately after the Member 4 seed and before adding shipment or quality data.
-- Test changes roll back. Explicit temporary test IDs leave identity counters untouched.
BEGIN;
SET LOCAL search_path = pg_catalog, public;
DO $test$
DECLARE
    moved timestamptz;
    amount numeric;
    mixed integer;
BEGIN
    IF (SELECT count(*) FROM public.pack) <> 60
        OR (SELECT count(*) FROM public.pallet) <> 15
        OR (SELECT count(*) FROM public.pallet_pack) <> 61
        OR (SELECT count(*) FROM public.pallet_pack WHERE unloaded_at IS NULL) <> 60 THEN
        RAISE EXCEPTION 'Unexpected demo counts';
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.pallet_pack pp
        JOIN public.pack p USING(pack_id) JOIN public.pallet pl USING(pallet_id)
        WHERE pp.loaded_at < p.packed_at OR pp.loaded_at < pl.created_at
           OR pp.loaded_quantity <> p.net_quantity
    ) THEN RAISE EXCEPTION 'Timing or quantity mismatch'; END IF;

    SELECT count(*) INTO mixed FROM (
        SELECT pp.pallet_id FROM public.pallet_pack pp JOIN public.pack p USING(pack_id)
        WHERE pp.unloaded_at IS NULL GROUP BY pp.pallet_id
        HAVING count(DISTINCT p.production_batch_id)>1
    ) m;
    IF mixed <> 15 THEN RAISE EXCEPTION 'Expected 15 mixed pallets'; END IF;

    SELECT unloaded_at,loaded_quantity INTO STRICT moved,amount
    FROM public.pallet_pack WHERE pack_id=9001 AND pallet_id=10001;
    IF moved IS NULL OR NOT EXISTS (
        SELECT FROM public.pallet_pack WHERE pack_id=9001 AND pallet_id=10002
        AND loaded_at=moved AND unloaded_at IS NULL
    ) THEN RAISE EXCEPTION 'Transfer not contiguous'; END IF;

    IF (SELECT count(*) FROM public.pallet
        WHERE public.member4_packaging_ready(pallet_id,moved + interval '1 hour'))<>15 THEN
        RAISE EXCEPTION 'Not all 15 pallets passed packaging checks';
    END IF;

    BEGIN
        INSERT INTO public.pallet_pack(pallet_pack_id,pallet_id,pack_id,loaded_at,unloaded_at,loaded_quantity)
        OVERRIDING SYSTEM VALUE VALUES(-1,10003,9001,moved-interval '2 minutes',moved-interval '1 minute',amount);
        RAISE EXCEPTION 'Overlapping closed periods accepted';
    EXCEPTION WHEN exclusion_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO public.pallet_pack(pallet_pack_id,pallet_id,pack_id,loaded_at,loaded_quantity)
        OVERRIDING SYSTEM VALUE VALUES(-1,10003,9001,moved+interval '1 minute',amount);
        RAISE EXCEPTION 'A second active membership was accepted';
    EXCEPTION WHEN exclusion_violation THEN NULL;
    END;
    BEGIN
        DELETE FROM public.pallet_pack WHERE pack_id=9001 AND pallet_id=10001;
        RAISE EXCEPTION 'History deletion accepted' USING ERRCODE='P9001';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM NOT LIKE 'Retain membership history%' THEN RAISE; END IF;
    END;
    BEGIN
        UPDATE public.pack SET packed_at=packed_at+interval '1 day' WHERE pack_id=9001;
        RAISE EXCEPTION 'Packing history changed' USING ERRCODE='P9001';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM NOT LIKE 'Pack identity%' THEN RAISE; END IF;
    END;

    -- Close the second interval temporarily, then attempt a mismatched load.
    UPDATE public.pallet_pack SET unloaded_at=moved+interval '1 hour'
     WHERE pack_id=9001 AND unloaded_at IS NULL;
    BEGIN
        INSERT INTO public.pallet_pack(pallet_pack_id,pallet_id,pack_id,loaded_at,loaded_quantity)
        OVERRIDING SYSTEM VALUE VALUES(-1,10003,9001,moved+interval '1 hour',amount+1);
        RAISE EXCEPTION 'Wrong whole-pack quantity accepted' USING ERRCODE='P9001';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM NOT LIKE 'A whole-pack load%' THEN RAISE; END IF;
    END;
    INSERT INTO public.pallet_pack(pallet_pack_id,pallet_id,pack_id,loaded_at,loaded_quantity)
    OVERRIDING SYSTEM VALUE VALUES(-1,10003,9001,moved+interval '1 hour',amount);
    UPDATE public.pack SET status='QUARANTINED' WHERE pack_id=9001;
    IF public.member4_packaging_ready(10003,moved+interval '2 hours') THEN
        RAISE EXCEPTION 'Held pack passed dispatch checks';
    END IF;
    BEGIN
        UPDATE public.pack SET status='RELEASED' WHERE pack_id=9001;
        RAISE EXCEPTION 'Release without approval accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
END $test$;
ROLLBACK;

-- Summary after rollback. Expect 60, 15, 61, 60.
SELECT (SELECT count(*) FROM public.pack) AS packs,
       (SELECT count(*) FROM public.pallet) AS pallets,
       count(*) AS memberships, count(*) FILTER (WHERE unloaded_at IS NULL) AS open_memberships
FROM public.pallet_pack;

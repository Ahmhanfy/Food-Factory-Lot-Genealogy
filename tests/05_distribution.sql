-- Run after the demo seed. All attempted changes are rolled back.
BEGIN;
DO $$
DECLARE
    link public.shipment_pallet%ROWTYPE;
BEGIN
    IF (SELECT count(*) FROM public.member5_manifest) <> 64 OR
       (SELECT array_agg(pallet_id ORDER BY loaded_at) FROM public.member5_manifest WHERE pack_id=9001)
       IS DISTINCT FROM ARRAY[10001,10002] THEN
        RAISE EXCEPTION 'Wrong manifest after pack transfer';
    END IF;
    SELECT sp.* INTO STRICT link FROM public.shipment_pallet sp
    JOIN public.shipment USING (shipment_id) WHERE shipment_code='SH-M5-1';
    IF NOT EXISTS (SELECT 1 FROM public.shipment_pallet JOIN public.shipment USING (shipment_id)
        WHERE pallet_id=link.pallet_id AND shipment_code='SH-M5-2' AND loaded_at > link.delivered_at)
    THEN RAISE EXCEPTION 'Missing redispatch'; END IF;
    BEGIN
        INSERT INTO public.shipment_pallet(shipment_id,pallet_id,loaded_at)
        VALUES(link.shipment_id,link.pallet_id,link.loaded_at);
        RAISE EXCEPTION 'Duplicate accepted';
    EXCEPTION WHEN unique_violation OR check_violation OR exclusion_violation THEN NULL;
    END;
    BEGIN
        UPDATE public.shipment_pallet SET pallet_id=-99999 WHERE shipment_pallet_id=link.shipment_pallet_id;
        RAISE EXCEPTION 'Unknown pallet accepted';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;
    BEGIN
        UPDATE public.shipment_pallet SET delivered_at=loaded_at - interval '1 hour'
        WHERE shipment_pallet_id=link.shipment_pallet_id;
        RAISE EXCEPTION 'Invalid delivery time accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
END $$;
ROLLBACK;


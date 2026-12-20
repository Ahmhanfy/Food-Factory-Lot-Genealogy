-- Member 6 | Quality incidents, containment, recall and traceability
-- Install after the real modules 1 through 5. Never install the production fixture on a shared database.
BEGIN;
SET LOCAL search_path = pg_catalog, public;

CREATE TABLE public.quality_incident (
    incident_id integer GENERATED ALWAYS AS IDENTITY (START WITH 15001) PRIMARY KEY,
    incident_number text NOT NULL UNIQUE CHECK (btrim(incident_number)<>''),
    incident_type text NOT NULL CHECK (btrim(incident_type)<>''),
    severity text NOT NULL CHECK (severity IN ('LOW','MEDIUM','HIGH','CRITICAL')),
    description text NOT NULL, detected_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    reported_by text NOT NULL CHECK (btrim(reported_by)<>''),
    status text NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','INVESTIGATING','CONTAINED','CLOSED')),
    closed_at timestamptz,
    CHECK ((status='CLOSED')=(closed_at IS NOT NULL)), CHECK (closed_at>=detected_at)
);
CREATE TABLE public.incident_lot (
    incident_id integer REFERENCES public.quality_incident ON DELETE RESTRICT,
    ingredient_lot_id integer REFERENCES public.ingredient_lot ON DELETE RESTRICT,
    relevance_note text, PRIMARY KEY(incident_id,ingredient_lot_id)
);
CREATE TABLE public.incident_batch (
    incident_id integer REFERENCES public.quality_incident ON DELETE RESTRICT,
    production_batch_id integer REFERENCES public.production_batch ON DELETE RESTRICT,
    relevance_note text, PRIMARY KEY(incident_id,production_batch_id)
);
CREATE TABLE public.incident_pack (
    incident_id integer REFERENCES public.quality_incident ON DELETE RESTRICT,
    pack_id integer REFERENCES public.pack ON DELETE RESTRICT,
    relevance_note text, PRIMARY KEY(incident_id,pack_id)
);
CREATE INDEX ON public.incident_lot(ingredient_lot_id);
CREATE INDEX ON public.incident_batch(production_batch_id);
CREATE INDEX ON public.incident_pack(pack_id);

-- Keep Member 4's target_type/target_id interface and enforce each target with a real FK.
CREATE TABLE public.quarantine_event (
    quarantine_id integer GENERATED ALWAYS AS IDENTITY (START WITH 16001) PRIMARY KEY,
    incident_id integer NOT NULL REFERENCES public.quality_incident ON DELETE RESTRICT,
    quarantine_code text NOT NULL UNIQUE,
    target_type text NOT NULL CHECK (target_type IN ('LOT','BATCH','PACK','PALLET')),
    target_id integer NOT NULL,
    lot_ref integer GENERATED ALWAYS AS (CASE WHEN target_type='LOT' THEN target_id END) STORED
        REFERENCES public.ingredient_lot ON DELETE RESTRICT,
    batch_ref integer GENERATED ALWAYS AS (CASE WHEN target_type='BATCH' THEN target_id END) STORED
        REFERENCES public.production_batch ON DELETE RESTRICT,
    pack_ref integer GENERATED ALWAYS AS (CASE WHEN target_type='PACK' THEN target_id END) STORED
        REFERENCES public.pack ON DELETE RESTRICT,
    pallet_ref integer GENERATED ALWAYS AS (CASE WHEN target_type='PALLET' THEN target_id END) STORED
        REFERENCES public.pallet ON DELETE RESTRICT,
    quarantined_at timestamptz NOT NULL DEFAULT statement_timestamp(), released_at timestamptz,
    reason text NOT NULL CHECK (btrim(reason)<>''),
    status text NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','RELEASED')),
    authorized_by text NOT NULL CHECK (btrim(authorized_by)<>''),
    released_by text, release_note text,
    CHECK ((status='ACTIVE' AND released_at IS NULL AND released_by IS NULL AND release_note IS NULL)
        OR (status='RELEASED' AND released_at IS NOT NULL AND released_at>=quarantined_at
            AND coalesce(btrim(released_by),'')<>'' AND coalesce(btrim(release_note),'')<>''))
);
CREATE UNIQUE INDEX member6_one_hold_per_incident ON public.quarantine_event(incident_id,target_type,target_id)
 WHERE status='ACTIVE';
CREATE INDEX ON public.quarantine_event(target_type,target_id,quarantined_at DESC);
CREATE TABLE public.recall_case (
    recall_id integer GENERATED ALWAYS AS IDENTITY (START WITH 17001) PRIMARY KEY,
    incident_id integer NOT NULL REFERENCES public.quality_incident ON DELETE RESTRICT,
    recall_number text NOT NULL UNIQUE, opened_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    closed_at timestamptz, recall_reason text NOT NULL,
    scope_status text NOT NULL DEFAULT 'PENDING' CHECK (scope_status IN ('PENDING','PARTIAL','CALCULATED')),
    scope_at timestamptz,
    case_status text NOT NULL DEFAULT 'OPEN' CHECK (case_status IN ('OPEN','IN_PROGRESS','CLOSED')),
    owner text NOT NULL CHECK (btrim(owner)<>''),
    CHECK ((scope_status='CALCULATED')=(scope_at IS NOT NULL)),
    CHECK (scope_at>=opened_at), CHECK ((case_status='CLOSED')=(closed_at IS NOT NULL)),
    CHECK (closed_at>=scope_at AND closed_at>=opened_at)
);
CREATE INDEX ON public.recall_case(incident_id);
CREATE TABLE public.recall_pallet (
    recall_pallet_id integer GENERATED ALWAYS AS IDENTITY (START WITH 18001) PRIMARY KEY,
    recall_id integer NOT NULL REFERENCES public.recall_case ON DELETE RESTRICT,
    pallet_id integer NOT NULL REFERENCES public.pallet ON DELETE RESTRICT,
    affected_quantity numeric(14,3) NOT NULL CHECK (affected_quantity>0 AND affected_quantity<>'NaN'::numeric),
    uom_id integer NOT NULL REFERENCES public.uom ON DELETE RESTRICT,
    recovery_status text NOT NULL DEFAULT 'REQUESTED'
        CHECK (recovery_status IN ('REQUESTED','PARTIAL','RECOVERED','ACCOUNTED_FOR')),
    recovered_at timestamptz, disposition text NOT NULL DEFAULT 'PENDING',
    UNIQUE(recall_id,pallet_id,uom_id),
    CHECK ((recovery_status IN ('RECOVERED','ACCOUNTED_FOR'))=(recovered_at IS NOT NULL)),
    CHECK (recovered_at IS NULL OR (btrim(disposition)<>'' AND disposition<>'PENDING'))
);
CREATE INDEX ON public.recall_pallet(pallet_id);
CREATE TABLE public.recall_distributor (
    recall_distributor_id integer GENERATED ALWAYS AS IDENTITY (START WITH 19001) PRIMARY KEY,
    recall_id integer NOT NULL REFERENCES public.recall_case ON DELETE RESTRICT,
    distributor_id bigint NOT NULL REFERENCES public.distributor ON DELETE RESTRICT,
    notification_date timestamptz, channel text CHECK (channel IN ('EMAIL','PHONE','PORTAL','SMS')),
    acknowledgment_status text NOT NULL DEFAULT 'PENDING'
      CHECK (acknowledgment_status IN ('PENDING','SENT','ACKNOWLEDGED','DECLINED')),
    response_date timestamptz, notes text, UNIQUE(recall_id,distributor_id),
    CHECK ((notification_date IS NULL)=(channel IS NULL)),
    CHECK ((acknowledgment_status='PENDING')=(notification_date IS NULL)),
    CHECK ((acknowledgment_status IN ('ACKNOWLEDGED','DECLINED'))=(response_date IS NOT NULL)),
    CHECK (response_date>=notification_date)
);
CREATE INDEX ON public.recall_distributor(distributor_id);

-- Trace physical inputs only. UNION over typed node IDs terminates even if upstream data has a cycle.
CREATE VIEW public.member6_edges AS
SELECT 'LOT'::text AS src, i.ingredient_lot_id AS src_id, 'LOT'::text AS dst, o.ingredient_lot_id AS dst_id
FROM public.lot_transformation_input i JOIN public.lot_transformation_output o USING(transformation_id)
JOIN public.lot_transformation t USING(transformation_id) WHERE t.status='COMPLETED'
UNION ALL SELECT 'LOT',ingredient_lot_id,'BATCH',production_batch_id FROM public.batch_ingredient_usage
UNION ALL SELECT 'BATCH',source_batch_id,'BATCH',target_batch_id FROM public.rework_event
UNION ALL SELECT 'BATCH',production_batch_id,'PACK',pack_id FROM public.pack;

CREATE FUNCTION public.member6_trace(kind text, root_id integer, backwards boolean DEFAULT false)
RETURNS TABLE(node_type text,node_id integer) LANGUAGE sql STABLE STRICT AS $$
    WITH RECURSIVE walk(t,id) AS (
        SELECT kind,root_id
        UNION
        SELECT CASE WHEN backwards THEN e.src ELSE e.dst END,
               CASE WHEN backwards THEN e.src_id ELSE e.dst_id END
        FROM walk w JOIN public.member6_edges e
        ON (NOT backwards AND (e.src,e.src_id)=(w.t,w.id))
          OR (backwards AND (e.dst,e.dst_id)=(w.t,w.id))
    ) SELECT t,id FROM walk
$$;
CREATE VIEW public.member6_targets AS
SELECT incident_id,'LOT'::text AS kind, ingredient_lot_id AS target_id FROM public.incident_lot
UNION ALL SELECT incident_id,'BATCH',production_batch_id FROM public.incident_batch
UNION ALL SELECT incident_id,'PACK',pack_id FROM public.incident_pack;

CREATE VIEW public.member6_blocked AS
SELECT q.quarantine_id,q.incident_id,q.target_type,q.target_id,t.node_type,t.node_id
FROM public.quarantine_event q
CROSS JOIN LATERAL public.member6_trace(q.target_type,q.target_id) t WHERE q.status='ACTIVE';

-- Enforce indirect lot / rework holds even when a caller inserts a shipment line directly.
CREATE FUNCTION public.member6_check_clearance() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_TABLE_NAME='shipment_pallet' THEN
        IF EXISTS (SELECT FROM public.member6_blocked h
            WHERE (h.node_type='PALLET' AND h.node_id=NEW.pallet_id)
            OR (h.node_type='PACK' AND EXISTS (
                SELECT FROM public.pallet_pack pp WHERE pp.pallet_id=NEW.pallet_id AND pp.pack_id=h.node_id
                AND pp.loaded_at<=NEW.loaded_at AND (pp.unloaded_at IS NULL OR NEW.loaded_at<pp.unloaded_at)))) THEN
            RAISE check_violation USING MESSAGE='Quarantine prevents shipment of this pallet';
        END IF;
    ELSIF TG_TABLE_NAME='pallet' THEN
        IF NEW.status IN ('STORED','RETURNED','SHIPPED') AND EXISTS (
            SELECT FROM public.member6_blocked h JOIN public.pallet_pack pp
              ON h.node_type='PACK' AND pp.pack_id=h.node_id
            WHERE pp.pallet_id=NEW.pallet_id AND pp.loaded_at<=statement_timestamp()
              AND (pp.unloaded_at IS NULL OR pp.unloaded_at>statement_timestamp())
        ) AND (NEW.status='SHIPPED' OR OLD.status='QUARANTINED') THEN
            RAISE check_violation USING MESSAGE='Pallet includes a held pack';
        END IF;
    ELSIF TG_TABLE_NAME='pack' THEN
        IF NEW.status='RELEASED' AND EXISTS (SELECT FROM public.member6_blocked
            WHERE (node_type='BATCH' AND node_id=NEW.production_batch_id)
               OR (node_type='PACK' AND node_id=NEW.pack_id)) THEN
            RAISE check_violation USING MESSAGE='Quarantine prevents release of this pack';
        END IF;
    ELSIF TG_TABLE_NAME='production_batch' THEN
        IF NEW.status IN ('RELEASED','COMPLETED','AVAILABLE') AND EXISTS
            (SELECT FROM public.member6_blocked WHERE node_type='BATCH' AND node_id=NEW.production_batch_id)
        THEN RAISE check_violation USING MESSAGE='Quarantine prevents batch release'; END IF;
    ELSIF TG_TABLE_NAME='ingredient_lot' THEN
        IF NEW.status IN ('AVAILABLE','RELEASED') AND EXISTS
            (SELECT FROM public.member6_blocked WHERE node_type='LOT' AND node_id=NEW.ingredient_lot_id)
        THEN RAISE check_violation USING MESSAGE='Quarantine prevents lot release'; END IF;
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER member6_clearance BEFORE INSERT ON public.shipment_pallet
 FOR EACH ROW EXECUTE FUNCTION public.member6_check_clearance();
CREATE TRIGGER member6_clearance BEFORE INSERT OR UPDATE OF status ON public.pack
 FOR EACH ROW EXECUTE FUNCTION public.member6_check_clearance();
CREATE TRIGGER member6_clearance BEFORE UPDATE OF status ON public.pallet
 FOR EACH ROW EXECUTE FUNCTION public.member6_check_clearance();
CREATE TRIGGER member6_clearance BEFORE UPDATE OF status ON public.production_batch
 FOR EACH ROW EXECUTE FUNCTION public.member6_check_clearance();
CREATE TRIGGER member6_clearance BEFORE UPDATE OF status ON public.ingredient_lot
 FOR EACH ROW EXECUTE FUNCTION public.member6_check_clearance();


-- History cannot be erased, re-keyed or silently redirected to another target.
CREATE FUNCTION public.member6_guard() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE start_at timestamptz;
BEGIN
    IF TG_OP='DELETE' THEN RAISE check_violation USING MESSAGE='Retain incident and recall history'; END IF;
    IF TG_OP='UPDATE' THEN
        IF (to_jsonb(NEW) - TG_ARGV) IS DISTINCT FROM (to_jsonb(OLD) - TG_ARGV) THEN
            RAISE check_violation USING MESSAGE='Immutable history fields changed';
        END IF;
    END IF;
    IF TG_TABLE_NAME='quality_incident' THEN
        IF TG_OP='UPDATE' AND OLD.status='CLOSED' THEN RAISE check_violation USING MESSAGE='Closed incident'; END IF;
        IF NEW.status='CLOSED' AND (EXISTS (SELECT FROM public.quarantine_event
            WHERE incident_id=NEW.incident_id AND status='ACTIVE')
            OR EXISTS (SELECT FROM public.recall_case WHERE incident_id=NEW.incident_id
                       AND (case_status<>'CLOSED' OR closed_at>NEW.closed_at))) THEN
            RAISE check_violation USING MESSAGE='Resolve holds and recalls first';
        END IF;
    ELSIF TG_TABLE_NAME IN ('recall_pallet','recall_distributor') THEN
        SELECT scope_at INTO start_at FROM public.recall_case
        WHERE recall_id=NEW.recall_id AND case_status='IN_PROGRESS' FOR UPDATE;
        IF start_at IS NULL THEN RAISE check_violation USING MESSAGE='Recall is not in progress'; END IF;
        IF TG_TABLE_NAME='recall_pallet' THEN
            IF NEW.recovered_at<start_at OR (TG_OP='UPDATE' AND OLD.recovered_at IS NOT NULL) THEN
                RAISE check_violation USING MESSAGE='Invalid recovery history';
            END IF;
        ELSE
            IF NEW.notification_date<start_at OR (TG_OP='UPDATE' AND
              (OLD.response_date IS NOT NULL OR (OLD.notification_date IS NOT NULL AND
               (OLD.notification_date,OLD.channel) IS DISTINCT FROM (NEW.notification_date,NEW.channel)))) THEN
                RAISE check_violation USING MESSAGE='Invalid notification history';
            END IF;
        END IF;
    ELSE
        SELECT detected_at INTO start_at FROM public.quality_incident
        WHERE incident_id=NEW.incident_id AND status<>'CLOSED' FOR UPDATE;
        IF NOT FOUND THEN RAISE check_violation USING MESSAGE='Expected an open incident'; END IF;
        IF TG_TABLE_NAME='quarantine_event' THEN
            IF NEW.quarantined_at<start_at OR (TG_OP='INSERT' AND NEW.status<>'ACTIVE')
              OR (TG_OP='UPDATE' AND (OLD.status<>'ACTIVE' OR NEW.status<>'RELEASED'
                      OR NEW.released_at>clock_timestamp())) THEN
                RAISE check_violation USING MESSAGE='Hold must be opened, then released exactly once';
            END IF;
        ELSIF TG_TABLE_NAME='recall_case' THEN
            IF NEW.opened_at<start_at OR (TG_OP='INSERT' AND (NEW.case_status<>'OPEN' OR NEW.scope_status<>'PENDING'))
               OR (TG_OP='UPDATE' AND (OLD.case_status='CLOSED' OR (OLD.scope_at IS NOT NULL AND
                  (NEW.scope_at,NEW.scope_status) IS DISTINCT FROM (OLD.scope_at,OLD.scope_status))
                  OR (OLD.case_status='IN_PROGRESS' AND NEW.case_status='OPEN'))) THEN
                RAISE check_violation USING MESSAGE='Invalid recall transition';
            END IF;
            IF NEW.case_status='CLOSED' AND (NEW.scope_status<>'CALCULATED'
             OR NOT EXISTS (SELECT FROM public.recall_pallet WHERE recall_id=NEW.recall_id)
             OR EXISTS (SELECT FROM public.recall_pallet WHERE recall_id=NEW.recall_id
                        AND (recovered_at IS NULL OR recovered_at>NEW.closed_at))
             OR EXISTS (SELECT FROM public.recall_distributor WHERE recall_id=NEW.recall_id
                        AND (acknowledgment_status<>'ACKNOWLEDGED' OR response_date>NEW.closed_at))
             OR EXISTS (SELECT FROM public.quarantine_event WHERE incident_id=NEW.incident_id AND status='ACTIVE'))
            THEN RAISE check_violation USING MESSAGE='Recall still has unresolved actions'; END IF;
        ELSIF EXISTS (SELECT FROM public.recall_case WHERE incident_id=NEW.incident_id AND scope_at IS NOT NULL) THEN
            RAISE check_violation USING MESSAGE='Scope frozen. Record further findings in a linked investigation';
        END IF;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER history_guard BEFORE INSERT OR UPDATE OR DELETE ON public.quality_incident
 FOR EACH ROW EXECUTE FUNCTION public.member6_guard('status','closed_at');
CREATE TRIGGER history_guard BEFORE INSERT OR UPDATE OR DELETE ON public.incident_lot
 FOR EACH ROW EXECUTE FUNCTION public.member6_guard('relevance_note');
CREATE TRIGGER history_guard BEFORE INSERT OR UPDATE OR DELETE ON public.incident_batch
 FOR EACH ROW EXECUTE FUNCTION public.member6_guard('relevance_note');
CREATE TRIGGER history_guard BEFORE INSERT OR UPDATE OR DELETE ON public.incident_pack
 FOR EACH ROW EXECUTE FUNCTION public.member6_guard('relevance_note');
-- Stored generated columns are computed after BEFORE triggers.
CREATE TRIGGER history_guard BEFORE INSERT OR UPDATE OR DELETE ON public.quarantine_event
 FOR EACH ROW EXECUTE FUNCTION public.member6_guard('lot_ref','batch_ref','pack_ref','pallet_ref',
    'released_at','released_by','release_note','status');
CREATE TRIGGER history_guard BEFORE INSERT OR UPDATE OR DELETE ON public.recall_case
 FOR EACH ROW EXECUTE FUNCTION public.member6_guard('case_status','scope_status','scope_at','closed_at');
CREATE TRIGGER history_guard BEFORE INSERT OR UPDATE OR DELETE ON public.recall_pallet
 FOR EACH ROW EXECUTE FUNCTION public.member6_guard('recovery_status','recovered_at','disposition');
CREATE TRIGGER history_guard BEFORE INSERT OR UPDATE OR DELETE ON public.recall_distributor
 FOR EACH ROW EXECUTE FUNCTION public.member6_guard('notification_date','channel','acknowledgment_status','response_date','notes');

-- Grant EXECUTE on this procedure only to the designated QA role.
CREATE PROCEDURE public.member6_release(code_to_release text, decision text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
BEGIN
    UPDATE public.quarantine_event SET status='RELEASED', released_by=session_user,
        released_at=statement_timestamp(),release_note=decision
    WHERE quarantine_code=code_to_release AND status='ACTIVE';
    IF NOT FOUND THEN RAISE check_violation USING MESSAGE='No active hold with this code'; END IF;
END $$;
REVOKE ALL ON PROCEDURE public.member6_release(text,text) FROM PUBLIC;
REVOKE UPDATE,DELETE,TRUNCATE ON public.quarantine_event FROM PUBLIC;

-- Direct pack defects stay local. A batch or lot root expands to all downstream packs.
CREATE FUNCTION public.member6_affected_packs(incident_key integer)
RETURNS TABLE(pack_id integer) LANGUAGE sql STABLE AS $$
    SELECT DISTINCT n.node_id FROM public.member6_targets r
    CROSS JOIN LATERAL public.member6_trace(r.kind,r.target_id) n
    WHERE r.incident_id=incident_key AND n.node_type='PACK'
$$;

-- Include both actual shipments (even returns) and stock still on a pallet at cutoff.
-- Do not notify every distributor who ever received the same physical pallet.
CREATE FUNCTION public.member6_exposure(incident_key integer, cutoff timestamptz)
RETURNS TABLE(pack_id integer,pallet_id integer,shipment_id bigint,distributor_id bigint)
LANGUAGE sql STABLE AS $$
    WITH affected AS MATERIALIZED (SELECT * FROM public.member6_affected_packs(incident_key))
    SELECT a.pack_id,m.pallet_id,m.shipment_id,m.distributor_id FROM affected a
    JOIN public.member5_manifest m USING(pack_id)
    WHERE m.loaded_at<=cutoff AND m.shipment_status IN ('RETURNED','DELIVERED','IN_TRANSIT')
    UNION ALL
    SELECT a.pack_id,pp.pallet_id,NULL::bigint,NULL::bigint FROM affected a
    JOIN public.pallet_pack pp USING(pack_id)
    WHERE pp.loaded_at<=cutoff AND (pp.unloaded_at IS NULL OR cutoff<pp.unloaded_at)
$$;

CREATE PROCEDURE public.member6_prepare_recall(case_key integer, cutoff timestamptz DEFAULT statement_timestamp())
LANGUAGE plpgsql AS $$
DECLARE c public.recall_case%ROWTYPE; each_id integer; incomplete boolean;
BEGIN
    SELECT * INTO STRICT c FROM public.recall_case WHERE recall_id=case_key FOR UPDATE;
    IF c.scope_at IS NOT NULL THEN RETURN; END IF;
    IF cutoff IS NULL OR cutoff<c.opened_at THEN RAISE check_violation USING MESSAGE='Invalid cutoff'; END IF;
    PERFORM 1 FROM public.quality_incident WHERE incident_id=c.incident_id FOR UPDATE;
    IF NOT EXISTS (SELECT FROM public.member6_targets WHERE incident_id=c.incident_id) THEN
        RAISE check_violation USING MESSAGE='Link at least one actual incident target first';
    END IF;
    SELECT uom_id INTO STRICT each_id FROM public.uom WHERE code='EA';
    SELECT NOT EXISTS (SELECT FROM public.member6_affected_packs(c.incident_id)) OR EXISTS (
        SELECT FROM public.member6_affected_packs(c.incident_id) a
        WHERE NOT EXISTS (SELECT FROM public.member6_exposure(c.incident_id,cutoff) e WHERE e.pack_id=a.pack_id))
    INTO incomplete;
    IF incomplete THEN
        -- The live exposure report is available for investigation. Retry after tracing gaps are fixed.
        UPDATE public.recall_case SET case_status='IN_PROGRESS',scope_status='PARTIAL' WHERE recall_id=case_key;
        RETURN;
    END IF;
    UPDATE public.recall_case SET scope_at=cutoff, case_status='IN_PROGRESS',
      scope_status='CALCULATED' WHERE recall_id=case_key;
    INSERT INTO public.recall_pallet(recall_id,pallet_id,affected_quantity,uom_id)
    SELECT case_key,e.pallet_id,count(DISTINCT e.pack_id),each_id
    FROM public.member6_exposure(c.incident_id,cutoff) e GROUP BY e.pallet_id;
    INSERT INTO public.recall_distributor(recall_id,distributor_id)
    SELECT DISTINCT case_key,e.distributor_id FROM public.member6_exposure(c.incident_id,cutoff) e
    WHERE e.distributor_id IS NOT NULL;
END $$;

CREATE VIEW public.member6_recall_progress AS
SELECT r.recall_id,r.recall_number,i.incident_number,r.case_status,r.scope_status,i.detected_at,
       i.detected_at+interval '4 hours' AS scope_deadline,r.scope_at,
       CASE WHEN r.scope_status='CALCULATED' THEN
            CASE WHEN r.scope_at<=i.detected_at+interval '4 hours' THEN 'ON_TIME' ELSE 'LATE' END
            WHEN now()>i.detected_at+interval '4 hours' THEN 'OVERDUE' ELSE 'PENDING' END AS scope_result,
       a.pallets,a.resolved,d.destinations,d.notified,d.acknowledged
FROM public.recall_case r JOIN public.quality_incident i USING(incident_id)
CROSS JOIN LATERAL (SELECT count(*) AS pallets,count(recovered_at) AS resolved
 FROM public.recall_pallet p WHERE p.recall_id=r.recall_id) a
CROSS JOIN LATERAL (SELECT count(*) AS destinations,count(notification_date) AS notified,
 count(*) FILTER(WHERE acknowledgment_status='ACKNOWLEDGED') AS acknowledged
 FROM public.recall_distributor x WHERE x.recall_id=r.recall_id) d;
COMMIT;

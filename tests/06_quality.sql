-- Demo only. Run after the fresh Member 4 and Member 5 seeds.
BEGIN;
SET LOCAL search_path = pg_catalog,public;
DO $$
BEGIN
 IF EXISTS(SELECT FROM public.quality_incident) THEN RAISE EXCEPTION 'Expected empty quality tables'; END IF;
 IF (SELECT count(*) FROM public.member5_manifest WHERE pack_id=9001)<>2
    OR NOT EXISTS(SELECT FROM public.batch_ingredient_usage)
 THEN RAISE EXCEPTION 'Expected the integrated shipping demo and actual batch usage'; END IF;
END $$;

-- One precise pack-only recall, then fifteen investigations of real input records.
CREATE TEMP TABLE m6_demo ON COMMIT DROP AS
WITH available AS (
 SELECT DISTINCT m.pack_id,m.production_batch_id,u.ingredient_lot_id
 FROM public.member5_manifest m JOIN public.batch_ingredient_usage u USING(production_batch_id)
), numbered AS (
 SELECT *,row_number() OVER (ORDER BY pack_id,ingredient_lot_id) AS seq,
        count(*) OVER() AS total FROM available
), last_trip AS (
 SELECT max(coalesce(delivered_at,loaded_at))+interval '1 hour' AS t FROM public.shipment_pallet
)
SELECT g.n,'M6-'||lpad(g.n::text,3,'0') AS tag,t+g.n*interval '5 minutes' AS at_time,
       CASE WHEN g.n=1 THEN 9001 ELSE s.pack_id END AS pack_id,s.production_batch_id,
       CASE WHEN g.n=2 AND EXISTS (SELECT FROM public.member6_trace('LOT',1)
               WHERE node_type='PACK' AND node_id=s.pack_id) THEN 1 ELSE s.ingredient_lot_id END AS lot_id
FROM generate_series(1,16) g(n) CROSS JOIN last_trip
JOIN numbered s ON s.seq=1+((greatest(g.n,2)-2)*5)%s.total;
DO $$ BEGIN IF (SELECT count(*) FROM m6_demo)<>16 THEN
 RAISE EXCEPTION 'Missing ingredient usage for shipped batches'; END IF; END $$;

INSERT INTO public.quality_incident(incident_number,incident_type,severity,description,detected_at,reported_by,status)
SELECT 'QI-'||tag,CASE WHEN n=1 THEN 'PACKAGING_DEFECT' ELSE 'CONTAMINATION' END,
       CASE WHEN n=2 THEN 'CRITICAL' ELSE 'HIGH' END,
       CASE WHEN n=1 THEN 'Seal defect isolated to pack 9001' ELSE 'Investigate input lot '||lot_id END,
       at_time,'QA shift lead','INVESTIGATING' FROM m6_demo ORDER BY n;
CREATE TEMP VIEW m6_links AS SELECT x.*,i.incident_id FROM m6_demo x
 JOIN public.quality_incident i ON i.incident_number='QI-'||x.tag;
INSERT INTO public.incident_lot SELECT incident_id,lot_id,'Suspected input' FROM m6_links WHERE n>1;
INSERT INTO public.incident_batch SELECT incident_id,production_batch_id,'Sampled batch' FROM m6_links WHERE n>1;
INSERT INTO public.incident_pack SELECT incident_id,pack_id,'Reported pack' FROM m6_links;

INSERT INTO public.quarantine_event(incident_id,quarantine_code,target_type,target_id,quarantined_at,reason,authorized_by)
SELECT incident_id,'H-'||tag,CASE WHEN n=1 THEN 'PACK' ELSE 'LOT' END,
       CASE WHEN n=1 THEN pack_id ELSE lot_id END,at_time+interval '5 minutes',
       'Block distribution pending investigation','QA supervisor'
FROM m6_links ORDER BY n;
-- Simulate a documented clearance on the final sample when the demo timeline is in the past.
UPDATE public.quarantine_event SET status='RELEASED',released_at=quarantined_at+interval '2 hours',
 released_by='Demo quality manager',release_note='Sample cleared after inspection'
 WHERE quarantine_code='H-M6-016' AND quarantined_at+interval '2 hours'<=statement_timestamp();

INSERT INTO public.recall_case(incident_id,recall_number,opened_at,recall_reason,owner)
SELECT incident_id,'RC-'||tag,at_time+interval '15 minutes',
 CASE WHEN n=1 THEN 'Isolate one pack across two trips' ELSE 'Trace suspected ingredient usage' END,
 'Recall lead' FROM m6_links ORDER BY n;
DO $$ DECLARE c record;
BEGIN
 FOR c IN SELECT recall_id,opened_at FROM public.recall_case ORDER BY recall_id LOOP
   CALL public.member6_prepare_recall(c.recall_id,c.opened_at+interval '15 minutes');
 END LOOP;
END $$;
-- Fictional communication and recovery records. No messages are sent by these scripts.
UPDATE public.recall_distributor d SET notification_date=c.scope_at+interval '10 minutes',channel='EMAIL',
 acknowledgment_status=CASE WHEN d.distributor_id%2=1 THEN 'ACKNOWLEDGED' ELSE 'SENT' END,
 response_date=CASE WHEN d.distributor_id%2=1 THEN c.scope_at+interval '25 minutes' END,
 notes='Demo stop-sale notice'
FROM public.recall_case c WHERE d.recall_id=c.recall_id AND c.recall_number IN ('RC-M6-001','RC-M6-002');
UPDATE public.recall_pallet p SET recovery_status='ACCOUNTED_FOR',recovered_at=c.scope_at+interval '40 minutes',
 disposition='Previous trip returned. Pack 9001 transferred to pallet 10002'
FROM public.recall_case c WHERE c.recall_id=p.recall_id AND c.recall_number='RC-M6-001' AND p.pallet_id=10001;
DROP VIEW m6_links;
COMMIT;

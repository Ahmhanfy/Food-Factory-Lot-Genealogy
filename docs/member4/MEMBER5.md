# Member 5 — Start here

**Use public.pallet(pallet_id) as the parent for shipment_pallet.** Member 4 owns pack, pallet and pallet_pack. Member 5 owns distributor, shipment and shipment_pallet.

## Get the pallets

If the team has already installed Member 4, run [member5_handoff.sql](../../database/queries/member5_handoff.sql) now. Otherwise follow the [installation steps](README.md). The practice setup lets you develop before the shared database is ready.

This read-only query returns the pallet IDs, codes, pack lists, source batches, suggested dispatch and delivery times, and the packaging check. On a fresh seed it returns 15 pallets. Use the query's live results for your seed data. The included CSV uses mock dates.

| Pallet ID | Packs after the transfer | Count |
|---|---|---|
| 10001 | 9002, 9003, 9004 | 3 |
| 10002 | 9001, 9005, 9006, 9007, 9008 | 5 |
| 10003–10015 | Four consecutive packs per pallet, from 9009 through 9060 | 4 each |

## Connect your tables

Include this column when creating public.shipment_pallet.

```sql
pallet_id integer NOT NULL REFERENCES public.pallet(pallet_id) ON DELETE RESTRICT
```

Also store shipment_pallet_id, shipment_id, loaded_at, delivered_at and condition_on_delivery per the team dictionary. Use timestamptz for loading and delivery. A shipment belongs to one distributor. Keep historical shipment rows when a pallet is returned and dispatched again.

## Check each dispatch

1. For sample data use suggested_loaded_at or a later time, and set the shipment date consistently. Keep delivered_at null until delivery. A delivered time must be at or after loading.
2. For live dispatch, lock the pallet row with SELECT ... FOR UPDATE in a transaction. Check public.member4_packaging_ready(pallet_id, loaded_at) using the actual shipment timestamp. Require a true result, check for other active trips and apply Member 6's upstream quality holds.
3. Write the shipment assignment and mark the pallet SHIPPED in the same transaction. The status trigger also tests membership at the current database time. Future planned shipments should wait until dispatch for that transition. SHIPPED blocks loading and unloading. Set RETURNED only after return and before another dispatch. Member 5 enforces one active shipment per pallet.
4. Use [after_member5.sql](../../tests/member4/after_member5.sql) after seeding distributor, shipment and shipment_pallet. The first result should contain the packs dispatched. The second should be empty. It flags missing pack history, missing batch links and missing destinations.

## Trace what was on a shipment

Use the membership interval at loading time. An open-only filter would lose moved packs from earlier shipments.

```sql
SELECT sp.shipment_id, sp.pallet_id, sp.loaded_at, p.pack_id, p.production_batch_id
FROM public.shipment_pallet sp
JOIN public.pallet_pack pp ON pp.pallet_id = sp.pallet_id
 AND pp.loaded_at <= sp.loaded_at
 AND (pp.unloaded_at IS NULL OR sp.loaded_at < pp.unloaded_at)
JOIN public.pack p ON p.pack_id = pp.pack_id
ORDER BY sp.shipment_id, sp.pallet_id, p.pack_id;
```

In the practice example pallet 10001 leaves and returns before pack 9001 moves. The first trip includes that pack. A later trip on pallet 10001 excludes it, and the trip on pallet 10002 includes it. See results/06_shipment_example.csv. Route these historical results to Member 6 for recall tracing.

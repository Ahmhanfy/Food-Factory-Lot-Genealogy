# Member 5 | Distribution and shipping

Requires Member 4 packaging at c3f1687 or compatible, including btree_gist.
Extract at the repository root after merging member4-packaging. Do not install over the earlier draft.
Use a fresh PostgreSQL 16 demo database with the repository Docker Compose defaults.

For an isolated test only, start with tests/member4/standalone/mock_parents.sql in an empty
disposable database. On the team database use real UOM and production batches instead.
Follow docs/member4/README.md to load packaging schema and seed once. Then run from the root.

~~~powershell
$files = @(
 'database/schema/05_distribution.sql'
 'tests/05_dispatch.sql'
 'database/seeds/05_distribution.sql'
 'tests/05_distribution.sql'
 'tests/member4/after_member5.sql'
 'database/queries/05_distribution.sql'
)
foreach ($file in $files) {
    Get-Content -Raw $file | docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U factory_admin -d factory_genealogy
    if ($LASTEXITCODE -ne 0) { throw "Stopped at $file" }
}
~~~

The optional live dispatch test requires pallets 10001 and 10002 ready now.
The tests roll back data changes but identity sequences may advance.
The historical demo uses 15 distributors, 16 shipments and 16 assignments. Pallet 10001
returns before pack 9001 moves. All subsequent loads occur one hour after the last
packaging event. Simulated future loads do not change live pallet status.

Member 4's after_member5 check should show 64 pack records and no exceptions.
Member 6 can filter public.member5_manifest by production_batch_id or pack_id and join
distributor by distributor_id. Pack 9001 appears first on 10001 and then on 10002.

For live use, confirm upstream quality clearance with Member 6 before calling
public.member5_dispatch(shipment_id, ARRAY[10001,10002]) for a planned shipment
dated today in Cairo. The procedure locks pallets, checks Member 4 readiness, records
the assignments and marks pallets SHIPPED atomically. Use the procedure for live loads.
The seed inserts simulated history directly. Record delivery times on both shipment and
assignment. After a confirmed return, close the trip interval, mark the shipment RETURNED
and update the returned pallet status in one transaction. Partial returns within a
multi-pallet shipment require team agreement on per-pallet return tracking.

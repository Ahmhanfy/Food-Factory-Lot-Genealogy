# Member 4 — Packaging and pallet management

**Member 5 can start with [MEMBER5.md](MEMBER5.md).** The install creates three permanent tables in the shared PostgreSQL schema. The seed script inserts the demo rows. Run each once.

## How to run

Run each file in order with pgAdmin Query Tool. For the default Docker Compose setup, run these PowerShell commands from the repository root.

```powershell
Get-Content -Raw database/schema/member4_packaging.sql | docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U factory_admin -d factory_genealogy
Get-Content -Raw database/seeds/member4_packaging.sql | docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U factory_admin -d factory_genealogy
Get-Content -Raw tests/member4/verify_member4.sql | docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U factory_admin -d factory_genealogy
Get-Content -Raw database/queries/member4_queries.sql | docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U factory_admin -d factory_genealogy
Get-Content -Raw database/queries/member5_handoff.sql | docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U factory_admin -d factory_genealogy
```

**Shared database.** Install after Members 1–3 have loaded their data and before Members 5–6 insert shipments and quality events. Skip the standalone folder. Existing Member 4 tables cause the installer to stop without replacing them. This is a fresh installation script. If an earlier version was installed, use a fresh integration database or agree on a migration before changing shared tables.

**Practice database.** If upstream scripts are unavailable, use a separate empty PostgreSQL database. First run `tests/member4/standalone/mock_parents.sql`, then the five files above in the same practice database. Run `tests/member4/standalone/shipment_example.sql` for a three-trip example. The shipment example rolls back its temporary data. Keep the mock parents out of the shared schema.

## Dependencies

| Owner | Needed before installation |
|---|---|
| Member 1 | public.uom with uom_id as the key and a non-null dimension for each selected output unit |
| Member 3 | public.production_batch with production_batch_id as the key, output_uom_id, end_time and status |
| Database owner | Support for btree_gist in public. The installer attempts to create the extension. Preinstall it if privileges are restricted. |

The demo takes up to 20 eligible batches in ID order and cycles through them as needed. It needs at least two completed batches with end times, valid units, and no direct hold. It derives event times from these batches. Integer IDs and the status COMPLETED follow the supplied module. The demo assumes one unit for COUNT and PACKAGING, and fractional amounts for measured units. Confirm sensible amounts and available output with Member 3 if their batches use counts or different units.

## Data and rules

| Table | Role | Expected demo result |
|---|---|---|
| pack | Each pack has one production batch and one unit of measure. | 60 rows, IDs 9001–9060 |
| pallet | Each pallet has a unique code, creation time, status and location. | 15 rows, IDs 10001–10015 |
| pallet_pack | Each row records one uninterrupted loading interval for a pack. | 61 rows, 60 open intervals |

The batch must be completed by packing time. Packing and pallet creation must precede or coincide with loading. One membership represents a whole pack. Its loaded_quantity equals pack.net_quantity in pack.uom_id. Count packs with COUNT(*). Keep quantities in different units separate unless a conversion has been agreed.

To move a pack, close its open row by setting unloaded_at and insert the new row in one transaction. An interval includes its start and excludes its end. A GiST exclusion constraint rejects overlapping intervals for one pack, including overlapping historical rows. A pack may change pallets at the exact instant its previous interval ends. Closed rows cannot be edited. Physical deletes are blocked, and identity, origin, creation times and pack measurements are protected.

## Demonstration and checks

Run verify_member4.sql immediately after installation. The script raises an error if a check fails, rolls back test changes and reports **60 packs, 15 pallets, 61 assignments and 60 open assignments**. It checks mixed pallets, contiguous movements, closed and active overlaps, historical edits, quantity mismatches and unapproved releases. If a client stops inside a failed transaction, issue ROLLBACK before retrying.

The four reports in member4_queries.sql show pallet contents at two times, the two assignments of pack 9001, all 15 mixed pallets and the historical pallet IDs reached from a selected batch. The fourth report uses the source batch of pack 9001 by default. Member 6 can substitute any affected batch ID.

The results folder contains example CSV exports from an isolated PostgreSQL 19 PGlite test with the included mock parents. Times are UTC. The 20-batch example produced 9, 2, 15 and 4 rows for reports 1–4. Results 05 and 06 show the handoff and practice shipments. Regenerate exports on the shared database for the final team report.

## Quality and recall integration

Member 6 can reference pack(pack_id) from incident_pack and pallet(pallet_id) from recall_pallet. The optional public.quarantine_event lookup expects quarantine_id, target_type, target_id, quarantined_at, released_at, status and authorized_by. Use PACK, PALLET or BATCH for direct targets. If the team adopts separate bridge tables, adapt member4_hold_state to that contract.

Record an ACTIVE event before changing a pack or pallet to QUARANTINED. To lift the hold, Member 6 records RELEASED with a valid release time and authorizer, then updates the affected status. Local quarantine cannot be lifted without that record. Member 6 controls who may write release decisions and propagates ingredient-lot and rework holds to affected batches or packs. The packaging module does not grant users any quality privileges.

## Test coverage

The installer and verification checks passed in isolated tests with 2, 15 and 20 eligible batches, including ID gaps, alternate ID ranges and dates on either side of the original fixed timestamps. One batch produced the expected prerequisite error. Mock shipping and quality tables exercised foreign keys, dispatch history, an invalid dispatch time, shipment locks, returns, direct holds and recorded release. The repository's Member 1 unit table and all 15 unit rows were also tested with simulated production batches. Actual production, shipping and quality scripts were unavailable.

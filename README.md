# Recall in Four Hours: A Food Factory's Lot Genealogy

## Stack
PostgreSQL 16, Docker Compose, Git/GitHub.

## Start (Windows PowerShell)
1. `Copy-Item .env.example .env`
2. Edit `.env` and set a local password.
3. `docker compose up -d`
4. `docker compose ps`
5. `docker compose exec postgres psql -U factory_admin -d factory_genealogy`
6. Exit psql with `\q`.

## Repository structure
- `database/init/`: first-initialization bootstrap scripts.
- `database/schema/`: domain DDL, one file per team member.
- `database/seeds/`: sample data.
- `database/queries/`: required and advanced queries.
- `docs/`: ERD, data dictionary, assumptions and handoffs.
- `tests/`: integration and edge-case tests.

## Important
Never commit `.env`. The core coursework uses one PostgreSQL database, not six separate databases. Docker init scripts run only when the data volume is first created; later schema changes must be applied explicitly.

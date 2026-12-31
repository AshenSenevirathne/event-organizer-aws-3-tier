# Event Organizer: a basic 3-tier app

Browser → nginx + React (port 8080) → Express API (port 5000) → PostgreSQL (port 5432)

Users can create and view events. There is no login, editing or deleting.

## Run locally

    docker compose up --build

Open http://localhost:8080. `docker compose down` stops it; add `-v` to also delete the data.

## Configuration

| Container | Variable | Default | Notes |
|---|---|---|---|
| frontend | `BACKEND_URL` | `http://backend:5000` | Backend address, with no trailing slash |
| backend | `PORT` | `5000` | |
| backend | `DB_HOST` | `localhost` | RDS endpoint on AWS |
| backend | `DB_PORT` | `5432` | |
| backend | `DB_USER` | `postgres` | |
| backend | `DB_PASSWORD` | `postgres` | Use Secrets Manager on AWS |
| backend | `DB_NAME` | `events` | Must already exist; the table is created on startup |
| backend | `DB_SSL` | `false` | Set to `true` for RDS |

## API

| Method | Path | |
|---|---|---|
| GET | `/api/health` | Backend health check (does not check the database) |
| GET | `/api/events` | List events |
| POST | `/api/events` | Create: `title`, `location`, `event_date`, optional `description` |

## AWS notes

- To deploy to ECS, follow [infra/README.md](infra/README.md).
- Load balancer health checks: `/` for the frontend, `/api/health` for the backend.
- Security groups: internet → public load balancer → frontend:8080 → backend:5000 → RDS:5432.
- nginx looks up the `BACKEND_URL` hostname only at startup, so that name must resolve before the
  frontend starts. If its IP addresses change later (possible with an internal load balancer),
  redeploy the frontend.
- On an ARM Mac, build for x86 Fargate with `docker build --platform linux/amd64`.

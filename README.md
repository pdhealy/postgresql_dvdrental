# PostgreSQL dvdrental Devcontainer

## Introduction

This project provides an automated devcontainer environment for the PostgreSQL `dvdrental` sample database. The container setup initializes and restores `dvdrental` for learning, testing, and query practice, and includes both pgAdmin and the PostgreSQL VS Code extension (`ms-ossdata.vscode-pgsql`) for database access.

## Quick Start

1. Clone the repository:

```bash
git clone <your-repo-url>
cd postgresql_dvdrental
```

2. Create a `.env` file from the example: `cp .devcontainer/.env.example .devcontainer/.env`
3. Open the folder in VS Code.
4. Run **Dev Containers: Reopen in Container**.
5. Wait for the post-create bootstrap to finish restoring `dvdrental`.

## pgAdmin Access and Database Connection

### Login to pgAdmin

1. Open `http://localhost:5050`.
2. Use credentials from `.devcontainer/.env` (defaults shown in `.devcontainer/.env.example`):
	- **Email**: `pgadmin@localhost.localdomain`
	- **Password**: value of `PGADMIN_DEFAULT_PASSWORD` from `.devcontainer/.env.example`

If `localhost:5050` does not load, run this on your host to confirm a pgAdmin container is running:

```bash
docker ps --filter "name=pgadmin" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
```

If container output is empty, the devcontainer stack is not running yet. Reopen the project in the devcontainer, then re-check.

You can also verify the forwarded web endpoint directly:

```bash
curl -I http://localhost:5050
```

Expected result is an HTTP response (for example `200` or `302`).

### Register a new PostgreSQL server in pgAdmin

1. In pgAdmin, right-click **Servers** and choose **Register > Server...**.
2. In **General**:
	- **Name**: `local-postgres` (or any name)
3. In **Connection**:
	- **Host name/address**: `db`
	- **Port**: `5432`
	- **Maintenance database**: `postgres`
	- **Username**: `postgres`
	- **Password**: value of `POSTGRES_PASSWORD` from `.devcontainer/.env`
	- Enable **Save password**
4. Click **Save**.

### Fix an existing broken server entry

1. Right-click the server entry and choose **Properties**.
2. Open the **Connection** tab.
3. Set **Host name/address** to `db` (not `localhost` or `127.0.0.1` inside the devcontainer network).
4. Save and reconnect.

## PostgreSQL VS Code Extension (Optional)

- Extension `ms-ossdata.vscode-pgsql` is auto-installed by the devcontainer.
- Recommended connection profile:
  - **Server Name**: `db` (inside devcontainer) or `localhost` (host-side VS Code)
  - **Port**: `5432`
  - **User**: `postgres`
  - **Database**: `dvdrental`
  - **SSL mode**: `disable`

For screenshots and detailed steps, see `docs/setup/postgresql_vscode_ext/postgresql_vscode_ext.md`.
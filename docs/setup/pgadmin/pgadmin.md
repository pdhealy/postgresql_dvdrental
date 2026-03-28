# pgAdmin Access and Database Connection

## Login to pgAdmin

1. Open your web browser and navigate to `http://localhost:5050`.
2. Enter the pgAdmin credentials from `.devcontainer/.env` (or `.devcontainer/.env.example`):
	- **Email**: `pgadmin@localhost.localdomain`
	- **Password**: `replace-with-a-strong-password`
3. Click **Login**.

## Register a new server in pgAdmin

1. Open pgAdmin.
2. Right-click **Servers** and select **Register** > **Server...**.
3. In **General**:
	- **Name**: any name (for example: `local-postgres`)
4. In **Connection**:
	- **Host name/address**: `db`
	- **Port**: `5432`
	- **Maintenance database**: `postgres`
	- **Username**: `postgres`
	- **Password**: `postgres`
	- Enable **Save password**
5. Click **Save**.

## Fix an existing broken server entry

1. Right-click the server entry.
2. Select **Properties**.
3. Go to the **Connection** tab.
4. Change **Host name/address** from `localhost` or `127.0.0.1` to `db`.
5. Click **Save** and reconnect.
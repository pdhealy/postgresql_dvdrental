# PostgreSQL VS Code Extension Setup

Use these settings to connect to the `dvdrental` database from the PostgreSQL VS Code extension (`ms-ossdata.vscode-pgsql` (intalled automatically)).

## Connection values

- **Server Name**: `db` (when VS Code runs inside the devcontainer) or `localhost` (when using a host-side extension)
- **Authentication Type**: `Password`
- **User Name**: `postgres`
- **Password**: value from `.devcontainer/.env` (`POSTGRES_PASSWORD`)
- **Database Name**: `dvdrental`
- **Port**: `5432`

![Connection form values](docs/setup/postgresql_vscode_ext/postgresql_vscode_ext_srn_1.png)

## SSL mode fix

If you see an error like `server does not support SSL, but SSL was required`, disable SSL in the connection profile.

1. In the connection form, click **Advanced**.
2. Set **SSL mode** to **disable**.
3. Click **Test Connection**.
4. Click **Save & Connect**.

![Advanced SSL settings](docs/setup/postgresql_vscode_ext/postgresql_vscode_ext_srn_2.png)

## Expected final form

After applying the values above, your view should match this layout.

![Completed connection profile](docs/setup/postgresql_vscode_ext/postgresql_vscode_ext_srn_3.png)

## Quick troubleshooting

- **`[Errno -2] Name or service not known`**: use `db` only from inside the devcontainer; use `localhost` from host-side VS Code.
- **Authentication failed**: confirm `POSTGRES_PASSWORD` in `.devcontainer/.env` matches the password saved in the extension.
- **Database not found**: use `dvdrental` (not `db`) for **Database Name**.
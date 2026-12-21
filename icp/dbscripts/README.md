# ICP database initialization scripts

The ICP distribution includes the database schema scripts. Copy the PostgreSQL scripts from the locally downloaded ICP distribution into this directory before first production startup:

- `postgresql_init.sql`
- `credentials_postgresql_init.sql`

These are vendor distribution files and are intentionally not committed to this repository. The production PostgreSQL initialization container applies them to separate `icp_database` and `credentials_db` databases.

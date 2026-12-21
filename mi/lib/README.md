# MI runtime libraries

The production image requires a PostgreSQL JDBC driver here for the MI coordination datasource. Obtain a currently supported PostgreSQL JDBC 4 driver from the official [PostgreSQL JDBC download page](https://jdbc.postgresql.org/download/) and save it as `postgresql-<approved-version>.jar`.

The JAR is intentionally ignored by Git. Record and scan the exact version used in your release process.

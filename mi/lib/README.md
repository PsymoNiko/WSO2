# MI runtime libraries

The ready customer API requires the Microsoft SQL Server JDBC driver here for
`CustomersDataService`. Supply the verified `mssql-jdbc-<version>.jre11.jar`
file, such as `mssql-jdbc-12.8.2.jre11.jar`, before building the MI image.

The production image also requires a PostgreSQL JDBC driver here for the MI
coordination datasource. Obtain a currently supported PostgreSQL JDBC 4 driver
from the official [PostgreSQL JDBC download page](https://jdbc.postgresql.org/download/)
and save it as `postgresql-<approved-version>.jar`.

JARs are intentionally ignored by Git. Record and scan the exact versions used
in your release process.

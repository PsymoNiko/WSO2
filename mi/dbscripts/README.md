# MI PostgreSQL coordination schema

For the two-node deployment, copy the cluster-coordination schema from the official WSO2 MI 4.7.0 distribution into this directory as `postgresql_cluster.sql`:

```text
<MI_HOME>/dbscripts/postgres/postgresql_cluster.sql
```

The `mi-coordination-schema-init` Compose job applies it to the private `mi_coordination` database before either MI node starts. The PostgreSQL JDBC driver must also be placed in `mi/lib/` for the runtime datasource.

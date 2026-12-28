# SQL Server Customer API

This checkout implements two independent customer APIs against the existing `mssql` container and `CompanyDB` database:

- Ballerina at `/api/ballerina`
- MI at `/api/mi`

## Verified components

- SQL Server 2022 container: `mssql`
- Database: `CompanyDB`
- Read-only login: `customer_api_reader`
- MI runtime: `wso2/wso2mi:4.7.0`
- Ballerina runtime: `ballerina/ballerina:2201.14.2`
- Nginx local route: `http://127.0.0.1:8585`

The SQL password and API key are stored in ignored `.env` and `secrets/sqlserver_readonly_password`. Do not commit them.

## Start

```sh
docker compose -f docker-compose-ready.yml up -d --build
docker compose -f docker-compose-ready.yml ps
```

The ready Compose file now creates/updates the `CompanyDB` database and
`customer_api_reader` login each time SQL Server becomes healthy. It creates
its own persistent `mssql_data` volume, so an external
`sql-server_mssql_data` volume is no longer required.

Create the MI runtime separately in ICP. The MI runtime secret must be generated
for the MI profile.

Set in `.env`:

```text
ICP_RUNTIME_SECRET=<MI-generated-secret>
```

Recreate the runtimes after generating secrets:

```sh
docker compose -f docker-compose-ready.yml up -d --force-recreate mi ballerina-customer
```

## API calls

```sh
API_KEY="$(awk -F= '/^CUSTOMER_API_KEY=/{print substr($0,index($0,"=")+1)}' .env)"

curl -H "X-API-Key: $API_KEY" \
  "http://127.0.0.1:8585/api/ballerina/customers?page=1&page_size=20"

curl -H "X-API-Key: $API_KEY" \
  "http://127.0.0.1:8585/api/ballerina/customers/1"

curl -H "Accept: application/json" \
  "http://127.0.0.1:8585/api/mi/customers?offset=0&pageSize=20"

curl -H "Accept: application/json" \
  "http://127.0.0.1:8585/api/mi/customers/1"
```

Run the smoke tests:

```sh
./tests/test-customer-apis.sh
```

## MI Data Service

The MI implementation is deployed from `mi/artifacts/dataservices/CustomersDataService.dbs`. The Microsoft JDBC driver is packaged from `mi/lib/mssql-jdbc-12.8.2.jre11.jar`.

## Ballerina package

The Ballerina project uses `2201.14.2`, `ballerinax/mssql`, `ballerinax/mssql.driver`, and `wso2/icp.runtime.bridge`. The runtime writes `Config.toml` at startup from Docker environment variables.

import ballerina/http;
import ballerina/log;
import ballerina/sql;
import ballerinax/mssql;
import ballerinax/mssql.driver as _;
import wso2/icp.runtime.bridge as _;

configurable string dbHost = "mssql";
configurable int dbPort = 1433;
configurable string dbName = "CompanyDB";
configurable string dbUsername = "customer_api_reader";
configurable string dbPassword = ?;
configurable string apiKey = "replace-with-a-random-api-key";
configurable int httpPort = 8091;

type Customer record {|
    int customerId;
    string firstName;
    string lastName;
    string email;
|};

type CountResult record {|
    int total;
|};

listener http:Listener customerListener = new (httpPort);

final mssql:Client dbClient = check new (
    host = dbHost,
    port = dbPort,
    user = dbUsername,
    password = dbPassword,
    database = dbName,
    options = {
        loginTimeout: 10,
        secureSocket: {
            encrypt: true,
            trustServerCertificate: true
        }
    },
    connectionPool = {
        maxOpenConnections: 10,
        maxConnectionLifeTime: 1800,
        minIdleConnections: 1
    }
);

service / on customerListener {
    resource function get healthz() returns http:Ok {
        return http:OK;
    }

    resource function get customers(http:Request request,
            int page = 1, int page_size = 20)
            returns http:Response {
        http:Response? authResult = authorize(request);
        if authResult is http:Response {
            return authResult;
        }
        if page < 1 || page_size < 1 || page_size > 100 {
            http:Response response = new;
            response.statusCode = 400;
            response.setJsonPayload({
                "error": "Invalid pagination",
                "message": "page must be >= 1 and page_size must be between 1 and 100"
            });
            return response;
        }

        int offset = (page - 1) * page_size;
        do {
            CountResult? countRow = check dbClient->queryRow(
                `SELECT COUNT(*) AS total FROM dbo.Customers`);
            int total = countRow is CountResult ? countRow.total : 0;

            Customer[] customers = [];
            stream<Customer, sql:Error?> resultStream =
                dbClient->query(
                    `SELECT CustomerId AS customerId,
                            FirstName AS firstName,
                            LastName AS lastName,
                            Email AS email
                     FROM dbo.Customers
                     ORDER BY CustomerId
                     OFFSET ${offset} ROWS FETCH NEXT ${page_size} ROWS ONLY`);
            check from Customer customer in resultStream
                do {
                    customers.push(customer);
                };

            http:Response response = new;
            response.statusCode = 200;
            response.setJsonPayload({
                "data": customers,
                "pagination": {
                    "page": page,
                    "pageSize": page_size,
                    "total": total
                }
            });
            return response;
        } on fail error e {
            log:printError("Customer list query failed");
            http:Response response = new;
            response.statusCode = 500;
            response.setJsonPayload({
                "error": "Internal server error",
                "message": "Unable to retrieve customers"
            });
            return response;
        }
    }

    resource function get customers/[int customerId](http:Request request)
            returns http:Response {
        http:Response? authResult = authorize(request);
        if authResult is http:Response {
            return authResult;
        }
        if customerId < 1 {
            http:Response response = new;
            response.statusCode = 400;
            response.setJsonPayload({
                "error": "Invalid customer ID",
                "message": "customer ID must be a positive integer"
            });
            return response;
        }

        do {
            stream<Customer, sql:Error?> resultStream = dbClient->query(
                `SELECT CustomerId AS customerId,
                        FirstName AS firstName,
                        LastName AS lastName,
                        Email AS email
                 FROM dbo.Customers
                 WHERE CustomerId = ${customerId}`);
            record {| Customer value; |}? result = check resultStream.next();
            Customer? customer = result is record {| Customer value; |}
                ? result.value
                : ();
            check resultStream.close();
            if customer is () {
                http:Response response = new;
                response.statusCode = 404;
                response.setJsonPayload({
                    "error": "Customer not found"
                });
                return response;
            }
            http:Response response = new;
            response.statusCode = 200;
            response.setJsonPayload(customer);
            return response;
        } on fail error e {
            log:printError("Customer lookup query failed");
            http:Response response = new;
            response.statusCode = 500;
            response.setJsonPayload({
                "error": "Internal server error",
                "message": "Unable to retrieve the customer"
            });
            return response;
        }
    }
}

function authorize(http:Request request)
        returns http:Response? {
    string[]|http:HeaderNotFoundError apiKeys =
        request.getHeaders("X-API-Key");
    if apiKeys is http:HeaderNotFoundError
            || apiKeys.length() != 1
            || apiKeys[0] != apiKey {
        http:Response response = new;
        response.statusCode = 401;
        response.setJsonPayload({
            "error": "Unauthorized"
        });
        return response;
    }
    return ();
}

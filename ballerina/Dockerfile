FROM ballerina/ballerina:2201.14.2 AS build
WORKDIR /build
COPY . .
RUN bal build

FROM eclipse-temurin:25-jre-jammy
RUN addgroup --system --gid 10010 ballerina \
    && adduser --system --uid 10010 --ingroup ballerina ballerina
WORKDIR /app
COPY --from=build --chown=ballerina:ballerina /build/target/bin/customer_api.jar ./customer_api.jar
COPY --chown=ballerina:ballerina entrypoint.sh ./entrypoint.sh
RUN chown -R ballerina:ballerina /app && chmod 0555 ./entrypoint.sh
USER 10010
EXPOSE 8091
ENTRYPOINT ["./entrypoint.sh"]

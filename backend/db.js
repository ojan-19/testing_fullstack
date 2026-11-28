import { Kysely, MssqlDialect } from "kysely";
import * as Tedious from "tedious";
import * as Tarn from "tarn";

export const db = new Kysely({
  dialect: new MssqlDialect({
    tarn: { ...Tarn, options: { min: 0, max: 10 } },
    tedious: {
      ...Tedious,
      connectionFactory: () =>
        new Tedious.Connection({
          server: process.env.DB_SERVER,
          authentication:
  process.env.DB_AUTH === "password"
    ? {
        type: "default",
        options: {
          userName: process.env.DB_USER,
          password: process.env.DB_PASSWORD,
        },
      }
    : { type: "azure-active-directory-default", options: {} },
          options: {
            database: process.env.DB_NAME,
            port: Number(process.env.DB_PORT || 1433),
            encrypt: true,
            trustServerCertificate: process.env.DB_TRUST_CERT === "true",
          },
        }),
    },
  }),
});
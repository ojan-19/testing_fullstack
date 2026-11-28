// Run by the migration job before migrations.
// Creates the app's database user (from its managed identity) and gives it read/write on rows only.
// Safe to run every time: it skips anything that already exists.
import { sql } from "kysely";
import { z } from "zod";
import { db } from "../db.js";

// Values come from infrastructure, but are still validated before touching SQL.
const env = z
  .object({
    APP_DB_USER: z.string().regex(/^[A-Za-z0-9-]{1,128}$/),
    APP_DB_CLIENT_ID: z.guid(),
  })
  .parse(process.env);

try {
  // Names are passed as parameters and quoted with QUOTENAME, never glued into the SQL text.
  // WITH SID + TYPE = E creates an Entra user straight from the identity's client ID,
  // so the SQL server doesn't need permission to look it up in Entra.
  await sql`
    DECLARE @name sysname = ${env.APP_DB_USER};
    DECLARE @sid varbinary(16) = CAST(CAST(${env.APP_DB_CLIENT_ID} AS uniqueidentifier) AS varbinary(16));
    DECLARE @stmt nvarchar(max);

    IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = @name)
    BEGIN
      SET @stmt = N'CREATE USER ' + QUOTENAME(@name) + N' WITH SID = ' + CONVERT(nvarchar(34), @sid, 1) + N', TYPE = E';
      EXEC sp_executesql @stmt;
    END

    SET @stmt = N'ALTER ROLE db_datareader ADD MEMBER ' + QUOTENAME(@name);
    EXEC sp_executesql @stmt;
    SET @stmt = N'ALTER ROLE db_datawriter ADD MEMBER ' + QUOTENAME(@name);
    EXEC sp_executesql @stmt;
  `.execute(db);
  console.log(`App database user "${env.APP_DB_USER}" is ready`);
} finally {
  await db.destroy();
}

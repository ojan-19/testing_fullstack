export async function up(db) {
  await db.schema
    .createTable("Leaves")
    .addColumn("id", "integer", (c) => c.identity().primaryKey())
    .addColumn("days", "integer", (c) => c.notNull())
    .addColumn("type", "varchar(20)", (c) => c.notNull())
    .execute();
}

export async function down(db) {
  await db.schema.dropTable("Leaves").execute();
}
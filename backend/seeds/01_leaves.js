const allowed = ["local", "staging"];

export async function seed(db) {
  if (!allowed.includes(process.env.APP_ENV)) {
    throw new Error(`Seeding blocked: APP_ENV is "${process.env.APP_ENV}"`);
  }

  await db.deleteFrom("Leaves").execute();

  await db
    .insertInto("Leaves")
    .values([
      { days: 3, type: "Annual" },
      { days: 1, type: "Sick" },
      { days: 10, type: "Annual" },
    ])
    .execute();
}
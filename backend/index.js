import express from "express";
import helmet from "helmet"
import {z} from "zod"
import {db} from "./db.js"

const app = express();
app.use(helmet());
app.use(express.json());


const leaveSchema = z.object({
  days: z.coerce.number().int().min(1).max(365),
  type: z.enum(["Annual", "Sick"]),
})

app.post("/api/leave", async (req, res) => {
  const result = leaveSchema.safeParse(req.body);
  if (!result.success){
    return res.status(400).json({error:"Invalid request"});
  }
  console.log(result.data);
  await db.insertInto("leaves").values(result.data).execute();
  res.json({ ok: true });
});




const port = process.env.PORT || 3000
app.listen(port, () => console.log("api is running"));

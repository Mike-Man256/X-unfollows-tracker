import "dotenv/config";
import app from "./app.js";
import { connectDatabase, pool } from "./config/database.js";

const PORT = process.env.PORT || 6368;

async function startServer() {
  try {
    await connectDatabase();

    const server = app.listen(PORT, () => {
      console.log(`🚀 UnfollowRadar API running on port ${PORT}`);
    });

    const shutdown = async (signal) => {
      console.log(`\n${signal} received. Shutting down...`);
      server.close(async () => {
        await pool.end();
        process.exit(0);
      });
    };

    process.on("SIGINT", () => shutdown("SIGINT"));
    process.on("SIGTERM", () => shutdown("SIGTERM"));
  } catch (err) {
    console.error("❌ Database connection failed:", err.message);
    console.error("Server not started.");
    process.exit(1);
  }
}

startServer();
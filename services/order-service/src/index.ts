import express from "express";
import { randomUUID } from "node:crypto";

const app = express();

app.use(express.json({ limit: "16kb" }));

const port = Number(process.env.PORT || 8080);

app.get("/health", (_req, res) => {
  res.json({
    service: "order-service",
    status: "healthy"
  });
});

app.post("/orders", (req, res) => {
  const { productId, quantity } = req.body ?? {};

  if (
    typeof productId !== "string" ||
    !productId.trim() ||
    !Number.isInteger(quantity) ||
    quantity <= 0
  ) {
    return res.status(400).json({
      error: "Invalid order request"
    });
  }

  const order = {
    orderId: randomUUID(),
    productId,
    quantity,
    status: "created"
  };

  console.log(JSON.stringify({
    event: "order_created",
    orderId: order.orderId
  }));

  return res.status(201).json(order);
});

app.listen(port, "0.0.0.0", () => {
  console.log(`Order service listening on ${port}`);
});
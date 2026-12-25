import express from "express";
import { randomUUID } from "node:crypto";

import {
  SecretsManagerClient,
  GetSecretValueCommand
} from "@aws-sdk/client-secrets-manager";

const app = express();

app.use(express.json({ limit: "16kb" }));

const port = Number(process.env.PORT || 8080);
const secretId = process.env.PAYMENT_SECRET_ID;

const secretsManager = new SecretsManagerClient({
  region: process.env.AWS_REGION || "us-east-1"
});

app.get("/health", (_req, res) => {
  res.json({
    service: "payment-service",
    status: "healthy"
  });
});

app.post("/payments", async (req, res) => {
  const { orderId, amount } = req.body ?? {};

  if (
    typeof orderId !== "string" ||
    !orderId.trim() ||
    typeof amount !== "number" ||
    !Number.isFinite(amount) ||
    amount <= 0
  ) {
    return res.status(400).json({
      error: "Invalid payment request"
    });
  }

  if (!secretId) {
    return res.status(503).json({
      error: "Payment provider not configured"
    });
  }

  try {
    const result = await secretsManager.send(
      new GetSecretValueCommand({
        SecretId: secretId
      })
    );

    if (!result.SecretString) {
      throw new Error("MissingSecretValue");
    }

    const credentials = JSON.parse(result.SecretString);

    if (
      typeof credentials.apiKey !== "string" ||
      !credentials.apiKey
    ) {
      throw new Error("InvalidProviderConfiguration");
    }

    const transactionId = randomUUID();

    console.log(JSON.stringify({
      event: "payment_simulated",
      transactionId,
      orderId
    }));

    return res.status(201).json({
      transactionId,
      orderId,
      amount,
      status: "simulated_success"
    });

  } catch (error) {
    console.error(JSON.stringify({
      event: "payment_provider_access_failed",
      errorType: error instanceof Error
        ? error.name
        : "UnknownError"
    }));

    return res.status(503).json({
      error: "Payment provider unavailable"
    });
  }
});

app.listen(port, "0.0.0.0", () => {
  console.log(`Payment service listening on ${port}`);
});
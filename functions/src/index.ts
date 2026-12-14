/**
 * LifeOS assistant backend.
 *
 * The mobile app never sees the OpenAI API key. It calls this HTTPS function
 * with a Firebase ID token; the function verifies the user, applies a daily
 * per-user limit, and forwards a bounded conversation to OpenAI.
 *
 * Deploy:
 *   firebase functions:secrets:set OPENAI_API_KEY
 *   firebase deploy --only functions
 */
import { onRequest } from "firebase-functions/v2/https";
import { defineSecret, defineString, defineInt } from "firebase-functions/params";
import * as logger from "firebase-functions/logger";
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore, FieldValue } from "firebase-admin/firestore";

initializeApp();

const OPENAI_API_KEY = defineSecret("OPENAI_API_KEY");
const OPENAI_MODEL = defineString("OPENAI_MODEL", { default: "gpt-4o-mini" });
const DAILY_LIMIT = defineInt("ASSISTANT_DAILY_LIMIT", { default: 100 });

const MAX_MESSAGES = 12;
const MAX_MESSAGE_CHARS = 4000;
const MAX_CONTEXT_CHARS = 6000;

const SYSTEM_PROMPT = `You are the LifeOS assistant: a calm, practical personal coach built into a
life-management app (tasks, focus, habits, health, medicine reminders, finance).

Guidelines:
- Be concise and specific. Prefer short paragraphs or brief bullet lists.
- Ground advice in the user's data snapshot when it is relevant; say so when data is missing.
- Suggest concrete next actions the user can take in the app (add a task, start a focus session, log water…).
- Be encouraging without being saccharine. Never shame the user about habits, eating or spending.
- You are not a doctor, lawyer or financial adviser. For medication, symptoms or dosing questions,
  tell the user to follow their prescription label and check with their doctor or pharmacist.
- If someone mentions self-harm or a crisis, respond with care and encourage them to contact local
  emergency services or a crisis line.`;

type ChatMessage = { role: "user" | "assistant"; content: string };

function sanitizeMessages(raw: unknown): ChatMessage[] {
  if (!Array.isArray(raw)) return [];
  return raw
    .filter(
      (m): m is ChatMessage =>
        typeof m === "object" &&
        m !== null &&
        (m.role === "user" || m.role === "assistant") &&
        typeof m.content === "string" &&
        m.content.trim().length > 0,
    )
    .slice(-MAX_MESSAGES)
    .map((m) => ({ role: m.role, content: m.content.slice(0, MAX_MESSAGE_CHARS) }));
}

async function withinDailyLimit(uid: string): Promise<boolean> {
  const day = new Date().toISOString().slice(0, 10);
  const ref = getFirestore().doc(`users/${uid}/meta/assistantUsage`);
  return getFirestore().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const data = snap.data();
    const count = data?.day === day ? (data?.count as number) ?? 0 : 0;
    if (count >= DAILY_LIMIT.value()) return false;
    tx.set(ref, { day, count: count + 1, updatedAt: FieldValue.serverTimestamp() });
    return true;
  });
}

export const assistant = onRequest(
  { secrets: [OPENAI_API_KEY], timeoutSeconds: 60, memory: "256MiB", cors: false },
  async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).json({ error: "Method not allowed" });
      return;
    }

    // 1. Authenticate the Firebase user.
    const header = req.get("Authorization") ?? "";
    const token = header.startsWith("Bearer ") ? header.slice(7) : "";
    if (!token) {
      res.status(401).json({ error: "Missing credentials" });
      return;
    }
    let uid: string;
    try {
      uid = (await getAuth().verifyIdToken(token)).uid;
    } catch {
      res.status(401).json({ error: "Invalid or expired session" });
      return;
    }

    // 2. Validate input.
    const messages = sanitizeMessages(req.body?.messages);
    if (messages.length === 0 || messages[messages.length - 1].role !== "user") {
      res.status(400).json({ error: "Send at least one user message" });
      return;
    }
    const context = JSON.stringify(req.body?.context ?? {}).slice(0, MAX_CONTEXT_CHARS);

    // 3. Rate limit.
    if (!(await withinDailyLimit(uid))) {
      res.status(429).json({ error: "Daily assistant limit reached" });
      return;
    }

    // 4. Call OpenAI.
    try {
      const response = await fetch("https://api.openai.com/v1/chat/completions", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${OPENAI_API_KEY.value()}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          model: OPENAI_MODEL.value(),
          messages: [
            { role: "system", content: `${SYSTEM_PROMPT}\n\nUser's LifeOS snapshot (JSON):\n${context}` },
            ...messages,
          ],
          user: uid,
        }),
      });

      if (!response.ok) {
        logger.error("OpenAI error", { status: response.status, body: await response.text() });
        res.status(502).json({ error: "The assistant is unavailable right now" });
        return;
      }

      const data = (await response.json()) as {
        choices?: { message?: { content?: string } }[];
      };
      const reply = data.choices?.[0]?.message?.content?.trim();
      if (!reply) {
        res.status(502).json({ error: "The assistant returned an empty reply" });
        return;
      }
      res.json({ reply });
    } catch (e) {
      logger.error("Assistant failure", e);
      res.status(500).json({ error: "Something went wrong" });
    }
  },
);

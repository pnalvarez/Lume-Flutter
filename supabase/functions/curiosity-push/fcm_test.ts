// Run with: deno test supabase/functions/curiosity-push/fcm_test.ts
import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { buildMessage, isInvalidTokenError, sendAll } from "./fcm.ts";

const sa = { project_id: "p", client_email: "x@p.iam", private_key: "" };

Deno.test("buildMessage uses the teaser as body and carries only the day", () => {
  const m = buildMessage({ token: "t", title: "T", teaser: "tease", day: "2026-11-28" }) as {
    message: { notification: { body: string }; data: Record<string, string> };
  };
  assertEquals(m.message.notification.body, "tease");
  assertEquals(m.message.data, { day: "2026-11-28" });
});

Deno.test("isInvalidTokenError only flags dead tokens", () => {
  assertEquals(isInvalidTokenError(404, "NOT_FOUND"), true);
  assertEquals(isInvalidTokenError(400, "UNREGISTERED"), true);
  assertEquals(isInvalidTokenError(500, "INTERNAL"), false);
  assertEquals(isInvalidTokenError(429, "QUOTA_EXCEEDED"), false);
});

Deno.test("sendAll reports failed and invalid tokens", () => {
  const fake = ((_u: string, init: RequestInit) => {
    const token = JSON.parse(init.body as string).message.token;
    if (token === "ok") return Promise.resolve(new Response("{}", { status: 200 }));
    if (token === "dead") {
      return Promise.resolve(
        new Response(JSON.stringify({ error: { status: "NOT_FOUND", details: [{ errorCode: "UNREGISTERED" }] } }), { status: 404 }),
      );
    }
    return Promise.resolve(new Response(JSON.stringify({ error: { status: "INTERNAL" } }), { status: 500 }));
  }) as unknown as typeof fetch;

  return sendAll(
    ["ok", "dead", "flaky"].map((token) => ({ token, title: "t", teaser: "b", day: "d" })),
    sa,
    "at",
    fake,
  ).then((r) => {
    assertEquals(r.sent, 1);
    assertEquals(r.invalidTokens, ["dead"]);
    assertEquals(r.failed.map((f) => f.token).sort(), ["dead", "flaky"]);
  });
});

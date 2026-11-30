// Run with: deno test supabase/functions/curiosity-push/fcm_test.ts
import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { buildMessage, isInvalidTokenError, sendAll } from "./fcm.ts";

const sa = { project_id: "p", client_email: "x@p.iam", private_key: "" };

Deno.test("buildMessage uses the teaser as body and carries the day and attempt", () => {
  const m = buildMessage({ token: "t", title: "T", teaser: "tease", day: "2026-11-28", attempt: 2 }) as {
    message: { notification: { body: string }; data: Record<string, string> };
  };
  assertEquals(m.message.notification.body, "tease");
  assertEquals(m.message.data, { day: "2026-11-28", attempt: "2" });
});

Deno.test("isInvalidTokenError only flags dead tokens", () => {
  assertEquals(isInvalidTokenError("UNREGISTERED"), true);
  assertEquals(isInvalidTokenError("INTERNAL"), false);
  assertEquals(isInvalidTokenError("QUOTA_EXCEEDED"), false);
});

Deno.test("isInvalidTokenError ignores a plain NOT_FOUND (wrong project_id)", () => {
  assertEquals(isInvalidTokenError("NOT_FOUND"), false);
  assertEquals(isInvalidTokenError(undefined), false);
});

Deno.test("isInvalidTokenError treats INVALID_ARGUMENT as dead only for the token field", () => {
  assertEquals(isInvalidTokenError("INVALID_ARGUMENT"), false);
  assertEquals(
    isInvalidTokenError("INVALID_ARGUMENT", [{ fieldViolations: [{ field: "message.data" }] }]),
    false,
  );
  assertEquals(
    isInvalidTokenError("INVALID_ARGUMENT", [{ fieldViolations: [{ field: "message.token" }] }]),
    true,
  );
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
    if (token === "wrong-project") {
      return Promise.resolve(
        new Response(JSON.stringify({ error: { status: "NOT_FOUND" } }), { status: 404 }),
      );
    }
    if (token === "malformed") {
      return Promise.resolve(
        new Response(
          JSON.stringify({
            error: {
              status: "INVALID_ARGUMENT",
              details: [{ fieldViolations: [{ field: "message.token" }] }],
            },
          }),
          { status: 400 },
        ),
      );
    }
    return Promise.resolve(new Response(JSON.stringify({ error: { status: "INTERNAL" } }), { status: 500 }));
  }) as unknown as typeof fetch;

  return sendAll(
    ["ok", "dead", "flaky", "wrong-project", "malformed"].map((token) => ({ token, title: "t", teaser: "b", day: "d", attempt: 1 })),
    sa,
    "at",
    fake,
  ).then((r) => {
    assertEquals(r.sent, 1);
    // A 404 without UNREGISTERED (wrong project) must NOT be deleted.
    assertEquals(r.invalidTokens.sort(), ["dead", "malformed"]);
    assertEquals(r.failed.map((f) => f.token).sort(), ["dead", "flaky", "malformed", "wrong-project"]);
  });
});

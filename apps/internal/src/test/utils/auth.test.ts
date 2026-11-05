import { describe, it, expect } from "vitest";
import {
  createSessionToken,
  verifySessionToken,
  SESSION_COOKIE_NAME,
  SESSION_COOKIE_OPTIONS,
} from "@/utils/auth";

describe("Auth Utilities & Security", () => {
  it("creates and successfully verifies a valid signed JWT session token with independent admin flag", async () => {
    const payload = {
      userId: "usr-12345",
      email: "maelgarnier5@gmail.com",
      role: "DIRECTOR",
      isAdmin: true,
    };

    const token = await createSessionToken(payload);
    expect(typeof token).toBe("string");
    expect(token.split(".")).toHaveLength(3);

    const verified = await verifySessionToken(token);
    expect(verified).not.toBeNull();
    expect(verified?.sub).toBe("usr-12345");
    expect(verified?.email).toBe("maelgarnier5@gmail.com");
    expect(verified?.role).toBe("DIRECTOR");
    expect(verified?.isAdmin).toBe(true);
  });

  it("rejects an invalid or tampered token", async () => {
    const payload = {
      userId: "usr-12345",
      email: "maelgarnier5@gmail.com",
      role: "TEACHER",
      isAdmin: false,
    };

    const token = await createSessionToken(payload);
    const tampered = token.slice(0, -6) + "abcdef";

    const verified = await verifySessionToken(tampered);
    expect(verified).toBeNull();

    const empty = await verifySessionToken("");
    expect(empty).toBeNull();
  });

  it("enforces secure httpOnly cookie configuration", () => {
    expect(SESSION_COOKIE_NAME).toBe("cime_session");
    expect(SESSION_COOKIE_OPTIONS.httpOnly).toBe(true);
    expect(SESSION_COOKIE_OPTIONS.sameSite).toBe("lax");
    expect(SESSION_COOKIE_OPTIONS.path).toBe("/");
    expect(SESSION_COOKIE_OPTIONS.maxAge).toBeGreaterThan(0);
  });
});

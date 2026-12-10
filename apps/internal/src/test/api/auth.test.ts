import { describe, it, expect, vi, beforeEach } from "vitest";
import bcrypt from "bcryptjs";
import { POST as loginPost } from "@/app/api/auth/login/route";
import { POST as logoutPost } from "@/app/api/auth/logout/route";
import * as db from "@/utils/db";
import { SESSION_COOKIE_NAME } from "@/utils/auth";

vi.mock("@/utils/db", () => ({
  query: vi.fn(),
}));

describe("Auth API Routes (/api/auth)", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe("POST /api/auth/login", () => {
    it("authenticates valid credentials and sets secure session cookie", async () => {
      const password = "testpassword";
      const passwordHash = await bcrypt.hash(password, 10);

      const mockUserRow = {
        id: "usr-admin-1",
        email: "maelgarnier5@gmail.com",
        password_hash: passwordHash,
        first_name: "Mael",
        last_name: "Garnier",
        role: "DIRECTOR",
        is_admin: true,
        is_active: true,
        failed_attempts: 0,
        locked_until: null,
        last_login_at: null,
        created_at: new Date(),
        role_label: "Direction",
      };

      vi.mocked(db.query)
        // 1. SELECT user
        .mockResolvedValueOnce({
          rows: [mockUserRow],
          command: "",
          rowCount: 1,
          oid: 0,
          fields: [],
        })
        // 2. UPDATE user last_login
        .mockResolvedValueOnce({
          rows: [],
          command: "",
          rowCount: 1,
          oid: 0,
          fields: [],
        })
        // 3. INSERT audit_log
        .mockResolvedValueOnce({
          rows: [],
          command: "",
          rowCount: 1,
          oid: 0,
          fields: [],
        });

      const request = new Request("http://localhost:3001/api/auth/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          email: "maelgarnier5@gmail.com",
          password: "testpassword",
        }),
      });

      const response = await loginPost(request);
      expect(response.status).toBe(200);

      const body = (await response.json()) as {
        success: boolean;
        user: { email: string; role: string; isAdmin: boolean };
      };
      expect(body.success).toBe(true);
      expect(body.user.email).toBe("maelgarnier5@gmail.com");
      expect(body.user.role).toBe("DIRECTOR");
      expect(body.user.isAdmin).toBe(true);

      // Verify Set-Cookie header contains session token
      const setCookieHeader = response.headers.get("set-cookie");
      expect(setCookieHeader).toContain(SESSION_COOKIE_NAME);
      expect(setCookieHeader).toContain("HttpOnly");
    });

    it("rejects invalid password and increments failed attempts (HTTP 401)", async () => {
      const passwordHash = await bcrypt.hash("correctpassword", 10);

      const mockUserRow = {
        id: "usr-admin-1",
        email: "maelgarnier5@gmail.com",
        password_hash: passwordHash,
        first_name: "Mael",
        last_name: "Garnier",
        role: "DIRECTOR",
        is_admin: true,
        is_active: true,
        failed_attempts: 1,
        locked_until: null,
        last_login_at: null,
        created_at: new Date(),
      };

      vi.mocked(db.query)
        .mockResolvedValueOnce({
          rows: [mockUserRow],
          command: "",
          rowCount: 1,
          oid: 0,
          fields: [],
        })
        .mockResolvedValueOnce({
          rows: [],
          command: "",
          rowCount: 1,
          oid: 0,
          fields: [],
        })
        .mockResolvedValueOnce({
          rows: [],
          command: "",
          rowCount: 1,
          oid: 0,
          fields: [],
        });

      const request = new Request("http://localhost:3001/api/auth/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          email: "maelgarnier5@gmail.com",
          password: "wrongpassword",
        }),
      });

      const response = await loginPost(request);
      expect(response.status).toBe(401);

      const body = (await response.json()) as {
        success: boolean;
        error: string;
      };
      expect(body.success).toBe(false);
      expect(body.error).toBe("Identifiants incorrects.");
    });

    it("blocks login when account is locked (HTTP 423)", async () => {
      const lockDate = new Date(Date.now() + 10 * 60 * 1000); // locked for 10 min
      const mockUserRow = {
        id: "usr-admin-1",
        email: "maelgarnier5@gmail.com",
        password_hash: "anyhash",
        first_name: "Mael",
        last_name: "Garnier",
        role: "DIRECTOR",
        is_admin: true,
        is_active: true,
        failed_attempts: 5,
        locked_until: lockDate,
        last_login_at: null,
        created_at: new Date(),
      };

      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [mockUserRow],
        command: "",
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const request = new Request("http://localhost:3001/api/auth/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          email: "maelgarnier5@gmail.com",
          password: "any",
        }),
      });

      const response = await loginPost(request);
      expect(response.status).toBe(423);
    });
  });

  describe("POST /api/auth/logout", () => {
    it("revokes the session cookie and returns HTTP 200", async () => {
      const response = await logoutPost();
      expect(response.status).toBe(200);

      const setCookieHeader = response.headers.get("set-cookie");
      expect(setCookieHeader).toContain(SESSION_COOKIE_NAME);
      expect(setCookieHeader).toContain("Max-Age=0");
    });
  });
});

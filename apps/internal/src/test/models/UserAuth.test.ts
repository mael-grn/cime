import { describe, it, expect } from "vitest";
import bcrypt from "bcryptjs";
import { User } from "@/models/User";

describe("User Model Authentication & Brute Force Protection", () => {
  it("correctly verifies hashed password using async bcrypt", async () => {
    const password = "testpassword123";
    const hash = await bcrypt.hash(password, 10);

    const user = new User(
      "usr-1",
      "test@ecole.fr",
      "Test",
      "User",
      "DIRECTOR",
      true, // isAdmin
      true, // isActive
      hash,
    );

    const isValid = await user.verifyPasswordAsync(password);
    expect(isValid).toBe(true);

    const isInvalid = await user.verifyPasswordAsync("wrongpassword");
    expect(isInvalid).toBe(false);
  });

  it("handles brute force lockout after 5 consecutive failed attempts", () => {
    const user = new User(
      "usr-2",
      "user@ecole.fr",
      "Alex",
      "Dupont",
      "STUDENT",
      false,
    );

    expect(user.isLocked()).toBe(false);
    expect(user.failedAttempts).toBe(0);

    // 4 failed attempts: not yet locked
    for (let i = 0; i < 4; i++) {
      user.recordFailedAttempt();
      expect(user.isLocked()).toBe(false);
    }
    expect(user.failedAttempts).toBe(4);

    // 5th failed attempt: triggers lock
    user.recordFailedAttempt();
    expect(user.failedAttempts).toBe(5);
    expect(user.isLocked()).toBe(true);
    expect(user.lockedUntil).toBeDefined();

    // Permissions denied while locked
    expect(user.hasPermission("VIEW_GRADES")).toBe(false);

    // Reset unlocks account
    user.resetFailedAttempts();
    expect(user.isLocked()).toBe(false);
    expect(user.failedAttempts).toBe(0);
    expect(user.lockedUntil).toBeUndefined();
  });

  it("instantiates properly from database row", () => {
    const row = {
      id: "usr-db-1",
      email: "db@ecole.fr",
      first_name: "Database",
      last_name: "Row",
      role: "DIRECTOR",
      is_admin: true,
      is_active: true,
      password_hash: "$2a$12$somehash",
      last_login_at: new Date("2026-01-01T00:00:00Z"),
      created_at: new Date("2025-01-01T00:00:00Z"),
      failed_attempts: 2,
      locked_until: null,
    };

    const user = User.fromRow(row);
    expect(user.id).toBe("usr-db-1");
    expect(user.email).toBe("db@ecole.fr");
    expect(user.role).toBe("DIRECTOR");
    expect(user.isAdmin).toBe(true);
    expect(user.failedAttempts).toBe(2);
    expect(user.isLocked()).toBe(false);
  });
});

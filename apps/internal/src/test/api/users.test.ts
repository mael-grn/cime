import { describe, it, expect } from 'vitest';
import { GET, POST } from '@/app/api/users/route';

describe('API Route /api/users', () => {
  it('returns the list of users (HTTP 200) without exposing password hashes', async () => {
    const response = await GET();
    expect(response.status).toBe(200);

    const json = (await response.json()) as { success: boolean; data: Array<Record<string, unknown>> };
    expect(json.success).toBe(true);
    expect(Array.isArray(json.data)).toBe(true);
    expect(json.data.length).toBeGreaterThan(0);

    // Verify security: No user object contains passwordHash or password
    for (const user of json.data) {
      expect(user).not.toHaveProperty('passwordHash');
      expect(user).not.toHaveProperty('password');
      expect(user).toHaveProperty('isAdmin');
    }
  });

  it('creates an user with valid parameters and independent admin toggle (HTTP 201)', async () => {
    const uniqueEmail = `test.cuisinier.${Date.now()}@ecole.fr`;
    const payload = {
      email: uniqueEmail,
      firstName: 'Pierre',
      lastName: 'Gagnaire',
      role: 'COOK',
      isAdmin: true,
    };

    const request = new Request('http://localhost:3001/api/users', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });

    const response = await POST(request);
    expect(response.status).toBe(201);

    const json = (await response.json()) as {
      success: boolean;
      data: { email: string; role: string; isAdmin: boolean };
    };
    expect(json.success).toBe(true);
    expect(json.data.email).toBe(uniqueEmail);
    expect(json.data.role).toBe('COOK');
    expect(json.data.isAdmin).toBe(true);
  });

  it('rejects an invalid payload with malformed email (HTTP 400)', async () => {
    const invalidPayload = {
      email: 'bad-email',
      firstName: 'M',
      lastName: 'D',
      role: 'TEACHER',
      isAdmin: false,
    };

    const request = new Request('http://localhost:3001/api/users', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(invalidPayload),
    });

    const response = await POST(request);
    expect(response.status).toBe(400);

    const json = (await response.json()) as { success: boolean; errors: string[] };
    expect(json.success).toBe(false);
    expect(json.errors.length).toBeGreaterThan(0);
  });
});

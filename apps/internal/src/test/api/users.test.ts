import { describe, it, expect, vi, beforeEach } from 'vitest';
import { GET, POST } from '@/app/api/users/route';
import * as db from '@/utils/db';
import * as auth from '@/utils/auth';

vi.mock('@/utils/db', () => ({
  query: vi.fn(),
}));

const mockCookiesGet = vi.fn();
vi.mock('next/headers', () => ({
  cookies: async () => ({
    get: mockCookiesGet,
  }),
}));

describe('API Route /api/users', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('returns the list of users (HTTP 200) without exposing password hashes', async () => {
    mockCookiesGet.mockReturnValue({ value: 'valid-token' });
    vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
      sub: 'usr-admin-1',
      email: 'admin@ecole.fr',
      role: 'DIRECTOR',
      isAdmin: true,
    });

    const mockRows = [
      {
        id: 'usr-1',
        email: 'prof.dubois@ecole.fr',
        first_name: 'Marc',
        last_name: 'Dubois',
        role: 'TEACHER',
        is_admin: false,
        is_active: true,
        last_login_at: null,
        created_at: new Date(),
        role_label: 'Enseignant',
      },
    ];

    vi.mocked(db.query).mockResolvedValueOnce({
      rows: mockRows,
      command: '',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

    const response = await GET();
    expect(response.status).toBe(200);

    const json = (await response.json()) as { success: boolean; data: Array<Record<string, unknown>> };
    expect(json.success).toBe(true);
    expect(Array.isArray(json.data)).toBe(true);
    expect(json.data.length).toBe(1);

    // Verify security: No user object contains passwordHash or password
    for (const user of json.data) {
      expect(user).not.toHaveProperty('passwordHash');
      expect(user).not.toHaveProperty('password');
      expect(user).toHaveProperty('isAdmin');
    }
  });

  it('creates an user with valid parameters and independent admin toggle (HTTP 201)', async () => {
    mockCookiesGet.mockReturnValue({ value: 'valid-token' });
    vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
      sub: 'usr-admin-1',
      email: 'admin@ecole.fr',
      role: 'DIRECTOR',
      isAdmin: true,
    });

    const uniqueEmail = `test.cuisinier.${Date.now()}@ecole.fr`;
    const payload = {
      email: uniqueEmail,
      firstName: 'Pierre',
      lastName: 'Gagnaire',
      role: 'COOK',
      isAdmin: true,
    };

    // 1. Email conflict check (no conflict)
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [],
      command: '',
      rowCount: 0,
      oid: 0,
      fields: [],
    });

    // 2. Role exists check
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [{ id: 'COOK', label: 'Cuisinier' }],
      command: '',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

    // 3. Insert user
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [
        {
          id: 'usr-new-cook',
          email: uniqueEmail,
          first_name: 'Pierre',
          last_name: 'Gagnaire',
          role: 'COOK',
          is_admin: true,
          is_active: true,
          last_login_at: null,
          created_at: new Date(),
          role_label: 'Cuisinier',
        },
      ],
      command: '',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

    // 4. Audit log
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [],
      command: '',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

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
    mockCookiesGet.mockReturnValue({ value: 'valid-token' });
    vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
      sub: 'usr-admin-1',
      email: 'admin@ecole.fr',
      role: 'DIRECTOR',
      isAdmin: true,
    });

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

import { describe, it, expect, vi, beforeEach } from 'vitest';
import { GET, PATCH } from '@/app/api/auth/profile/route';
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

describe('API Route /api/auth/profile', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe('GET /api/auth/profile', () => {
    it('returns 401 when no session cookie is present', async () => {
      mockCookiesGet.mockReturnValue(undefined);
      const response = await GET();
      expect(response.status).toBe(401);
    });

    it('returns the user profile when authenticated', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-admin-1',
        email: 'admin@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: true,
      });

      const mockRow = {
        id: 'usr-admin-1',
        email: 'admin@ecole.fr',
        first_name: 'Sophie',
        last_name: 'Martin',
        role: 'DIRECTOR',
        is_admin: true,
        is_active: true,
        last_login_at: null,
        created_at: new Date(),
        role_label: 'Direction',
      };

      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [mockRow],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const response = await GET();
      expect(response.status).toBe(200);

      const json = (await response.json()) as { success: boolean; user: { firstName: string; isAdmin: boolean } };
      expect(json.success).toBe(true);
      expect(json.user.firstName).toBe('Sophie');
      expect(json.user.isAdmin).toBe(true);
    });
  });

  describe('PATCH /api/auth/profile', () => {
    it('rejects modification with 403 Forbidden if user is NOT an admin (isAdmin = false)', async () => {
      mockCookiesGet.mockReturnValue({ value: 'student-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-student-1',
        email: 'student@ecole.fr',
        role: 'STUDENT',
        isAdmin: false,
      });

      const request = new Request('http://localhost:3001/api/auth/profile', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          firstName: 'NewName',
          lastName: 'NewLast',
          email: 'newemail@ecole.fr',
        }),
      });

      const response = await PATCH(request);
      expect(response.status).toBe(403);

      const json = (await response.json()) as { success: boolean; error: string };
      expect(json.success).toBe(false);
      expect(json.error).toContain('Administrateur');
    });

    it('allows a user with isAdmin = true (e.g. cuisinier admin) to update profile information (HTTP 200)', async () => {
      mockCookiesGet.mockReturnValue({ value: 'admin-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-admin-1',
        email: 'admin@ecole.fr',
        role: 'COOK',
        isAdmin: true,
      });
      vi.spyOn(auth, 'createSessionToken').mockResolvedValueOnce('new-session-token');

      // 1. Conflict check query: no conflicting user
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: '',
        rowCount: 0,
        oid: 0,
        fields: [],
      });

      // 2. Query current user row
      const currentRow = {
        id: 'usr-admin-1',
        email: 'admin@ecole.fr',
        first_name: 'Mael',
        last_name: 'Garnier',
        role: 'COOK',
        is_admin: true,
        is_active: true,
        last_login_at: null,
        created_at: new Date(),
        role_label: 'Cuisinier',
      };

      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [currentRow],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      // 3. UPDATE query
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      // 4. Audit log query
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const request = new Request('http://localhost:3001/api/auth/profile', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          firstName: 'Mael',
          lastName: 'Garnier',
          email: 'admin.updated@ecole.fr',
        }),
      });

      const response = await PATCH(request);
      expect(response.status).toBe(200);

      const json = (await response.json()) as { success: boolean; user: { firstName: string; email: string; isAdmin: boolean } };
      expect(json.success).toBe(true);
      expect(json.user.firstName).toBe('Mael');
      expect(json.user.email).toBe('admin.updated@ecole.fr');
      expect(json.user.isAdmin).toBe(true);
    });

    it('rejects update with 409 Conflict if email is taken by another user', async () => {
      mockCookiesGet.mockReturnValue({ value: 'admin-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-admin-1',
        email: 'admin@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: true,
      });

      // Conflict query returns another user with this email
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [{ id: 'usr-other' }],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const request = new Request('http://localhost:3001/api/auth/profile', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          firstName: 'Admin',
          lastName: 'User',
          email: 'taken@ecole.fr',
        }),
      });

      const response = await PATCH(request);
      expect(response.status).toBe(409);
    });
  });
});

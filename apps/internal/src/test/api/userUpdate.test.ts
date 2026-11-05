import { describe, it, expect, vi, beforeEach } from 'vitest';
import { GET, PATCH } from '@/app/api/users/[id]/route';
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

describe('API Route /api/users/[id]', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe('GET', () => {
    it('returns member data by id for authenticated user', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-admin',
        email: 'admin@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: true,
      });

      const mockRow = {
        id: 'usr-target',
        email: 'prof.dubois@ecole.fr',
        first_name: 'Marc',
        last_name: 'Dubois',
        role: 'TEACHER',
        is_admin: false,
        is_active: true,
        last_login_at: null,
        created_at: new Date(),
        role_label: 'Enseignant',
      };

      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [mockRow],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const req = new Request('http://localhost:3001/api/users/usr-target');
      const res = await GET(req, { params: Promise.resolve({ id: 'usr-target' }) });

      expect(res.status).toBe(200);
      const json = (await res.json()) as { success: boolean; data: { email: string; role: string; isAdmin: boolean } };
      expect(json.success).toBe(true);
      expect(json.data.email).toBe('prof.dubois@ecole.fr');
      expect(json.data.isAdmin).toBe(false);
    });

    it('returns 404 when user does not exist', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-admin',
        email: 'admin@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: true,
      });

      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: '',
        rowCount: 0,
        oid: 0,
        fields: [],
      });

      const req = new Request('http://localhost:3001/api/users/non-existent');
      const res = await GET(req, { params: Promise.resolve({ id: 'non-existent' }) });

      expect(res.status).toBe(404);
    });
  });

  describe('PATCH', () => {
    it('blocks non-admin users with 403', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-teacher',
        email: 'prof.dubois@ecole.fr',
        role: 'TEACHER',
        isAdmin: false,
      });

      const req = new Request('http://localhost:3001/api/users/usr-target', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ role: 'DIRECTOR' }),
      });

      const res = await PATCH(req, { params: Promise.resolve({ id: 'usr-target' }) });
      expect(res.status).toBe(403);
    });

    it('updates member details (role, isAdmin toggle, names, email, password)', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-admin',
        email: 'admin@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: true,
      });

      const existingRow = {
        id: 'usr-target',
        email: 'prof.dubois@ecole.fr',
        first_name: 'Marc',
        last_name: 'Dubois',
        role: 'TEACHER',
        is_admin: false,
        is_active: true,
        last_login_at: null,
        created_at: new Date(),
        role_label: 'Enseignant',
      };

      // 1. Fetch current user row
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [existingRow],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      // 2. Email conflict check (no conflict)
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: '',
        rowCount: 0,
        oid: 0,
        fields: [],
      });

      // 3. Role exists check
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [{ id: 'COOK', label: 'Cuisinier' }],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      // 4. Update query
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      // 5. Select updated user row
      const updatedRow = {
        ...existingRow,
        email: 'marc.cuisinier@ecole.fr',
        role: 'COOK',
        is_admin: true,
        role_label: 'Cuisinier',
      };
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [updatedRow],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      // 6. Audit log insert
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const req = new Request('http://localhost:3001/api/users/usr-target', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          email: 'marc.cuisinier@ecole.fr',
          role: 'COOK',
          isAdmin: true,
          password: 'newSecretPassword123',
        }),
      });

      const res = await PATCH(req, { params: Promise.resolve({ id: 'usr-target' }) });
      expect(res.status).toBe(200);

      const json = (await res.json()) as { success: boolean; data: { email: string; role: string; isAdmin: boolean; roleLabel: string } };
      expect(json.success).toBe(true);
      expect(json.data.email).toBe('marc.cuisinier@ecole.fr');
      expect(json.data.role).toBe('COOK');
      expect(json.data.isAdmin).toBe(true);
      expect(json.data.roleLabel).toBe('Cuisinier');
    });
  });
});

import { describe, it, expect, vi, beforeEach } from 'vitest';
import { GET, PATCH } from '@/app/api/settings/establishment/route';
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

describe('API Route /api/settings/establishment', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe('GET', () => {
    it('returns 401 if unauthenticated', async () => {
      mockCookiesGet.mockReturnValue(undefined);
      const res = await GET();
      expect(res.status).toBe(401);
    });

    it('returns 403 if authenticated user is not an administrator', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-teacher',
        email: 'prof@ecole.fr',
        role: 'TEACHER',
        isAdmin: false,
      });

      const res = await GET();
      expect(res.status).toBe(403);
    });

    it('returns the establishment name when authenticated as administrator', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-admin',
        email: 'admin@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: true,
      });

      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [{ value: 'Lycée International' }],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const res = await GET();
      expect(res.status).toBe(200);

      const json = (await res.json()) as { success: boolean; settings: { name: string } };
      expect(json.success).toBe(true);
      expect(json.settings.name).toBe('Lycée International');
    });
  });

  describe('PATCH', () => {
    it('returns 403 if user is not an administrator', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-1',
        email: 'user@ecole.fr',
        role: 'TEACHER',
        isAdmin: false,
      });

      const req = new Request('http://localhost:3001/api/settings/establishment', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name: 'Nouveau Nom' }),
      });

      const res = await PATCH(req);
      expect(res.status).toBe(403);
    });

    it('reconciles admin privileges from database when token has isAdmin: false but user is admin in DB', async () => {
      mockCookiesGet.mockReturnValue({ value: 'stale-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-admin-stale',
        email: 'directrice@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: false, // Token stale
      });

      // 1. Reconciliation query to PostgreSQL confirms user is admin
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [{ is_admin: true, role: 'DIRECTOR', is_active: true }],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      // 2. Update setting query
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      // 3. Audit log query
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const req = new Request('http://localhost:3001/api/settings/establishment', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name: 'Campus Reconciled 2026' }),
      });

      const res = await PATCH(req);
      expect(res.status).toBe(200);

      const json = (await res.json()) as { success: boolean; settings: { name: string } };
      expect(json.success).toBe(true);
      expect(json.settings.name).toBe('Campus Reconciled 2026');
    });

    it('updates establishment name and writes audit log when admin', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-admin',
        email: 'admin@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: true,
      });

      // Update setting query
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      // Audit log query
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const req = new Request('http://localhost:3001/api/settings/establishment', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name: 'Campus Excellence 2026' }),
      });

      const res = await PATCH(req);
      expect(res.status).toBe(200);

      const json = (await res.json()) as { success: boolean; settings: { name: string } };
      expect(json.success).toBe(true);
      expect(json.settings.name).toBe('Campus Excellence 2026');
    });

    it('returns 400 when name is too short', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-admin',
        email: 'admin@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: true,
      });

      const req = new Request('http://localhost:3001/api/settings/establishment', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name: 'A' }),
      });

      const res = await PATCH(req);
      expect(res.status).toBe(400);
    });
  });
});

import { describe, it, expect, vi, beforeEach } from 'vitest';
import { GET, PATCH } from '@/app/api/students/[id]/route';
import * as db from '@/utils/db';
import * as serverAuth from '@/utils/serverAuth';

const mockClient = {
  query: vi.fn(),
  release: vi.fn(),
};

vi.mock('@/utils/db', () => ({
  query: vi.fn(),
  getDbPool: vi.fn(() => ({
    connect: vi.fn(() => Promise.resolve(mockClient)),
  })),
}));

vi.mock('@/utils/serverAuth', () => ({
  verifyAuthSession: vi.fn(),
  verifyAdminAccess: vi.fn(),
  attachRefreshedToken: vi.fn((res) => res),
}));

describe('/api/students/[id] API route', () => {
  const studentId = '11111111-1111-4111-a111-111111111111';
  const guardianId = '22222222-2222-4222-a222-222222222222';

  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe('GET /api/students/[id]', () => {
    it('returns 401 if unauthenticated', async () => {
      vi.mocked(serverAuth.verifyAuthSession).mockResolvedValue({
        isAuthenticated: false,
        error: 'Non authentifié',
        status: 401,
      });

      const response = await GET(new Request('http://localhost'), {
        params: Promise.resolve({ id: studentId }),
      });

      expect(response.status).toBe(401);
    });

    it('returns 404 if student not found', async () => {
      vi.mocked(serverAuth.verifyAuthSession).mockResolvedValue({
        isAuthenticated: true,
      });

      vi.mocked(db.query).mockResolvedValue({
        rows: [],
        command: 'SELECT',
        rowCount: 0,
        oid: 0,
        fields: [],
      });

      const response = await GET(new Request('http://localhost'), {
        params: Promise.resolve({ id: studentId }),
      });

      expect(response.status).toBe(404);
    });

    it('returns student DTO if found', async () => {
      vi.mocked(serverAuth.verifyAuthSession).mockResolvedValue({
        isAuthenticated: true,
      });

      vi.mocked(db.query).mockResolvedValue({
        rows: [
          {
            id: studentId,
            first_name: 'Lucas',
            last_name: 'Martin',
            birth_date: '2015-04-12',
            created_at: new Date('2026-01-01T00:00:00Z'),
            guardians_json: [],
          },
        ],
        command: 'SELECT',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const response = await GET(new Request('http://localhost'), {
        params: Promise.resolve({ id: studentId }),
      });

      expect(response.status).toBe(200);
      const json = await response.json();
      expect(json.success).toBe(true);
      expect(json.student.firstName).toBe('Lucas');
    });
  });

  describe('PATCH /api/students/[id]', () => {
    it('returns 403 if unauthorized/not admin', async () => {
      vi.mocked(serverAuth.verifyAdminAccess).mockResolvedValue({
        isAuthorized: false,
        isAdmin: false,
        error: 'Accès refusé : privilèges administrateur requis.',
        status: 403,
      });

      const req = new Request(`http://localhost/api/students/${studentId}`, {
        method: 'PATCH',
        body: JSON.stringify({ firstName: 'Nouveau' }),
      });

      const response = await PATCH(req, {
        params: Promise.resolve({ id: studentId }),
      });

      expect(response.status).toBe(403);
    });

    it('returns 400 for future birth date', async () => {
      vi.mocked(serverAuth.verifyAdminAccess).mockResolvedValue({
        isAuthorized: true,
        isAdmin: true,
      });

      const req = new Request(`http://localhost/api/students/${studentId}`, {
        method: 'PATCH',
        body: JSON.stringify({ birthDate: '2099-01-01' }),
      });

      const response = await PATCH(req, {
        params: Promise.resolve({ id: studentId }),
      });

      expect(response.status).toBe(400);
      const json = await response.json();
      expect(json.error).toContain('futur');
    });

    it('updates student identity and guardians successfully in transaction', async () => {
      vi.mocked(serverAuth.verifyAdminAccess).mockResolvedValue({
        isAuthorized: true,
        isAdmin: true,
      });

      // Existing check
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [{ id: studentId }],
        command: 'SELECT',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      // Transaction client
      mockClient.query
        .mockResolvedValueOnce({ command: 'BEGIN' })
        .mockResolvedValueOnce({ command: 'UPDATE' })
        .mockResolvedValueOnce({ command: 'DELETE' })
        .mockResolvedValueOnce({ command: 'INSERT' })
        .mockResolvedValueOnce({ command: 'COMMIT' })
        .mockResolvedValueOnce({
          rows: [
            {
              id: studentId,
              first_name: 'Arthur',
              last_name: 'Rimbaud',
              birth_date: '2015-10-20',
              created_at: new Date('2026-01-01T00:00:00Z'),
              guardians_json: [
                {
                  guardian_id: guardianId,
                  first_name: 'Vitalie',
                  last_name: 'Rimbaud',
                  email: 'vitalie@example.fr',
                  relationship: 'MERE',
                  relationship_custom: null,
                  is_primary: true,
                  created_at: new Date('2026-01-01T00:00:00Z'),
                },
              ],
            },
          ],
          command: 'SELECT',
          rowCount: 1,
          oid: 0,
          fields: [],
        });

      const req = new Request(`http://localhost/api/students/${studentId}`, {
        method: 'PATCH',
        body: JSON.stringify({
          firstName: 'Arthur',
          lastName: 'Rimbaud',
          birthDate: '2015-10-20',
          guardians: [
            {
              guardianId,
              relationship: 'MERE',
            },
          ],
        }),
      });

      const response = await PATCH(req, {
        params: Promise.resolve({ id: studentId }),
      });

      expect(response.status).toBe(200);
      const json = await response.json();
      expect(json.success).toBe(true);
      expect(json.student.fullName).toBe('Arthur Rimbaud');
      expect(json.student.guardians[0].relationship).toBe('MERE');
    });
  });
});

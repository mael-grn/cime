import { describe, it, expect, vi, beforeEach } from 'vitest';
import { GET, POST } from '@/app/api/guardians/route';
import * as db from '@/utils/db';
import * as serverAuth from '@/utils/serverAuth';

vi.mock('@/utils/db', () => ({
  query: vi.fn(),
  pool: { connect: vi.fn() },
}));

vi.mock('@/utils/serverAuth', () => ({
  verifyAuthSession: vi.fn(),
}));

describe('/api/guardians API route', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe('GET /api/guardians', () => {
    it('returns 401 if unauthenticated', async () => {
      vi.mocked(serverAuth.verifyAuthSession).mockResolvedValue({
        isAuthenticated: false,
        error: 'Non authentifié',
        status: 401,
      });

      const response = await GET();
      expect(response.status).toBe(401);
      const json = await response.json();
      expect(json.success).toBe(false);
    });

    it('returns list of guardians for authenticated user', async () => {
      vi.mocked(serverAuth.verifyAuthSession).mockResolvedValue({
        isAuthenticated: true,
      });

      vi.mocked(db.query).mockResolvedValue({
        rows: [
          {
            id: 'g-1',
            first_name: 'Alice',
            last_name: 'Dupont',
            email: 'alice@example.com',
            phone: '0600000000',
            created_at: new Date('2026-01-01T00:00:00Z'),
          },
        ],
        command: 'SELECT',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const response = await GET();
      expect(response.status).toBe(200);
      const json = await response.json();
      expect(json.success).toBe(true);
      expect(json.guardians).toHaveLength(1);
      expect(json.guardians[0].fullName).toBe('Alice Dupont');
    });
  });

  describe('POST /api/guardians', () => {
    it('validates input payload and rejects empty fields', async () => {
      vi.mocked(serverAuth.verifyAuthSession).mockResolvedValue({
        isAuthenticated: true,
      });

      const request = new Request('http://localhost/api/guardians', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ firstName: '', lastName: '', email: 'not-an-email' }),
      });

      const response = await POST(request);
      expect(response.status).toBe(400);
      const json = await response.json();
      expect(json.success).toBe(false);
    });

    it('creates guardian successfully when payload is valid', async () => {
      vi.mocked(serverAuth.verifyAuthSession).mockResolvedValue({
        isAuthenticated: true,
      });

      // Email non existant
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [],
        command: 'SELECT',
        rowCount: 0,
        oid: 0,
        fields: [],
      });

      // Insertion
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [
          {
            id: 'g-new-1',
            first_name: 'David',
            last_name: 'Bernard',
            email: 'david.b@example.com',
            phone: '0612345678',
            created_at: new Date('2026-02-01T00:00:00Z'),
          },
        ],
        command: 'INSERT',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const request = new Request('http://localhost/api/guardians', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          firstName: 'David',
          lastName: 'Bernard',
          email: 'david.b@example.com',
          phone: '0612345678',
        }),
      });

      const response = await POST(request);
      expect(response.status).toBe(201);
      const json = await response.json();
      expect(json.success).toBe(true);
      expect(json.guardian.fullName).toBe('David Bernard');
    });
  });
});

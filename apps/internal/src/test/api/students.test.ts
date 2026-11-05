import { describe, it, expect, vi, beforeEach } from 'vitest';
import { GET, POST } from '@/app/api/students/route';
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
}));

describe('/api/students API route', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe('GET /api/students', () => {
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

    it('returns list of students for authenticated user', async () => {
      vi.mocked(serverAuth.verifyAuthSession).mockResolvedValue({
        isAuthenticated: true,
      });

      vi.mocked(db.query).mockResolvedValue({
        rows: [
          {
            id: 's-1',
            first_name: 'Lucas',
            last_name: 'Martin',
            birth_date: '2014-05-15',
            created_at: new Date('2026-01-01T00:00:00Z'),
            guardians_json: [],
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
      expect(json.students).toHaveLength(1);
      expect(json.students[0].fullName).toBe('Lucas Martin');
    });
  });

  describe('POST /api/students', () => {
    it('validates student input and rejects invalid birth dates', async () => {
      vi.mocked(serverAuth.verifyAuthSession).mockResolvedValue({
        isAuthenticated: true,
      });

      const request = new Request('http://localhost/api/students', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          firstName: 'Lucas',
          lastName: 'Martin',
          birthDate: 'invalid-date',
          guardians: [{ guardianId: '550e8400-e29b-41d4-a716-446655440000', relationship: 'PERE' }],
        }),
      });

      const response = await POST(request);
      expect(response.status).toBe(400);
    });

    it('creates student with transaction and links guardians', async () => {
      vi.mocked(serverAuth.verifyAuthSession).mockResolvedValue({
        isAuthenticated: true,
      });

      // client.query calls:
      // 1. BEGIN
      // 2. INSERT INTO students ... RETURNING id
      // 3. INSERT INTO student_guardians ...
      // 4. COMMIT
      mockClient.query
        .mockResolvedValueOnce({}) // BEGIN
        .mockResolvedValueOnce({ rows: [{ id: '550e8400-e29b-41d4-a716-446655440001' }] }) // INSERT student
        .mockResolvedValueOnce({}) // INSERT student_guardians
        .mockResolvedValueOnce({}); // COMMIT

      // Fetch query
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [
          {
            id: '550e8400-e29b-41d4-a716-446655440001',
            first_name: 'Lucas',
            last_name: 'Martin',
            birth_date: '2014-05-15',
            created_at: new Date('2026-02-01T00:00:00Z'),
            guardians_json: [
              {
                guardian_id: '550e8400-e29b-41d4-a716-446655440000',
                first_name: 'David',
                last_name: 'Martin',
                email: 'david@example.com',
                phone: null,
                relationship: 'PERE',
                relationship_custom: null,
                is_primary: true,
                created_at: '2026-01-01T00:00:00Z',
              },
            ],
          },
        ],
        command: 'SELECT',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const request = new Request('http://localhost/api/students', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          firstName: 'Lucas',
          lastName: 'Martin',
          birthDate: '2014-05-15',
          guardians: [{ guardianId: '550e8400-e29b-41d4-a716-446655440000', relationship: 'PERE' }],
        }),
      });

      const response = await POST(request);
      expect(response.status).toBe(201);
      const json = await response.json();
      expect(json.success).toBe(true);
      expect(json.student.fullName).toBe('Lucas Martin');
      expect(mockClient.release).toHaveBeenCalled();
    });
  });
});

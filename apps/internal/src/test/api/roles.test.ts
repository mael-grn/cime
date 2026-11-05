import { describe, it, expect, vi, beforeEach } from 'vitest';
import { GET } from '@/app/api/roles/route';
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

describe('API Route /api/roles', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('returns 401 when unauthenticated', async () => {
    mockCookiesGet.mockReturnValue(undefined);
    const res = await GET();
    expect(res.status).toBe(401);
  });

  it('returns the list of school roles when authenticated', async () => {
    mockCookiesGet.mockReturnValue({ value: 'valid-token' });
    vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
      sub: 'usr-1',
      email: 'user@ecole.fr',
      role: 'TEACHER',
      isAdmin: false,
    });

    const mockRoles = [
      { id: 'DIRECTOR', label: 'Direction', description: 'Direction' },
      { id: 'TEACHER', label: 'Enseignant', description: 'Enseignant' },
      { id: 'COOK', label: 'Cuisinier', description: 'Cuisinier' },
    ];

    vi.mocked(db.query).mockResolvedValueOnce({
      rows: mockRoles,
      command: '',
      rowCount: 3,
      oid: 0,
      fields: [],
    });

    const res = await GET();
    expect(res.status).toBe(200);

    const json = (await res.json()) as { success: boolean; roles: typeof mockRoles };
    expect(json.success).toBe(true);
    expect(json.roles).toHaveLength(3);
    expect(json.roles[0]?.id).toBe('DIRECTOR');
  });
});

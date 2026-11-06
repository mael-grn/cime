import { describe, it, expect, vi, beforeEach } from 'vitest';
import { NextRequest } from 'next/server';
import { GET, PATCH } from '@/app/api/guardians/[id]/route';
import { GuardianServerService } from '@/services/server/GuardianServerService';
import * as serverAuth from '@/utils/serverAuth';
import { Guardian } from '@/models/Guardian';

describe('/api/guardians/[id] API route', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  const mockGuardian = new Guardian(
    'g-123',
    'Sophie',
    'Dubois',
    'sophie.d@example.fr',
    '0612345678'
  );

  it('GET /api/guardians/[id] returns guardian with students', async () => {
    vi.spyOn(serverAuth, 'verifyAuthSession').mockResolvedValue({
      isAuthenticated: true,
      session: {
        sub: 'usr-1',
        email: 'admin@ecole.fr',
        role: 'ADMIN',
        isAdmin: true,
        iat: 1,
        exp: 9999999999,
      },
    });

    vi.spyOn(GuardianServerService, 'getById').mockResolvedValue(mockGuardian);
    vi.spyOn(GuardianServerService, 'getStudentsForGuardian').mockResolvedValue([
      {
        studentId: 's-1',
        firstName: 'Léo',
        lastName: 'Dubois',
        fullName: 'Léo Dubois',
        birthDate: '2018-05-12',
        relationship: 'MERE',
        relationshipCustom: null,
        isPrimary: true,
      },
    ]);

    const req = new NextRequest('http://localhost:3000/api/guardians/g-123');
    const res = await GET(req, { params: Promise.resolve({ id: 'g-123' }) });
    const json = await res.json();

    expect(res.status).toBe(200);
    expect(json.success).toBe(true);
    expect(json.guardian.fullName).toBe('Sophie Dubois');
    expect(json.guardian.students).toHaveLength(1);
  });

  it('PATCH /api/guardians/[id] rejects unauthorized non-admin users', async () => {
    vi.spyOn(serverAuth, 'verifyAdminAccess').mockResolvedValue({
      isAuthorized: false,
      isAdmin: false,
      status: 403,
      error: 'Accès interdit.',
    });

    const req = new NextRequest('http://localhost:3000/api/guardians/g-123', {
      method: 'PATCH',
      body: JSON.stringify({ firstName: 'Nouvelle' }),
    });
    const res = await PATCH(req, { params: Promise.resolve({ id: 'g-123' }) });
    expect(res.status).toBe(403);
  });

  it('PATCH /api/guardians/[id] updates guardian for authorized admin', async () => {
    vi.spyOn(serverAuth, 'verifyAdminAccess').mockResolvedValue({
      isAuthorized: true,
      isAdmin: true,
      session: {
        sub: 'usr-admin',
        email: 'admin@ecole.fr',
        role: 'ADMIN',
        isAdmin: true,
        iat: 1,
        exp: 9999999999,
      },
    });

    vi.spyOn(GuardianServerService, 'getById').mockResolvedValue(mockGuardian);
    vi.spyOn(GuardianServerService, 'existsByEmail').mockResolvedValue(false);
    const updated = new Guardian(
      'g-123',
      'Sophie-Anne',
      'Dubois',
      'sophie.d@example.fr',
      '0612345678'
    );
    vi.spyOn(GuardianServerService, 'update').mockResolvedValue(updated);
    vi.spyOn(GuardianServerService, 'getStudentsForGuardian').mockResolvedValue([]);

    const req = new NextRequest('http://localhost:3000/api/guardians/g-123', {
      method: 'PATCH',
      body: JSON.stringify({ firstName: 'Sophie-Anne' }),
    });
    const res = await PATCH(req, { params: Promise.resolve({ id: 'g-123' }) });
    const json = await res.json();

    expect(res.status).toBe(200);
    expect(json.success).toBe(true);
    expect(json.guardian.firstName).toBe('Sophie-Anne');
  });
});

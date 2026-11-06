import { describe, it, expect, vi, beforeEach } from 'vitest';
import { UserServerService } from '@/services/server/UserServerService';
import { User } from '@/models/User';
import * as db from '@/utils/db';

vi.mock('@/utils/db', () => ({
  query: vi.fn(),
  getDbPool: vi.fn(),
}));

describe('UserServerService', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('findById returns User model instance when found', async () => {
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [
        {
          id: 'usr-1',
          email: 'directrice@ecole.fr',
          first_name: 'Camille',
          last_name: 'Laurent',
          role: 'DIRECTOR',
          droits: true,
          is_active: true,
          created_at: new Date('2026-01-01T00:00:00Z'),
          role_label: 'Direction',
        },
      ],
      command: 'SELECT',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

    const user = await UserServerService.findById('usr-1');
    expect(user).toBeInstanceOf(User);
    expect(user?.email).toBe('directrice@ecole.fr');
    expect(user?.isAdmin).toBe(true);
  });

  it('findAllActive returns only active users as User models', async () => {
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [
        {
          id: 'usr-2',
          email: 'prof@ecole.fr',
          first_name: 'Alain',
          last_name: 'Prost',
          role: 'TEACHER',
          droits: false,
          is_active: true,
          created_at: new Date('2026-01-01T00:00:00Z'),
          role_label: 'Enseignant',
        },
      ],
      command: 'SELECT',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

    const users = await UserServerService.findAllActive();
    expect(users).toHaveLength(1);
    expect(users[0]).toBeInstanceOf(User);
    expect(users[0]?.getFullName()).toBe('Alain Prost');
  });

  it('getRoles returns roles list', async () => {
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [
        { id: 'TEACHER', label: 'Enseignant', description: null },
        { id: 'DIRECTOR', label: 'Direction', description: null },
      ],
      command: 'SELECT',
      rowCount: 2,
      oid: 0,
      fields: [],
    });

    const roles = await UserServerService.getRoles();
    expect(roles).toHaveLength(2);
    expect(roles[0]?.id).toBe('TEACHER');
  });
});

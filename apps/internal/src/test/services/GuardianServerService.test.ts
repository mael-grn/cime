import { describe, it, expect, vi, beforeEach } from 'vitest';
import { GuardianServerService } from '@/services/server/GuardianServerService';
import { Guardian } from '@/models/Guardian';
import * as db from '@/utils/db';

vi.mock('@/utils/db', () => ({
  query: vi.fn(),
  getDbPool: vi.fn(),
}));

describe('GuardianServerService', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('getAll returns all guardians as Guardian models', async () => {
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [
        {
          id: 'g-1',
          first_name: 'Marie',
          last_name: 'Curie',
          email: 'marie.curie@example.com',
          phone: '0601020304',
          created_at: new Date('2026-01-01T00:00:00Z'),
        },
      ],
      command: 'SELECT',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

    const guardians = await GuardianServerService.getAll();
    expect(guardians).toHaveLength(1);
    expect(guardians[0]).toBeInstanceOf(Guardian);
    expect(guardians[0]?.fullName).toBe('Marie Curie');
  });

  it('existsByEmail returns true when guardian exists', async () => {
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [{ id: 'g-1' }],
      command: 'SELECT',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

    const exists = await GuardianServerService.existsByEmail('marie.curie@example.com');
    expect(exists).toBe(true);
  });
});

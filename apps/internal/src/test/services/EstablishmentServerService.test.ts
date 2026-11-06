import { describe, it, expect, vi, beforeEach } from 'vitest';
import { EstablishmentServerService } from '@/services/server/EstablishmentServerService';
import * as db from '@/utils/db';

vi.mock('@/utils/db', () => ({
  query: vi.fn(),
  getDbPool: vi.fn(),
}));

describe('EstablishmentServerService', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('getName returns database value when present', async () => {
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [{ value: 'Campus Bellevue' }],
      command: 'SELECT',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

    const name = await EstablishmentServerService.getName();
    expect(name).toBe('Campus Bellevue');
    expect(db.query).toHaveBeenCalledWith(
      "SELECT value FROM establishment_settings WHERE key = 'name' LIMIT 1"
    );
  });

  it('updateName executes query and returns the new name', async () => {
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [],
      command: 'INSERT',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

    const updated = await EstablishmentServerService.updateName('Nouveau Nom');
    expect(updated).toBe('Nouveau Nom');
    expect(db.query).toHaveBeenCalledWith(
      expect.stringContaining('INSERT INTO establishment_settings'),
      ['Nouveau Nom']
    );
  });
});

import { describe, it, expect, vi, beforeEach } from 'vitest';
import { StudentServerService } from '@/services/server/StudentServerService';
import { Student } from '@/models/Student';
import * as db from '@/utils/db';

vi.mock('@/utils/db', () => ({
  query: vi.fn(),
  getDbPool: vi.fn(),
}));

describe('StudentServerService', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('getAll returns all students with guardians as Student models', async () => {
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [
        {
          id: 's-1',
          first_name: 'Arthur',
          last_name: 'Rimbaud',
          birth_date: '2015-10-20',
          created_at: new Date('2026-01-01T00:00:00Z'),
          guardians_json: [],
        },
      ],
      command: 'SELECT',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

    const students = await StudentServerService.getAll();
    expect(students).toHaveLength(1);
    expect(students[0]).toBeInstanceOf(Student);
    expect(students[0]?.fullName).toBe('Arthur Rimbaud');
  });

  it('exists checks student existence by id', async () => {
    vi.mocked(db.query).mockResolvedValueOnce({
      rows: [{ id: 's-1' }],
      command: 'SELECT',
      rowCount: 1,
      oid: 0,
      fields: [],
    });

    const exists = await StudentServerService.exists('s-1');
    expect(exists).toBe(true);
  });
});

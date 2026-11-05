import { describe, it, expect, vi, beforeEach } from 'vitest';
import { StudentService } from '@/services/StudentService';

describe('StudentService', () => {
  let service: StudentService;

  beforeEach(() => {
    service = new StudentService();
    vi.restoreAllMocks();
  });

  it('fetches students and returns Student instances', async () => {
    const mockStudents = [
      {
        id: 's-1',
        firstName: 'Lucas',
        lastName: 'Moreau',
        birthDate: '2014-06-12',
        age: 11,
        formattedBirthDate: '12 juin 2014',
        guardians: [],
        createdAt: '2026-01-01T00:00:00.000Z',
        fullName: 'Lucas Moreau',
        initials: 'LM',
      },
    ];

    global.fetch = vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({ success: true, students: mockStudents }),
    });

    const result = await service.getStudents();

    expect(global.fetch).toHaveBeenCalledWith('/api/students', expect.objectContaining({ method: 'GET' }));
    expect(result).toHaveLength(1);
    expect(result[0]?.fullName).toBe('Lucas Moreau');
    expect(result[0]?.initials).toBe('LM');
  });

  it('creates student successfully', async () => {
    const mockCreated = {
      id: 's-created-1',
      firstName: 'Chloé',
      lastName: 'Lefebvre',
      birthDate: '2015-08-20',
      age: 10,
      formattedBirthDate: '20 août 2015',
      guardians: [],
      createdAt: '2026-02-01T00:00:00.000Z',
      fullName: 'Chloé Lefebvre',
      initials: 'CL',
    };

    global.fetch = vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({ success: true, student: mockCreated }),
    });

    const result = await service.createStudent({
      firstName: 'Chloé',
      lastName: 'Lefebvre',
      birthDate: '2015-08-20',
      guardians: [{ guardianId: 'g-1', relationship: 'MERE' }],
    });

    expect(global.fetch).toHaveBeenCalledWith('/api/students', expect.objectContaining({ method: 'POST' }));
    expect(result.id).toBe('s-created-1');
    expect(result.fullName).toBe('Chloé Lefebvre');
  });

  it('throws error when creation fails', async () => {
    global.fetch = vi.fn().mockResolvedValue({
      ok: false,
      json: async () => ({ success: false, error: 'Champs invalides' }),
    });

    await expect(
      service.createStudent({
        firstName: '',
        lastName: '',
        birthDate: '',
        guardians: [],
      })
    ).rejects.toThrow('Champs invalides');
  });
});

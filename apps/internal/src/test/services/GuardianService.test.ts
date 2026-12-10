import { describe, it, expect, vi, beforeEach } from 'vitest';
import { GuardianService } from '@/services/GuardianService';

describe('GuardianService', () => {
  let service: GuardianService;

  beforeEach(() => {
    service = new GuardianService();
    vi.restoreAllMocks();
  });

  it('fetches guardians and returns Guardian instances', async () => {
    const mockGuardians = [
      {
        id: 'g-1',
        firstName: 'Sophie',
        lastName: 'Martin',
        email: 'sophie.martin@example.com',
        phone: '0612345678',
        createdAt: '2026-01-01T00:00:00.000Z',
        fullName: 'Sophie Martin',
        initials: 'SM',
      },
    ];

    global.fetch = vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({ success: true, guardians: mockGuardians }),
    });

    const result = await service.getGuardians();

    expect(global.fetch).toHaveBeenCalledWith('/api/guardians', expect.objectContaining({ method: 'GET' }));
    expect(result).toHaveLength(1);
    expect(result[0]?.fullName).toBe('Sophie Martin');
    expect(result[0]?.initials).toBe('SM');
  });

  it('creates guardian successfully', async () => {
    const mockCreated = {
      id: 'g-created-1',
      firstName: 'David',
      lastName: 'Dupont',
      email: 'david.dupont@example.com',
      createdAt: '2026-02-01T00:00:00.000Z',
      fullName: 'David Dupont',
      initials: 'DD',
    };

    global.fetch = vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({ success: true, guardian: mockCreated }),
    });

    const result = await service.createGuardian({
      firstName: 'David',
      lastName: 'Dupont',
      email: 'david.dupont@example.com',
    });

    expect(global.fetch).toHaveBeenCalledWith('/api/guardians', expect.objectContaining({ method: 'POST' }));
    expect(result.id).toBe('g-created-1');
    expect(result.fullName).toBe('David Dupont');
  });

  it('throws error when API fails', async () => {
    global.fetch = vi.fn().mockResolvedValue({
      ok: false,
      json: async () => ({ success: false, error: 'Email déjà utilisé' }),
    });

    await expect(
      service.createGuardian({
        firstName: 'A',
        lastName: 'B',
        email: 'exist@test.fr',
      })
    ).rejects.toThrow('Email déjà utilisé');
  });
});

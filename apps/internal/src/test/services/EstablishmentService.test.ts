import { describe, it, expect, vi, beforeEach } from 'vitest';
import { EstablishmentService } from '@/services/EstablishmentService';

describe('EstablishmentService', () => {
  let service: EstablishmentService;

  beforeEach(() => {
    vi.clearAllMocks();
    service = new EstablishmentService('http://localhost:3001');
  });

  it('fetches establishment settings successfully', async () => {
    const mockResponse = {
      success: true,
      settings: { name: 'Campus Métiers' },
    };

    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue({
        ok: true,
        json: async () => mockResponse,
      })
    );

    const result = await service.getSettings();
    expect(result.name).toBe('Campus Métiers');
    expect(fetch).toHaveBeenCalledWith(
      'http://localhost:3001/api/settings/establishment',
      expect.objectContaining({ method: 'GET' })
    );
  });

  it('updates establishment settings successfully', async () => {
    const mockResponse = {
      success: true,
      settings: { name: 'Nouveau Campus' },
    };

    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue({
        ok: true,
        json: async () => mockResponse,
      })
    );

    const result = await service.updateSettings({ name: 'Nouveau Campus' });
    expect(result.name).toBe('Nouveau Campus');
    expect(fetch).toHaveBeenCalledWith(
      'http://localhost:3001/api/settings/establishment',
      expect.objectContaining({
        method: 'PATCH',
        body: JSON.stringify({ name: 'Nouveau Campus' }),
      })
    );
  });

  it('throws an error if update response fails', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue({
        ok: false,
        json: async () => ({ success: false, error: 'Accès refusé' }),
      })
    );

    await expect(service.updateSettings({ name: 'Test' })).rejects.toThrow('Accès refusé');
  });
});

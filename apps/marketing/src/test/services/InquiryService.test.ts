import { describe, it, expect, vi, beforeEach } from 'vitest';
import { InquiryService } from '@/services/InquiryService';
import { Inquiry } from '@/models/Inquiry';

describe('InquiryService', () => {
  let service: InquiryService;

  beforeEach(() => {
    vi.restoreAllMocks();
    service = new InquiryService('http://localhost:3000');
  });

  it('submits an inquiry and returns an Inquiry model instance on success', async () => {
    const mockDTO = {
      id: 'uuid-1',
      fullName: 'Emma Watson',
      email: 'emma@cinema.com',
      phone: '+33612345678',
      program: 'Informatique & IA',
      message: 'Je souhaite m’inscrire au programme IA.',
      status: 'PENDING' as const,
      createdAt: new Date().toISOString(),
    };

    global.fetch = vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({
        success: true,
        data: mockDTO,
      }),
    });

    const result = await service.submitInquiry({
      fullName: 'Emma Watson',
      email: 'emma@cinema.com',
      phone: '+33612345678',
      program: 'Informatique & IA',
      message: 'Je souhaite m’inscrire au programme IA.',
    });

    expect(result).toBeInstanceOf(Inquiry);
    expect(result.id).toBe('uuid-1');
    expect(result.fullName).toBe('Emma Watson');
    expect(global.fetch).toHaveBeenCalledWith(
      'http://localhost:3000/api/inquiries',
      expect.objectContaining({
        method: 'POST',
      })
    );
  });

  it('throws an error when API returns a failure response', async () => {
    global.fetch = vi.fn().mockResolvedValue({
      ok: false,
      json: async () => ({
        success: false,
        error: 'Email déjà enregistré',
      }),
    });

    await expect(
      service.submitInquiry({
        fullName: 'Test User',
        email: 'invalid@test.fr',
        program: 'Informatique & IA',
        message: 'Message de test',
      })
    ).rejects.toThrow('Email déjà enregistré');
  });

  it('fetches inquiries and returns an array of Inquiry instances', async () => {
    const mockDTOs = [
      {
        id: 'uuid-1',
        fullName: 'Test One',
        email: 'one@test.fr',
        program: 'Informatique & IA',
        message: 'Premier message',
        status: 'PENDING' as const,
        createdAt: new Date().toISOString(),
      },
    ];

    global.fetch = vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({
        success: true,
        data: mockDTOs,
      }),
    });

    const list = await service.getInquiries();
    expect(list).toHaveLength(1);
    expect(list[0]).toBeInstanceOf(Inquiry);
    expect(list[0]?.fullName).toBe('Test One');
  });
});

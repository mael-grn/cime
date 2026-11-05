import { describe, it, expect, vi, beforeEach } from 'vitest';
import { UserService } from '@/services/UserService';
import { User } from '@/models/User';

describe('UserService', () => {
  let service: UserService;

  beforeEach(() => {
    vi.restoreAllMocks();
    service = new UserService('http://localhost:3001');
  });

  it('fetches users and returns an array of User model instances', async () => {
    const mockDTOs = [
      {
        id: 'usr-1',
        email: 'prof@ecole.fr',
        firstName: 'Paul',
        lastName: 'Roux',
        role: 'TEACHER',
        isAdmin: false,
        isActive: true,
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

    const users = await service.getUsers();
    expect(users).toHaveLength(1);
    expect(users[0]).toBeInstanceOf(User);
    expect(users[0]?.getFullName()).toBe('Paul Roux');
    expect(global.fetch).toHaveBeenCalledWith(
      'http://localhost:3001/api/users',
      expect.objectContaining({ method: 'GET' })
    );
  });

  it('creates an user and returns a User instance', async () => {
    const mockDTO = {
      id: 'usr-new',
      email: 'nouveau@ecole.fr',
      firstName: 'Alain',
      lastName: 'Turing',
      role: 'TEACHER',
      isAdmin: false,
      isActive: true,
      createdAt: new Date().toISOString(),
    };

    global.fetch = vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({
        success: true,
        data: mockDTO,
      }),
    });

    const created = await service.createUser({
      email: 'nouveau@ecole.fr',
      firstName: 'Alain',
      lastName: 'Turing',
      role: 'TEACHER',
    });

    expect(created).toBeInstanceOf(User);
    expect(created.email).toBe('nouveau@ecole.fr');
    expect(created.role).toBe('TEACHER');
  });

  it('throws when the API returns an error', async () => {
    global.fetch = vi.fn().mockResolvedValue({
      ok: false,
      json: async () => ({
        success: false,
        error: 'Utilisateur déjà existant',
      }),
    });

    await expect(
      service.createUser({
        email: 'exist@ecole.fr',
        firstName: 'Test',
        lastName: 'User',
        role: 'STUDENT',
      })
    ).rejects.toThrow('Utilisateur déjà existant');
  });
});

import { describe, it, expect, vi, beforeEach } from 'vitest';
import { verifyAdminAccess, verifyAuthSession, attachRefreshedToken } from '@/utils/serverAuth';
import * as db from '@/utils/db';
import * as auth from '@/utils/auth';
import { NextResponse } from 'next/server';

vi.mock('@/utils/db', () => ({
  query: vi.fn(),
}));

const mockCookiesGet = vi.fn();
vi.mock('next/headers', () => ({
  cookies: async () => ({
    get: mockCookiesGet,
  }),
}));

describe('serverAuth Utility', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe('verifyAdminAccess', () => {
    it('returns 401 when session cookie is missing', async () => {
      mockCookiesGet.mockReturnValue(undefined);

      const result = await verifyAdminAccess();
      expect(result.isAuthorized).toBe(false);
      expect(result.status).toBe(401);
      expect(result.error).toBe('Non authentifié.');
    });

    it('returns 401 when token verification fails', async () => {
      mockCookiesGet.mockReturnValue({ value: 'invalid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce(null);

      const result = await verifyAdminAccess();
      expect(result.isAuthorized).toBe(false);
      expect(result.status).toBe(401);
      expect(result.error).toBe('Session invalide ou expirée.');
    });

    it('authorizes immediately when session token already indicates isAdmin = true', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-admin-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-admin-1',
        email: 'directeur@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: true,
      });

      const result = await verifyAdminAccess();
      expect(result.isAuthorized).toBe(true);
      expect(result.isAdmin).toBe(true);
      expect(result.session?.sub).toBe('usr-admin-1');
      expect(result.refreshedToken).toBeUndefined();
    });

    it('reconciles with PostgreSQL and authorizes when token has isAdmin = false but DB has is_admin = true', async () => {
      mockCookiesGet.mockReturnValue({ value: 'stale-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-promoted-director',
        email: 'directrice@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: false, // Token stale ou émis avant migration
      });

      // Simulation de la réponse PostgreSQL
      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [
          {
            is_admin: true,
            role: 'DIRECTOR',
            is_active: true,
          },
        ],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      vi.spyOn(auth, 'createSessionToken').mockResolvedValueOnce('new-refreshed-jwt-token');

      const result = await verifyAdminAccess();
      expect(result.isAuthorized).toBe(true);
      expect(result.isAdmin).toBe(true);
      expect(result.session?.isAdmin).toBe(true);
      expect(result.refreshedToken).toBe('new-refreshed-jwt-token');
    });

    it('returns 403 when token has isAdmin = false and PostgreSQL confirms user is NOT an admin', async () => {
      mockCookiesGet.mockReturnValue({ value: 'teacher-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-teacher',
        email: 'prof@ecole.fr',
        role: 'TEACHER',
        isAdmin: false,
      });

      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [
          {
            is_admin: false,
            role: 'TEACHER',
            is_active: true,
          },
        ],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const result = await verifyAdminAccess();
      expect(result.isAuthorized).toBe(false);
      expect(result.status).toBe(403);
      expect(result.error).toBe('Accès refusé : privilèges administrateur requis.');
    });

    it('returns 403 when token has isAdmin = false and user in DB is inactive', async () => {
      mockCookiesGet.mockReturnValue({ value: 'inactive-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-inactive',
        email: 'inactive@ecole.fr',
        role: 'DIRECTOR',
        isAdmin: false,
      });

      vi.mocked(db.query).mockResolvedValueOnce({
        rows: [
          {
            is_admin: true,
            role: 'DIRECTOR',
            is_active: false, // Inactif !
          },
        ],
        command: '',
        rowCount: 1,
        oid: 0,
        fields: [],
      });

      const result = await verifyAdminAccess();
      expect(result.isAuthorized).toBe(false);
      expect(result.status).toBe(403);
    });
  });

  describe('verifyAuthSession', () => {
    it('returns authenticated when token is valid', async () => {
      mockCookiesGet.mockReturnValue({ value: 'valid-token' });
      vi.spyOn(auth, 'verifySessionToken').mockResolvedValueOnce({
        sub: 'usr-1',
        email: 'user@ecole.fr',
        role: 'TEACHER',
        isAdmin: false,
      });

      const result = await verifyAuthSession();
      expect(result.isAuthenticated).toBe(true);
      expect(result.session?.sub).toBe('usr-1');
    });

    it('returns 401 when token is missing', async () => {
      mockCookiesGet.mockReturnValue(undefined);

      const result = await verifyAuthSession();
      expect(result.isAuthenticated).toBe(false);
      expect(result.status).toBe(401);
    });
  });

  describe('attachRefreshedToken', () => {
    it('sets session cookie when refreshedToken is provided', () => {
      const response = NextResponse.json({ success: true });
      const spySet = vi.spyOn(response.cookies, 'set');

      attachRefreshedToken(response, 'refreshed-token-123');
      expect(spySet).toHaveBeenCalledWith(
        auth.SESSION_COOKIE_NAME,
        'refreshed-token-123',
        auth.SESSION_COOKIE_OPTIONS
      );
    });

    it('does not modify cookies when refreshedToken is undefined', () => {
      const response = NextResponse.json({ success: true });
      const spySet = vi.spyOn(response.cookies, 'set');

      attachRefreshedToken(response, undefined);
      expect(spySet).not.toHaveBeenCalled();
    });
  });
});

import { describe, it, expect, beforeEach, afterEach } from 'vitest';
import { getSchoolName, getSchoolTagline, getInternalAppUrl } from '@/utils/env';

describe('Environment Utilities', () => {
  const originalEnv = process.env;

  beforeEach(() => {
    process.env = { ...originalEnv };
  });

  afterEach(() => {
    process.env = originalEnv;
  });

  it('returns NEXT_PUBLIC_SCHOOL_NAME when defined', () => {
    process.env.NEXT_PUBLIC_SCHOOL_NAME = 'École Test Alpha';
    expect(getSchoolName()).toBe('École Test Alpha');
  });

  it('falls back to SCHOOL_NAME when NEXT_PUBLIC_SCHOOL_NAME is absent', () => {
    delete process.env.NEXT_PUBLIC_SCHOOL_NAME;
    process.env.SCHOOL_NAME = 'École Test Beta';
    expect(getSchoolName()).toBe('École Test Beta');
  });

  it('throws an error if no school name variable is defined (White-label integrity)', () => {
    delete process.env.NEXT_PUBLIC_SCHOOL_NAME;
    delete process.env.SCHOOL_NAME;
    expect(() => getSchoolName()).toThrow('Configuration manquante');
  });

  it('returns custom or default tagline', () => {
    delete process.env.NEXT_PUBLIC_SCHOOL_TAGLINE;
    expect(getSchoolTagline()).toBe("L'excellence au service de votre avenir");

    process.env.NEXT_PUBLIC_SCHOOL_TAGLINE = 'Former les leaders';
    expect(getSchoolTagline()).toBe('Former les leaders');
  });

  it('returns internal app URL', () => {
    process.env.NEXT_PUBLIC_INTERNAL_URL = 'https://intranet.ecole.fr';
    expect(getInternalAppUrl()).toBe('https://intranet.ecole.fr');
  });
});

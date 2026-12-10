import { describe, it, expect, beforeEach, afterEach } from 'vitest';
import { getSchoolName, getMarketingUrl } from '@/utils/env';

describe('Internal App Environment Utilities', () => {
  const originalEnv = process.env;

  beforeEach(() => {
    process.env = { ...originalEnv };
  });

  afterEach(() => {
    process.env = originalEnv;
  });

  it('reads school name dynamically from NEXT_PUBLIC_SCHOOL_NAME', () => {
    process.env.NEXT_PUBLIC_SCHOOL_NAME = 'Institut Supérieur Technologique';
    expect(getSchoolName()).toBe('Institut Supérieur Technologique');
  });

  it('throws when school name is not defined', () => {
    delete process.env.NEXT_PUBLIC_SCHOOL_NAME;
    delete process.env.SCHOOL_NAME;
    expect(() => getSchoolName()).toThrow('Configuration manquante');
  });

  it('returns marketing URL', () => {
    process.env.NEXT_PUBLIC_MARKETING_URL = 'https://www.ecole.fr';
    expect(getMarketingUrl()).toBe('https://www.ecole.fr');
  });
});

import { describe, it, expect } from 'vitest';
import { forme, FORMES, TONS } from '@/utils/formes';

describe('Formes & Tons M3 Expressive', () => {
  it('returns valid SVG path for all known shapes', () => {
    const shapeNames = [
      'cercle',
      'cookie4',
      'cookie7',
      'cookie9',
      'soleil',
      'fleur',
      'trefle',
      'pentagone',
      'triangle',
    ] as const;

    for (const name of shapeNames) {
      const path = forme(name);
      expect(typeof path).toBe('string');
      expect(path.length).toBeGreaterThan(0);
      expect(path.startsWith('M')).toBe(true);
    }
  });

  it('contains color definitions for pastel palette', () => {
    expect(TONS.accent).toBeDefined();
    expect(TONS.accent.fond).toBe('bg-accent');
    expect(TONS.accent.encre).toBe('text-sur-accent');
    expect(TONS.lilas).toBeDefined();
    expect(TONS.ciel).toBeDefined();
    expect(TONS.menthe).toBeDefined();
    expect(TONS.peche).toBeDefined();
    expect(TONS.citron).toBeDefined();
    expect(TONS.rose).toBeDefined();
  });

  it('FORMES object contains the expected keys', () => {
    expect(FORMES.cercle).toBeDefined();
    expect(FORMES.cookie9).toBeDefined();
    expect(FORMES.fleur).toBeDefined();
  });
});

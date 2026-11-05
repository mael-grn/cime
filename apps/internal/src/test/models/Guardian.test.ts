import { describe, it, expect } from 'vitest';
import { Guardian } from '@/models/Guardian';

describe('Guardian Model', () => {
  it('instantiates correctly and computes fullName and initials', () => {
    const guardian = new Guardian(
      'g-1',
      'Claire',
      'Moreau',
      'claire.moreau@example.com',
      '0601020304'
    );

    expect(guardian.id).toBe('g-1');
    expect(guardian.firstName).toBe('Claire');
    expect(guardian.lastName).toBe('Moreau');
    expect(guardian.email).toBe('claire.moreau@example.com');
    expect(guardian.phone).toBe('0601020304');
    expect(guardian.fullName).toBe('Claire Moreau');
    expect(guardian.initials).toBe('CM');
  });

  it('validates email format correctly', () => {
    expect(Guardian.isValidEmail('test@ecole.fr')).toBe(true);
    expect(Guardian.isValidEmail('invalid-email')).toBe(false);
    expect(Guardian.isValidEmail('')).toBe(false);
  });

  it('validates required fields for creation', () => {
    expect(Guardian.validate({ firstName: '', lastName: 'Dupont', email: 'd@e.fr' }).isValid).toBe(false);
    expect(Guardian.validate({ firstName: 'Jean', lastName: '', email: 'd@e.fr' }).isValid).toBe(false);
    expect(Guardian.validate({ firstName: 'Jean', lastName: 'Dupont', email: 'invalid' }).isValid).toBe(false);
    expect(Guardian.validate({ firstName: 'Jean', lastName: 'Dupont', email: 'jean@ecole.fr' }).isValid).toBe(true);
  });

  it('converts to DTO properly', () => {
    const guardian = new Guardian(
      'g-2',
      'David',
      'Petit',
      'david.petit@example.com'
    );
    const dto = guardian.toDTO();

    expect(dto.id).toBe('g-2');
    expect(dto.fullName).toBe('David Petit');
    expect(dto.initials).toBe('DP');
    expect(dto.email).toBe('david.petit@example.com');
  });

  it('instantiates from database row', () => {
    const row = {
      id: 'g-row-1',
      first_name: 'Sophie',
      last_name: 'Bernard',
      email: 'sophie.bernard@example.com',
      phone: '0611223344',
      created_at: new Date('2026-01-10T08:00:00Z'),
    };

    const guardian = Guardian.fromRow(row);
    expect(guardian.id).toBe('g-row-1');
    expect(guardian.fullName).toBe('Sophie Bernard');
    expect(guardian.initials).toBe('SB');
    expect(guardian.phone).toBe('0611223344');
  });
});

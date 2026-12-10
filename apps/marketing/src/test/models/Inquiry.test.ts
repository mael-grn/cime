import { describe, it, expect } from 'vitest';
import { Inquiry } from '@/models/Inquiry';

describe('Inquiry POO Model', () => {
  it('instantiates correctly with valid parameters', () => {
    const inquiry = new Inquiry(
      'uuid-123',
      'Camille Martin',
      'camille@test.fr',
      'Informatique & IA',
      'Je souhaite postuler au bachelor.',
      '+33600000000'
    );

    expect(inquiry.id).toBe('uuid-123');
    expect(inquiry.fullName).toBe('Camille Martin');
    expect(inquiry.email).toBe('camille@test.fr');
    expect(inquiry.program).toBe('Informatique & IA');
    expect(inquiry.phone).toBe('+33600000000');
    expect(inquiry.status).toBe('PENDING');
  });

  it('validates correctly when data is valid', () => {
    const inquiry = new Inquiry(
      'uuid-123',
      'Lucas Bernard',
      'lucas@univ.fr',
      'Cybersécurité',
      'Message de test valide et suffisamment long'
    );

    const validation = inquiry.validate();
    expect(validation.isValid).toBe(true);
    expect(validation.errors).toHaveLength(0);
  });

  it('catches validation errors for invalid email and short message', () => {
    const inquiry = new Inquiry(
      'uuid-123',
      'A',
      'invalid-email',
      '',
      'court'
    );

    const validation = inquiry.validate();
    expect(validation.isValid).toBe(false);
    expect(validation.errors.length).toBeGreaterThanOrEqual(3);
  });

  it('handles state transitions: markAsContacted and archive', () => {
    const inquiry = new Inquiry(
      'uuid-123',
      'Sarah Connor',
      'sarah@test.fr',
      'Cybersécurité',
      'Demande de rendez-vous téléphonique.'
    );

    expect(inquiry.status).toBe('PENDING');
    inquiry.markAsContacted();
    expect(inquiry.status).toBe('CONTACTED');

    inquiry.archive();
    expect(inquiry.status).toBe('ARCHIVED');

    // Trying to contact an archived inquiry throws an error
    expect(() => inquiry.markAsContacted()).toThrow();
  });

  it('exports to safe DTO and reconstitutes from DTO', () => {
    const inquiry = new Inquiry(
      'uuid-999',
      'Thomas Edison',
      'thomas@innov.com',
      'Informatique & IA',
      'Intéressé par le laboratoire de recherche.'
    );

    const dto = inquiry.toDTO();
    expect(dto.id).toBe('uuid-999');
    expect(dto.fullName).toBe('Thomas Edison');
    expect(dto.status).toBe('PENDING');

    const restored = Inquiry.fromDTO(dto);
    expect(restored.id).toBe(inquiry.id);
    expect(restored.fullName).toBe(inquiry.fullName);
    expect(restored.status).toBe(inquiry.status);
  });
});

import { describe, it, expect } from 'vitest';
import { Student } from '@/models/Student';
import { Guardian } from '@/models/Guardian';

describe('Student Model', () => {
  const guardianDTO = new Guardian(
    'g-10',
    'Marc',
    'Lemoine',
    'marc.lemoine@example.com'
  ).toDTO();

  it('instantiates correctly and calculates age and fullName', () => {
    // Supposons une date de naissance il y a environ 10 ans
    const birthDate = '2016-04-15';
    const student = new Student('s-1', 'Théo', 'Lemoine', birthDate, [
      {
        guardian: guardianDTO,
        relationship: 'PERE',
        relationshipLabel: 'Père',
        isPrimary: true,
      },
    ]);

    expect(student.id).toBe('s-1');
    expect(student.fullName).toBe('Théo Lemoine');
    expect(student.initials).toBe('TL');
    expect(student.age).toBeGreaterThanOrEqual(9);
    expect(student.guardians).toHaveLength(1);
    expect(student.guardians[0]?.relationship).toBe('PERE');
  });

  it('validates required fields for student creation', () => {
    expect(
      Student.validate({
        firstName: '',
        lastName: 'Lemoine',
        birthDate: '2016-05-10',
        guardians: [{ guardianId: 'g-1', relationship: 'PERE' }],
      }).isValid
    ).toBe(false);

    expect(
      Student.validate({
        firstName: 'Théo',
        lastName: '',
        birthDate: '2016-05-10',
        guardians: [{ guardianId: 'g-1', relationship: 'PERE' }],
      }).isValid
    ).toBe(false);

    expect(
      Student.validate({
        firstName: 'Théo',
        lastName: 'Lemoine',
        birthDate: '',
        guardians: [{ guardianId: 'g-1', relationship: 'PERE' }],
      }).isValid
    ).toBe(false);

    // Date dans le futur invalide
    const futureDate = new Date();
    futureDate.setFullYear(futureDate.getFullYear() + 2);
    expect(
      Student.validate({
        firstName: 'Théo',
        lastName: 'Lemoine',
        birthDate: futureDate.toISOString().split('T')[0]!,
        guardians: [{ guardianId: 'g-1', relationship: 'PERE' }],
      }).isValid
    ).toBe(false);

    // Aucun responsable invalide
    expect(
      Student.validate({
        firstName: 'Théo',
        lastName: 'Lemoine',
        birthDate: '2016-05-10',
        guardians: [],
      }).isValid
    ).toBe(false);

    // Données valides
    expect(
      Student.validate({
        firstName: 'Théo',
        lastName: 'Lemoine',
        birthDate: '2016-05-10',
        guardians: [{ guardianId: 'g-1', relationship: 'PERE' }],
      }).isValid
    ).toBe(true);
  });

  it('instantiates from database row with aggregated guardians', () => {
    const row = {
      id: 's-db-1',
      first_name: 'Emma',
      last_name: 'Roux',
      birth_date: '2015-09-20',
      created_at: new Date('2026-02-01T10:00:00Z'),
      guardians_json: [
        {
          guardian_id: 'g-1',
          first_name: 'Julie',
          last_name: 'Roux',
          email: 'julie.roux@example.com',
          phone: '0600000000',
          relationship: 'MERE' as const,
          relationship_custom: null,
          is_primary: true,
          created_at: '2026-01-01T00:00:00Z',
        },
      ],
    };

    const student = Student.fromRow(row);
    expect(student.id).toBe('s-db-1');
    expect(student.fullName).toBe('Emma Roux');
    expect(student.guardians).toHaveLength(1);
    expect(student.guardians[0]?.guardian.fullName).toBe('Julie Roux');
    expect(student.guardians[0]?.relationshipLabel).toBe('Mère');
    expect(student.guardians[0]?.isPrimary).toBe(true);
  });
});

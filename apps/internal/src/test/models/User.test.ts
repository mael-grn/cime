import { describe, it, expect } from 'vitest';
import { User } from '@/models/User';

describe('User POO Model', () => {
  it('instantiates correctly and provides full name and independent admin status', () => {
    // Une directrice avec titre administrateur
    const directorAdmin = new User(
      'usr-1',
      'sophie.martin@ecole.fr',
      'Sophie',
      'Martin',
      'DIRECTOR',
      true // isAdmin
    );

    expect(directorAdmin.id).toBe('usr-1');
    expect(directorAdmin.email).toBe('sophie.martin@ecole.fr');
    expect(directorAdmin.getFullName()).toBe('Sophie Martin');
    expect(directorAdmin.role).toBe('DIRECTOR');
    expect(directorAdmin.droits).toBe(true);
    expect(directorAdmin.isAdmin).toBe(true);
    expect(directorAdmin.isActive).toBe(true);
  });

  it('supports any school role with independent admin toggle (e.g. cook with admin rights)', () => {
    // Un cuisinier avec le titre d'administrateur
    const cookAdmin = new User('usr-cook', 'chef@ecole.fr', 'Pierre', 'Gagnaire', 'COOK', true);
    // Un enseignant sans titre d'administrateur
    const teacherStandard = new User('usr-prof', 'prof@ecole.fr', 'Jean', 'Prof', 'TEACHER', false);

    expect(cookAdmin.role).toBe('COOK');
    expect(cookAdmin.isAdmin).toBe(true);
    // Le titre d'administrateur confère la gestion des utilisateurs peu importe son rôle métier
    expect(cookAdmin.hasPermission('MANAGE_USERS')).toBe(true);

    expect(teacherStandard.role).toBe('TEACHER');
    expect(teacherStandard.isAdmin).toBe(false);
    expect(teacherStandard.hasPermission('MANAGE_USERS')).toBe(false);
    expect(teacherStandard.hasPermission('SUBMIT_GRADES')).toBe(true);
  });

  it('evaluates RBAC permissions strictly according to role and admin toggle', () => {
    const adminTeacher = new User('usr-1', 'admin@ecole.fr', 'Ad', 'Min', 'TEACHER', true);
    const standardTeacher = new User('usr-2', 'prof@ecole.fr', 'Jean', 'Prof', 'TEACHER', false);
    const supervisor = new User('usr-3', 'vie-sco@ecole.fr', 'Alice', 'VieSco', 'SUPERVISOR', false);

    // Admin teacher has all permissions thanks to admin toggle
    expect(adminTeacher.hasPermission('MANAGE_USERS')).toBe(true);
    expect(adminTeacher.hasPermission('VIEW_USERS')).toBe(true);

    // Standard teacher has grade and course permissions, but not user management
    expect(standardTeacher.hasPermission('SUBMIT_GRADES')).toBe(true);
    expect(standardTeacher.hasPermission('MANAGE_USERS')).toBe(false);

    // Supervisor can view users but cannot manage courses or submit grades
    expect(supervisor.hasPermission('VIEW_USERS')).toBe(true);
    expect(supervisor.hasPermission('SUBMIT_GRADES')).toBe(false);
  });

  it('denies all permissions when user is deactivated', () => {
    const admin = new User('usr-1', 'admin@ecole.fr', 'Ad', 'Min', 'DIRECTOR', true);
    admin.deactivate();

    expect(admin.isActive).toBe(false);
    expect(admin.hasPermission('MANAGE_USERS')).toBe(false);

    admin.activate();
    expect(admin.isActive).toBe(true);
    expect(admin.hasPermission('MANAGE_USERS')).toBe(true);
  });

  it('records login timestamp', () => {
    const user = new User('usr-1', 'test@ecole.fr', 'Test', 'User', 'STAFF', false);
    expect(user.lastLoginAt).toBeUndefined();

    const loginDate = new Date('2026-09-01T10:00:00Z');
    user.recordLogin(loginDate);
    expect(user.lastLoginAt).toEqual(loginDate);
  });

  it('exports to safe DTO WITHOUT leaking password hash', () => {
    const user = new User(
      'usr-secret',
      'secret@ecole.fr',
      'Agent',
      'Secret',
      'DIRECTOR',
      true, // isAdmin
      true, // isActive
      '$2b$12$SUPER_SECRET_HASH_DO_NOT_EXPOSE'
    );

    const dto = user.toDTO();
    expect(dto.id).toBe('usr-secret');
    expect(dto.email).toBe('secret@ecole.fr');
    expect(dto.role).toBe('DIRECTOR');
    expect(dto.droits).toBe(true);
    expect(dto.isAdmin).toBe(true);
    // Ensure the hash is NOT exposed in the DTO
    expect('passwordHash' in dto).toBe(false);
  });

  it('reconstructs correctly from database row using column droits', () => {
    const user = User.fromRow({
      id: 'usr-row',
      email: 'row@ecole.fr',
      first_name: 'Row',
      last_name: 'Test',
      role: 'TEACHER',
      droits: true,
      is_active: true,
      created_at: new Date(),
    });

    expect(user.droits).toBe(true);
    expect(user.isAdmin).toBe(true);
  });

  it('verifies password hash internally without exposing it', () => {
    const user = new User(
      'usr-pass',
      'auth@ecole.fr',
      'Auth',
      'User',
      'TEACHER',
      false,
      true,
      'hashed_secret_123'
    );

    expect(user.verifyPassword('hashed_secret_123')).toBe(true);
    expect(user.verifyPassword('wrong_hash')).toBe(false);
  });

  it('validates invariants and catches malformed data', () => {
    const invalidUser = new User('usr-bad', 'not-an-email', '', 'A');
    const result = invalidUser.validate();

    expect(result.isValid).toBe(false);
    expect(result.errors.length).toBeGreaterThanOrEqual(2);
  });
});

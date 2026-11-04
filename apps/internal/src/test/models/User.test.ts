import { describe, it, expect } from 'vitest';
import { User } from '@/models/User';

describe('User POO Model', () => {
  it('instantiates correctly and provides full name', () => {
    const user = new User(
      'usr-1',
      'sophie.martin@ecole.fr',
      'Sophie',
      'Martin',
      'ADMIN'
    );

    expect(user.id).toBe('usr-1');
    expect(user.email).toBe('sophie.martin@ecole.fr');
    expect(user.getFullName()).toBe('Sophie Martin');
    expect(user.role).toBe('ADMIN');
    expect(user.isActive).toBe(true);
  });

  it('evaluates RBAC permissions strictly according to role', () => {
    const admin = new User('usr-1', 'admin@ecole.fr', 'Ad', 'Min', 'ADMIN');
    const teacher = new User('usr-2', 'prof@ecole.fr', 'Jean', 'Prof', 'TEACHER');
    const student = new User('usr-3', 'etu@ecole.fr', 'Alice', 'Etu', 'STUDENT');

    // Admin has all permissions
    expect(admin.hasPermission('MANAGE_USERS')).toBe(true);
    expect(admin.hasPermission('SYSTEM_SETTINGS')).toBe(true);

    // Teacher has grade and course permissions, but not user management
    expect(teacher.hasPermission('SUBMIT_GRADES')).toBe(true);
    expect(teacher.hasPermission('MANAGE_USERS')).toBe(false);

    // Student can only view grades
    expect(student.hasPermission('VIEW_GRADES')).toBe(true);
    expect(student.hasPermission('SUBMIT_GRADES')).toBe(false);
  });

  it('denies all permissions when user is deactivated', () => {
    const admin = new User('usr-1', 'admin@ecole.fr', 'Ad', 'Min', 'ADMIN');
    admin.deactivate();

    expect(admin.isActive).toBe(false);
    expect(admin.hasPermission('MANAGE_USERS')).toBe(false);

    admin.activate();
    expect(admin.isActive).toBe(true);
    expect(admin.hasPermission('MANAGE_USERS')).toBe(true);
  });

  it('records login timestamp', () => {
    const user = new User('usr-1', 'test@ecole.fr', 'Test', 'User', 'STUDENT');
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
      'ADMIN',
      true,
      '$2b$12$SUPER_SECRET_HASH_DO_NOT_EXPOSE'
    );

    const dto = user.toDTO();
    expect(dto.id).toBe('usr-secret');
    expect(dto.email).toBe('secret@ecole.fr');
    // Ensure the hash is NOT exposed in the DTO
    expect('passwordHash' in dto).toBe(false);
  });

  it('verifies password hash internally without exposing it', () => {
    const user = new User(
      'usr-pass',
      'auth@ecole.fr',
      'Auth',
      'User',
      'ADMIN',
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

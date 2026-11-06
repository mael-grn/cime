import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { StudentDetailClient } from '@/components/students/StudentDetailClient';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import { Student, type StudentDTO } from '@/models/Student';
import * as studentServiceModule from '@/services/StudentService';

vi.mock('@/services/StudentService', () => ({
  studentService: {
    updateStudent: vi.fn(),
  },
}));

describe('StudentDetailClient Component', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  const mockStudent: StudentDTO = {
    id: 's-1',
    firstName: 'Lucas',
    lastName: 'Martin',
    birthDate: '2014-06-12',
    age: 11,
    formattedBirthDate: '12 juin 2014',
    guardians: [
      {
        guardian: {
          id: 'g-1',
          firstName: 'Sophie',
          lastName: 'Martin',
          email: 'sophie.m@example.com',
          phone: '0600000000',
          createdAt: '2026-01-01T00:00:00Z',
          fullName: 'Sophie Martin',
          initials: 'SM',
        },
        relationship: 'MERE',
        relationshipLabel: 'Mère',
        isPrimary: true,
      },
    ],
    createdAt: '2026-01-01T00:00:00Z',
    fullName: 'Lucas Martin',
    initials: 'LM',
  };

  it('renders student detail form and back button', () => {
    render(
      <NotificationProvider>
        <StudentDetailClient initialStudent={mockStudent} />
      </NotificationProvider>
    );

    expect(screen.getByRole('heading', { level: 1, name: 'Lucas Martin' })).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /Retour aux élèves/i })).toHaveAttribute(
      'href',
      '/secure/eleves'
    );
    expect(screen.getByDisplayValue('Lucas')).toBeInTheDocument();
    expect(screen.getByDisplayValue('Martin')).toBeInTheDocument();
    expect(screen.getByText('Sophie Martin')).toBeInTheDocument();
  });

  it('submits updated student information', async () => {
    const updatedStudentInstance = new Student(
      's-1',
      'Lucas Modifié',
      'Martin',
      '2014-06-12',
      mockStudent.guardians,
      mockStudent.createdAt,
      '2026-01-02T00:00:00Z'
    );

    vi.spyOn(studentServiceModule.studentService, 'updateStudent').mockResolvedValue(
      updatedStudentInstance
    );

    render(
      <NotificationProvider>
        <StudentDetailClient initialStudent={mockStudent} />
      </NotificationProvider>
    );

    const firstNameInput = screen.getByDisplayValue('Lucas');
    fireEvent.change(firstNameInput, { target: { value: 'Lucas Modifié' } });

    const submitBtn = screen.getByRole('button', { name: /Enregistrer les modifications/i });
    fireEvent.click(submitBtn);

    await waitFor(() => {
      expect(studentServiceModule.studentService.updateStudent).toHaveBeenCalledWith(
        's-1',
        expect.objectContaining({
          firstName: 'Lucas Modifié',
          lastName: 'Martin',
          birthDate: '2014-06-12',
        })
      );
    });
  });
});

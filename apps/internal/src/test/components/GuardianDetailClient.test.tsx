import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { GuardianDetailClient } from '@/components/guardians/GuardianDetailClient';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import * as guardianServiceModule from '@/services/GuardianService';
import type { GuardianWithStudentsDTO } from '@/services/GuardianService';

describe('GuardianDetailClient Component', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  const mockGuardian: GuardianWithStudentsDTO = {
    id: 'g-1',
    firstName: 'Sophie',
    lastName: 'Dubois',
    fullName: 'Sophie Dubois',
    email: 'sophie.d@example.fr',
    phone: '0611223344',
    initials: 'SD',
    createdAt: '2026-01-01T00:00:00.000Z',
    students: [
      {
        studentId: 's-1',
        firstName: 'Léo',
        lastName: 'Dubois',
        fullName: 'Léo Dubois',
        birthDate: '2018-05-12',
        relationship: 'MERE',
        relationshipCustom: null,
        isPrimary: true,
      },
    ],
  };

  it('renders guardian details in read-only mode by default', () => {
    render(
      <NotificationProvider>
        <GuardianDetailClient initialGuardian={mockGuardian} canEdit={true} />
      </NotificationProvider>
    );

    expect(screen.getByRole('heading', { level: 1, name: 'Sophie Dubois' })).toBeInTheDocument();
    expect(screen.getAllByText('sophie.d@example.fr').length).toBeGreaterThanOrEqual(1);
    expect(screen.getAllByText('0611223344').length).toBeGreaterThanOrEqual(1);
    expect(screen.getByText('Léo Dubois')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /Modifier/i })).toBeInTheDocument();
  });

  it('hides edit button when canEdit is false', () => {
    render(
      <NotificationProvider>
        <GuardianDetailClient initialGuardian={mockGuardian} canEdit={false} />
      </NotificationProvider>
    );

    expect(screen.queryByRole('button', { name: /Modifier/i })).not.toBeInTheDocument();
  });

  it('toggles edit mode, enables validate button only on change, and updates guardian', async () => {
    const updateSpy = vi
      .spyOn(guardianServiceModule.guardianService, 'updateGuardian')
      .mockResolvedValue({
        ...mockGuardian,
        firstName: 'Sophie-Anne',
        fullName: 'Sophie-Anne Dubois',
      });

    render(
      <NotificationProvider>
        <GuardianDetailClient initialGuardian={mockGuardian} canEdit={true} />
      </NotificationProvider>
    );

    // Clic sur Modifier
    fireEvent.click(screen.getByRole('button', { name: /Modifier/i }));

    const validateBtn = await screen.findByRole('button', { name: /Valider/i });
    expect(validateBtn).toBeDisabled();

    // Modification du prénom
    const firstNameInput = screen.getByPlaceholderText('Prénom');
    fireEvent.change(firstNameInput, { target: { value: 'Sophie-Anne' } });

    expect(validateBtn).not.toBeDisabled();
    fireEvent.click(validateBtn);

    await waitFor(() => {
      expect(updateSpy).toHaveBeenCalledWith('g-1', {
        firstName: 'Sophie-Anne',
        lastName: 'Dubois',
        email: 'sophie.d@example.fr',
        phone: '0611223344',
      });
    });
  });
});

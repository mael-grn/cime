import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { AddGuardianModal } from '@/components/guardians/AddGuardianModal';
import * as guardianServiceModule from '@/services/GuardianService';
import { Guardian } from '@/models/Guardian';

describe('AddGuardianModal Component', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('validates fields and submits new guardian', async () => {
    const createdGuardian = new Guardian(
      'g-new',
      'Claire',
      'Bernard',
      'claire.b@example.fr',
      '0699887766'
    );
    const createSpy = vi
      .spyOn(guardianServiceModule.guardianService, 'createGuardian')
      .mockResolvedValue(createdGuardian);

    const onAdded = vi.fn();
    const onClose = vi.fn();

    render(
      <AddGuardianModal
        isOpen={true}
        onClose={onClose}
        onGuardianAdded={onAdded}
      />
    );

    expect(screen.getByText('Nouveau responsable légal')).toBeInTheDocument();

    const submitBtn = screen.getByRole('button', { name: /Créer le responsable/i });
    expect(submitBtn).toBeDisabled();

    fireEvent.change(screen.getByPlaceholderText('ex. Julie'), {
      target: { value: 'Claire' },
    });
    fireEvent.change(screen.getByPlaceholderText('ex. Martin'), {
      target: { value: 'Bernard' },
    });
    fireEvent.change(screen.getByPlaceholderText('julie.martin@exemple.fr'), {
      target: { value: 'claire.b@example.fr' },
    });
    fireEvent.change(screen.getByPlaceholderText('06 12 34 56 78'), {
      target: { value: '0699887766' },
    });

    expect(submitBtn).not.toBeDisabled();
    fireEvent.click(submitBtn);

    await waitFor(() => {
      expect(createSpy).toHaveBeenCalledWith({
        firstName: 'Claire',
        lastName: 'Bernard',
        email: 'claire.b@example.fr',
        phone: '0699887766',
      });
      expect(onAdded).toHaveBeenCalledWith(createdGuardian.toDTO());
      expect(onClose).toHaveBeenCalled();
    });
  });
});

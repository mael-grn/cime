import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { AttachGuardiansModal } from '@/components/students/AttachGuardiansModal';
import * as guardianServiceModule from '@/services/GuardianService';
import { Guardian } from '@/models/Guardian';

describe('AttachGuardiansModal Component', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  const mockGuardians = [
    new Guardian(
      'g-1',
      'Marc',
      'Martin',
      'marc.m@example.com',
      '0600000001',
      '2026-01-01T00:00:00Z',
      '2026-01-01T00:00:00Z'
    ),
    new Guardian(
      'g-2',
      'Julie',
      'Durand',
      'julie.d@example.com',
      '0600000002',
      '2026-01-01T00:00:00Z',
      '2026-01-01T00:00:00Z'
    ),
  ];

  it('renders available guardians excluding already attached ones', async () => {
    vi.spyOn(guardianServiceModule.guardianService, 'getGuardians').mockResolvedValue(
      mockGuardians
    );

    render(
      <AttachGuardiansModal
        isOpen={true}
        onClose={vi.fn()}
        alreadyAttachedIds={['g-1']}
        onConfirm={vi.fn()}
      />
    );

    await waitFor(() => {
      // g-1 est déjà rattaché donc ne doit pas être sélectionnable
      expect(screen.queryByText('Marc Martin')).not.toBeInTheDocument();
      // g-2 est disponible
      expect(screen.getByText('Julie Durand')).toBeInTheDocument();
    });
  });

  it('selects guardians and confirms with finish button', async () => {
    vi.spyOn(guardianServiceModule.guardianService, 'getGuardians').mockResolvedValue(
      mockGuardians
    );

    const onConfirmMock = vi.fn();
    const onCloseMock = vi.fn();

    render(
      <AttachGuardiansModal
        isOpen={true}
        onClose={onCloseMock}
        alreadyAttachedIds={[]}
        onConfirm={onConfirmMock}
      />
    );

    await waitFor(() => {
      expect(screen.getByText('Marc Martin')).toBeInTheDocument();
    });

    const finishBtn = screen.getByRole('button', { name: /Terminer/i });
    expect(finishBtn).toBeDisabled();

    // Sélection de Marc Martin
    fireEvent.click(screen.getByText('Marc Martin'));
    expect(finishBtn).not.toBeDisabled();

    // Clic sur Terminer
    fireEvent.click(finishBtn);

    expect(onConfirmMock).toHaveBeenCalledWith([
      expect.objectContaining({
        guardianId: 'g-1',
        fullName: 'Marc Martin',
        relationship: 'MERE',
      }),
    ]);
    expect(onCloseMock).toHaveBeenCalled();
  });
});

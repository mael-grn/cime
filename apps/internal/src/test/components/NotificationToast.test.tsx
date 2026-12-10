import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { render, screen, fireEvent, act, waitFor } from '@testing-library/react';
import {
  NotificationToast,
  NotificationContainer,
  notify,
  type NotificationItem,
} from '@/components/ui/NotificationToast';
import { FORMES_MATERIAL_3, forme } from '@/utils/formes';

describe('NotificationToast Component', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    notify.clearAll();
  });

  afterEach(() => {
    act(() => {
      vi.runOnlyPendingTimers();
    });
    vi.useRealTimers();
    notify.clearAll();
  });

  it('renders a success notification with status role and menthe theme', () => {
    const item: NotificationItem = {
      id: 'notif-1',
      message: 'Nom de l’établissement enregistré.',
      variant: 'success',
    };
    const handleDismiss = vi.fn();

    render(<NotificationToast item={item} onDismiss={handleDismiss} />);

    const toast = screen.getByRole('status');
    expect(toast).toHaveTextContent('Nom de l’établissement enregistré.');
    expect(toast.className).toContain('bg-menthe');
    expect(toast.className).toContain('text-sur-menthe');
  });

  it('renders an error notification with alert role and rose theme', () => {
    const item: NotificationItem = {
      id: 'notif-2',
      message: 'Identifiants incorrects.',
      variant: 'error',
    };
    const handleDismiss = vi.fn();

    render(<NotificationToast item={item} onDismiss={handleDismiss} />);

    const toast = screen.getByRole('alert');
    expect(toast).toHaveTextContent('Identifiants incorrects.');
    expect(toast.className).toContain('bg-rose');
    expect(toast.className).toContain('text-sur-rose');
  });

  it('renders title if provided', () => {
    const item: NotificationItem = {
      id: 'notif-title',
      title: 'Attention',
      message: 'Veuillez vérifier les champs.',
      variant: 'warning',
    };
    render(<NotificationToast item={item} onDismiss={vi.fn()} />);

    expect(screen.getByText('Attention')).toBeInTheDocument();
    expect(screen.getByText('Veuillez vérifier les champs.')).toBeInTheDocument();
  });

  it('triggers onDismiss when close button is clicked', () => {
    const item: NotificationItem = {
      id: 'notif-dismiss',
      message: 'Notification fermable',
      variant: 'info',
    };
    const handleDismiss = vi.fn();

    render(<NotificationToast item={item} onDismiss={handleDismiss} />);

    const closeBtn = screen.getByRole('button', { name: 'Fermer la notification' });
    fireEvent.click(closeBtn);

    expect(handleDismiss).toHaveBeenCalledWith('notif-dismiss');
  });

  it('auto-dismisses after duration', () => {
    const item: NotificationItem = {
      id: 'notif-timer',
      message: 'Auto-dismiss message',
      variant: 'success',
      duration: 3000,
    };
    const handleDismiss = vi.fn();

    render(<NotificationToast item={item} onDismiss={handleDismiss} />);

    expect(handleDismiss).not.toHaveBeenCalled();

    act(() => {
      vi.advanceTimersByTime(3000);
    });

    expect(handleDismiss).toHaveBeenCalledWith('notif-timer');
  });

  it('pauses auto-dismiss on mouse enter and resumes on mouse leave', () => {
    const item: NotificationItem = {
      id: 'notif-pause',
      message: 'Pause on hover',
      duration: 4000,
    };
    const handleDismiss = vi.fn();

    render(<NotificationToast item={item} onDismiss={handleDismiss} />);

    const toast = screen.getByRole('status');

    // 2 secondes écoulées
    act(() => {
      vi.advanceTimersByTime(2000);
    });

    // Survol souris -> pause
    fireEvent.mouseEnter(toast);

    // 5 secondes de plus pendant le survol
    act(() => {
      vi.advanceTimersByTime(5000);
    });
    expect(handleDismiss).not.toHaveBeenCalled();

    // Sortie de survol -> reprise
    fireEvent.mouseLeave(toast);

    // 2 secondes restantes
    act(() => {
      vi.advanceTimersByTime(2100);
    });
    expect(handleDismiss).toHaveBeenCalledWith('notif-pause');
  });
});

describe('NotificationContainer and notify manager', () => {
  beforeEach(() => {
    notify.clearAll();
  });

  afterEach(() => {
    notify.clearAll();
  });

  it('renders notifications dispatched via notify helper', () => {
    render(<NotificationContainer />);

    expect(screen.queryByRole('region', { name: 'Notifications' })).not.toBeInTheDocument();

    act(() => {
      notify.success('Opération réussie');
    });

    expect(screen.getByText('Opération réussie')).toBeInTheDocument();

    act(() => {
      notify.error('Erreur réseau');
    });

    expect(screen.getByText('Erreur réseau')).toBeInTheDocument();
  });

  it('removes notification when dismiss is called', async () => {
    render(<NotificationContainer />);

    let id = '';
    act(() => {
      id = notify.info('Message informatif');
    });

    expect(screen.getByText('Message informatif')).toBeInTheDocument();

    act(() => {
      notify.dismiss(id);
    });

    await waitFor(() => {
      expect(screen.queryByText('Message informatif')).not.toBeInTheDocument();
    });
  });

  it('clears all notifications when clearAll is called', async () => {
    render(<NotificationContainer />);

    act(() => {
      notify.success('Notif 1');
      notify.warning('Notif 2');
    });

    expect(screen.getByText('Notif 1')).toBeInTheDocument();
    expect(screen.getByText('Notif 2')).toBeInTheDocument();

    act(() => {
      notify.clearAll();
    });

    await waitFor(() => {
      expect(screen.queryByText('Notif 1')).not.toBeInTheDocument();
      expect(screen.queryByText('Notif 2')).not.toBeInTheDocument();
    });
  });

  it('picks a valid Material 3 shape for success check notification', () => {
    const validPaths = FORMES_MATERIAL_3.map((f) => forme(f));

    const { container } = render(
      <NotificationToast
        item={{
          id: 'check-1',
          variant: 'success',
          message: 'Opération validée avec succès',
        }}
        onDismiss={vi.fn()}
      />
    );

    const pathElement = container.querySelector('svg motion\\:path, svg path');
    expect(pathElement).not.toBeNull();
    const d = pathElement?.getAttribute('d');
    expect(validPaths).toContain(d);
  });
});

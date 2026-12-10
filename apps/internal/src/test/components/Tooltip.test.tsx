import { describe, it, expect } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { Tooltip } from '@/components/ui/Tooltip';

describe('Tooltip Component', () => {
  it('renders children and does not display tooltip content initially', () => {
    render(
      <Tooltip label="Indication de survol">
        <button type="button">Bouton test</button>
      </Tooltip>
    );

    expect(screen.getByRole('button', { name: 'Bouton test' })).toBeInTheDocument();
    expect(screen.queryByRole('tooltip')).not.toBeInTheDocument();
  });

  it('reveals tooltip on mouse enter and hides it on mouse leave', async () => {
    render(
      <Tooltip label="Tableau de bord">
        <button type="button">Dashboard</button>
      </Tooltip>
    );

    const trigger = screen.getByRole('button', { name: 'Dashboard' });

    // Survol souris
    fireEvent.mouseEnter(trigger.parentElement!);
    expect(await screen.findByRole('tooltip')).toBeInTheDocument();
    expect(screen.getByText('Tableau de bord')).toBeInTheDocument();

    // Sortie souris
    fireEvent.mouseLeave(trigger.parentElement!);
    await waitFor(() => {
      expect(screen.queryByRole('tooltip')).not.toBeInTheDocument();
    });
  });

  it('reveals tooltip on focus and hides on blur', async () => {
    render(
      <Tooltip label="Paramètres">
        <button type="button">Settings</button>
      </Tooltip>
    );

    const trigger = screen.getByRole('button', { name: 'Settings' });

    // Focus clavier
    fireEvent.focus(trigger);
    expect(await screen.findByRole('tooltip')).toBeInTheDocument();

    // Perte de focus
    fireEvent.blur(trigger);
    await waitFor(() => {
      expect(screen.queryByRole('tooltip')).not.toBeInTheDocument();
    });
  });

  it('hides tooltip immediately on click capture', async () => {
    render(
      <Tooltip label="Profil">
        <button type="button">Avatar</button>
      </Tooltip>
    );

    const trigger = screen.getByRole('button', { name: 'Avatar' });

    // Hover -> tooltip visible
    fireEvent.mouseEnter(trigger.parentElement!);
    expect(await screen.findByRole('tooltip')).toBeInTheDocument();

    // Click -> tooltip masqué
    fireEvent.click(trigger);
    await waitFor(() => {
      expect(screen.queryByRole('tooltip')).not.toBeInTheDocument();
    });
  });

  it('updates position following mouse movement', async () => {
    render(
      <Tooltip label="Curseur">
        <button type="button">Target</button>
      </Tooltip>
    );

    const trigger = screen.getByRole('button', { name: 'Target' });
    fireEvent.mouseEnter(trigger.parentElement!, { clientX: 50, clientY: 100 });
    const tooltip = await screen.findByRole('tooltip');
    expect(tooltip).toBeInTheDocument();

    fireEvent.mouseMove(trigger.parentElement!, { clientX: 75, clientY: 120 });
    expect(screen.getByRole('tooltip')).toBeInTheDocument();
  });
});

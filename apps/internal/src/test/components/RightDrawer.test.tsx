import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { RightDrawer } from '@/components/layout/RightDrawer';

describe('RightDrawer Component', () => {
  it('renders nothing when isOpen is false', () => {
    const handleClose = vi.fn();
    render(
      <RightDrawer isOpen={false} onClose={handleClose} title="Tiroir test">
        <p>Contenu tiroir</p>
      </RightDrawer>
    );

    expect(screen.queryByText('Tiroir test')).toBeNull();
    expect(screen.queryByText('Contenu tiroir')).toBeNull();
  });

  it('renders title and children when isOpen is true', () => {
    const handleClose = vi.fn();
    render(
      <RightDrawer isOpen={true} onClose={handleClose} title="Tiroir test" subtitle="Sous-titre">
        <p>Contenu tiroir</p>
      </RightDrawer>
    );

    expect(screen.getByText('Tiroir test')).toBeDefined();
    expect(screen.getByText('Sous-titre')).toBeDefined();
    expect(screen.getByText('Contenu tiroir')).toBeDefined();
  });

  it('calls onClose when close button is clicked', () => {
    const handleClose = vi.fn();
    render(
      <RightDrawer isOpen={true} onClose={handleClose} title="Tiroir test">
        <p>Contenu</p>
      </RightDrawer>
    );

    const closeBtn = screen.getByRole('button', { name: 'Fermer le panneau latéral' });
    fireEvent.click(closeBtn);

    expect(handleClose).toHaveBeenCalledTimes(1);
  });

  it('calls onClose when pressing Escape key', () => {
    const handleClose = vi.fn();
    render(
      <RightDrawer isOpen={true} onClose={handleClose} title="Tiroir test">
        <p>Contenu</p>
      </RightDrawer>
    );

    fireEvent.keyDown(document, { key: 'Escape' });
    expect(handleClose).toHaveBeenCalledTimes(1);
  });

  it('applies default wider width class max-w-xl and floating rounded styles', () => {
    const handleClose = vi.fn();
    render(
      <RightDrawer isOpen={true} onClose={handleClose} title="Tiroir test">
        <p>Contenu</p>
      </RightDrawer>
    );

    const drawer = screen.getByRole('dialog', { name: 'Tiroir test' });
    expect(drawer.className).toContain('max-w-xl');
    expect(drawer.className).toContain('rounded-3xl');

    const backdrop = document.querySelector('.bg-rideau');
    expect(backdrop).toBeInTheDocument();
  });

  it('allows overriding width via width prop', () => {
    const handleClose = vi.fn();
    render(
      <RightDrawer isOpen={true} onClose={handleClose} title="Tiroir test" width="max-w-2xl">
        <p>Contenu</p>
      </RightDrawer>
    );

    const drawer = screen.getByRole('dialog', { name: 'Tiroir test' });
    expect(drawer.className).toContain('max-w-2xl');
  });

  it('preserves cached content during close animation', () => {
    const handleClose = vi.fn();
    const { rerender } = render(
      <RightDrawer isOpen={true} onClose={handleClose} title="Tiroir ouvert" subtitle="Détail">
        <p>Contenu visible</p>
      </RightDrawer>
    );

    expect(screen.getByText('Tiroir ouvert')).toBeInTheDocument();

    rerender(
      <RightDrawer isOpen={false} onClose={handleClose} title="" subtitle="">
        <p>Contenu vide</p>
      </RightDrawer>
    );

    // During exit animation, cached title is preserved
    expect(screen.queryByText('Tiroir ouvert')).toBeInTheDocument();
  });

  it('renders footer buttons fixed at bottom when footer prop is provided', () => {
    const handleClose = vi.fn();
    render(
      <RightDrawer
        isOpen={true}
        onClose={handleClose}
        title="Tiroir avec footer"
        footer={<button type="button">Enregistrer</button>}
      >
        <p>Contenu principal</p>
      </RightDrawer>
    );

    expect(screen.getByRole('button', { name: 'Enregistrer' })).toBeInTheDocument();
  });
});

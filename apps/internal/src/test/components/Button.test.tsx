import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { Button } from '@/components/ui/Button';

describe('Button Component', () => {
  it('renders correctly with default props', () => {
    render(<Button>Cliquez ici</Button>);
    const button = screen.getByRole('button', { name: 'Cliquez ici' });
    expect(button).toBeInTheDocument();
    expect(button).toHaveClass('bg-primaire');
    expect(button).toHaveClass('text-sur-primaire');
  });

  it('renders variants properly', () => {
    const { rerender } = render(<Button variant="secondary">Annuler</Button>);
    expect(screen.getByRole('button', { name: 'Annuler' })).toHaveClass('bg-surface-2');

    rerender(<Button variant="tonal">Action tonal</Button>);
    expect(screen.getByRole('button', { name: 'Action tonal' })).toHaveClass('bg-accent');

    rerender(<Button variant="danger">Supprimer</Button>);
    expect(screen.getByRole('button', { name: 'Supprimer' })).toHaveClass('bg-rose');
  });

  it('handles click events when enabled', () => {
    const handleClick = vi.fn();
    render(<Button onClick={handleClick}>Action</Button>);

    fireEvent.click(screen.getByRole('button', { name: 'Action' }));
    expect(handleClick).toHaveBeenCalledTimes(1);
  });

  it('does not trigger click when disabled', () => {
    const handleClick = vi.fn();
    render(<Button disabled onClick={handleClick}>Action désactivée</Button>);

    const button = screen.getByRole('button', { name: 'Action désactivée' });
    expect(button).toBeDisabled();
    fireEvent.click(button);
    expect(handleClick).not.toHaveBeenCalled();
  });

  it('transforms into M3 expressive morphing loader when isLoading is true', () => {
    const handleClick = vi.fn();
    render(
      <Button isLoading onClick={handleClick}>
        Enregistrer
      </Button>
    );

    const button = screen.getByRole('button');
    expect(button).toBeDisabled();
    expect(button).toHaveAttribute('aria-busy', 'true');
    expect(screen.queryByText('Enregistrer')).not.toBeInTheDocument();
    expect(screen.getByRole('status', { name: 'Chargement en cours' })).toBeInTheDocument();

    fireEvent.click(button);
    expect(handleClick).not.toHaveBeenCalled();
  });
});

import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { EntityCard } from '@/components/ui/EntityCard';

describe('EntityCard Component', () => {
  it('renders title, subtitle and initials avatar', () => {
    render(
      <EntityCard
        title="Lucas Martin"
        subtitle={<span>11 ans • 12 juin 2014</span>}
        initials="LM"
        avatarShape="cookie9"
        avatarTonFill="fill-menthe"
        avatarTonEncre="text-sur-menthe"
      />
    );

    expect(screen.getByText('Lucas Martin')).toBeInTheDocument();
    expect(screen.getByText('11 ans • 12 juin 2014')).toBeInTheDocument();
    expect(screen.getByText('LM')).toBeInTheDocument();
  });

  it('triggers onClick callback when clicked', () => {
    const handleClick = vi.fn();
    render(
      <EntityCard
        title="Sophie Dubois"
        initials="SD"
        onClick={handleClick}
        ariaLabel="Dossier de Sophie Dubois"
      />
    );

    const card = screen.getByRole('button', { name: 'Dossier de Sophie Dubois' });
    fireEvent.click(card);

    expect(handleClick).toHaveBeenCalledTimes(1);
  });

  it('triggers onClick on Enter and Space key press', () => {
    const handleClick = vi.fn();
    render(
      <EntityCard
        title="Pierre Moreau"
        initials="PM"
        onClick={handleClick}
      />
    );

    const card = screen.getByRole('button', { name: 'Pierre Moreau' });
    fireEvent.keyDown(card, { key: 'Enter' });
    expect(handleClick).toHaveBeenCalledTimes(1);

    fireEvent.keyDown(card, { key: ' ' });
    expect(handleClick).toHaveBeenCalledTimes(2);
  });

  it('renders footer content when provided', () => {
    render(
      <EntityCard
        title="Jean Dupont"
        initials="JD"
        footer={<span data-testid="footer-phone">06 12 34 56 78</span>}
      />
    );

    expect(screen.getByTestId('footer-phone')).toBeInTheDocument();
    expect(screen.getByText('06 12 34 56 78')).toBeInTheDocument();
  });
});

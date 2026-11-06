import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { ListItem, ListItemAvatar } from '@/components/ui/ListItem';
import { Users } from 'lucide-react';

describe('ListItem & ListItemAvatar Components', () => {
  it('renders title and subtitle correctly', () => {
    render(
      <ListItem
        title="Jean Dupont"
        subtitle="jean.dupont@cime.internal"
      />
    );

    expect(screen.getByText('Jean Dupont')).toBeInTheDocument();
    expect(screen.getByText('jean.dupont@cime.internal')).toBeInTheDocument();
  });

  it('renders leading avatar and trailing content', () => {
    render(
      <ListItem
        leading={<ListItemAvatar shape="cookie9" initials="JD" />}
        title="Jean Dupont"
        trailing={<span data-testid="badge">Admin</span>}
      />
    );

    expect(screen.getByText('JD')).toBeInTheDocument();
    expect(screen.getByTestId('badge')).toBeInTheDocument();
  });

  it('renders ListItemAvatar with an icon when no initials provided', () => {
    render(
      <ListItemAvatar shape="trefle" icon={Users} />
    );

    const svg = document.querySelector('svg');
    expect(svg).toBeInTheDocument();
  });

  it('handles click events when interactive', () => {
    const handleClick = vi.fn();
    render(
      <ListItem
        title="Élément cliquable"
        onClick={handleClick}
      />
    );

    const item = screen.getByRole('button');
    fireEvent.click(item);
    expect(handleClick).toHaveBeenCalledTimes(1);
  });

  it('does not trigger click when disabled', () => {
    const handleClick = vi.fn();
    render(
      <ListItem
        title="Élément désactivé"
        onClick={handleClick}
        disabled
      />
    );

    const item = screen.getByRole('button');
    expect(item).toBeDisabled();
    fireEvent.click(item);
    expect(handleClick).not.toHaveBeenCalled();
  });

  it('applies selected styles when isSelected is true', () => {
    const { rerender } = render(
      <ListItem
        title="Élément non sélectionné"
        isSelected={false}
      />
    );

    const item = screen.getByRole('button');
    expect(item.className).toContain('bg-surface');
    expect(item.className).toContain('hover:bg-surface-2');

    rerender(
      <ListItem
        title="Élément sélectionné"
        isSelected={true}
      />
    );

    expect(item.className).toContain('bg-surface-2');
    expect(item.className).toContain('ring-primaire');
    expect(item.getAttribute('aria-selected')).toBe('true');
  });

  it('accepts custom role', () => {
    render(
      <ListItem
        title="Rangée avec rôle custom"
        role="listitem"
      />
    );

    expect(screen.getByRole('listitem')).toBeInTheDocument();
  });
});

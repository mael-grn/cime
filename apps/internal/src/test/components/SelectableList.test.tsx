import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { SelectableList, SelectableListItem } from '@/components/ui/SelectableList';

describe('SelectableList & SelectableListItem Components', () => {
  describe('SelectableListItem', () => {
    it('renders with title, subtitle, leading and trailing elements', () => {
      render(
        <SelectableListItem
          title="Jean Dupont"
          subtitle="jean.dupont@example.com"
          leading={<div data-testid="leading-elem">Avatar</div>}
          trailing={<div data-testid="trailing-elem">Tag</div>}
        />
      );

      expect(screen.getByText('Jean Dupont')).toBeInTheDocument();
      expect(screen.getByText('jean.dupont@example.com')).toBeInTheDocument();
      expect(screen.getByTestId('leading-elem')).toBeInTheDocument();
      expect(screen.getByTestId('trailing-elem')).toBeInTheDocument();
    });

    it('triggers onClick callback when clicked', () => {
      const handleClick = vi.fn();
      render(
        <SelectableListItem
          title="Élément cliquable"
          onClick={handleClick}
        />
      );

      fireEvent.click(screen.getByRole('button', { name: /Élément cliquable/i }));
      expect(handleClick).toHaveBeenCalledTimes(1);
    });

    it('does not trigger onClick when disabled', () => {
      const handleClick = vi.fn();
      render(
        <SelectableListItem
          title="Élément désactivé"
          disabled
          onClick={handleClick}
        />
      );

      fireEvent.click(screen.getByRole('button', { name: /Élément désactivé/i }));
      expect(handleClick).not.toHaveBeenCalled();
    });

    it('reflects selection state via aria-selected', () => {
      const { rerender } = render(
        <SelectableListItem
          title="Item sélectionnable"
          isSelected={false}
        />
      );

      const button = screen.getByRole('button', { name: /Item sélectionnable/i });
      expect(button).toHaveAttribute('aria-selected', 'false');

      rerender(
        <SelectableListItem
          title="Item sélectionnable"
          isSelected={true}
        />
      );

      expect(button).toHaveAttribute('aria-selected', 'true');
    });

    it('supports custom children rendering', () => {
      render(
        <SelectableListItem isSelected={false}>
          <span>Contenu enfant personnalisé</span>
        </SelectableListItem>
      );

      expect(screen.getByText('Contenu enfant personnalisé')).toBeInTheDocument();
    });
  });

  describe('SelectableList', () => {
    it('renders list items normally', () => {
      render(
        <SelectableList>
          <div>Item 1</div>
          <div>Item 2</div>
        </SelectableList>
      );

      expect(screen.getByText('Item 1')).toBeInTheDocument();
      expect(screen.getByText('Item 2')).toBeInTheDocument();
    });

    it('renders loading state when isLoading is true', () => {
      render(
        <SelectableList isLoading loadingMessage="Chargement des éléments...">
          <div>Item caché</div>
        </SelectableList>
      );

      expect(screen.getByText('Chargement des éléments...')).toBeInTheDocument();
      expect(screen.queryByText('Item caché')).not.toBeInTheDocument();
    });

    it('renders empty state when isEmpty is true', () => {
      render(
        <SelectableList
          isEmpty
          emptyMessage="Aucun élément disponible"
          emptyHint="Ajoutez-en un depuis le bouton"
        >
          <div>Item caché</div>
        </SelectableList>
      );

      expect(screen.getByText('Aucun élément disponible')).toBeInTheDocument();
      expect(screen.getByText('Ajoutez-en un depuis le bouton')).toBeInTheDocument();
      expect(screen.queryByText('Item caché')).not.toBeInTheDocument();
    });
  });
});

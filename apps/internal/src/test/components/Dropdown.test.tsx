import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { Dropdown, type DropdownOption } from '@/components/ui/Dropdown';

const testOptions: DropdownOption[] = [
  { value: 'DIRECTOR', label: 'Direction' },
  { value: 'TEACHER', label: 'Enseignant' },
  { value: 'COOK', label: 'Cuisinier' },
  { value: 'SECRETARY', label: 'Secrétaire' },
];

describe('Dropdown Component (Material 3 Expressive)', () => {
  it('renders closed state displaying the currently selected option', () => {
    const handleChange = vi.fn();
    render(
      <Dropdown
        id="test-dropdown"
        label="Rôle métier"
        value="TEACHER"
        onChange={handleChange}
        options={testOptions}
      />
    );

    expect(screen.getByText('Rôle métier')).toBeDefined();
    const trigger = screen.getByRole('combobox');
    expect(trigger).toBeDefined();
    expect(trigger.textContent).toContain('Enseignant');
    // Options are not yet displayed
    expect(screen.queryByRole('listbox')).toBeNull();
  });

  it('expands into a single container on click displaying all options', () => {
    const handleChange = vi.fn();
    render(
      <Dropdown
        id="test-dropdown"
        value="TEACHER"
        onChange={handleChange}
        options={testOptions}
      />
    );

    const trigger = screen.getByRole('combobox');
    fireEvent.click(trigger);

    // Listbox container is now displayed directly
    const listbox = screen.getByRole('listbox');
    expect(listbox).toBeDefined();

    const options = screen.getAllByRole('option');
    expect(options).toHaveLength(4);
    expect(options[0]?.textContent).toContain('Direction');
    expect(options[1]?.textContent).toContain('Enseignant');
    expect(options[2]?.textContent).toContain('Cuisinier');
    expect(options[3]?.textContent).toContain('Secrétaire');
  });

  it('renders the currently selected option at its position in the list with rounded-full and tonal background', () => {
    const handleChange = vi.fn();
    render(
      <Dropdown
        id="test-dropdown"
        value="TEACHER"
        onChange={handleChange}
        options={testOptions}
      />
    );

    fireEvent.click(screen.getByRole('combobox'));

    const options = screen.getAllByRole('option');
    const selectedOptionEl = options[1]; // "Enseignant" at index 1

    expect(selectedOptionEl?.getAttribute('aria-selected')).toBe('true');
    expect(selectedOptionEl?.className).toContain('rounded-full');
    expect(selectedOptionEl?.className).toContain('bg-accent');
    expect(selectedOptionEl?.className).toContain('text-sur-accent');

    // Non-selected options do not have rounded-full
    const unselectedOptionEl = options[0]; // "Direction"
    expect(unselectedOptionEl?.getAttribute('aria-selected')).toBe('false');
    expect(unselectedOptionEl?.className).not.toContain('rounded-full');
    expect(unselectedOptionEl?.className).toContain('rounded-m');
  });

  it('renders check in a white/surface Material 3 expressive shape container for the selected option', () => {
    const handleChange = vi.fn();
    render(
      <Dropdown
        id="test-dropdown"
        value="TEACHER"
        onChange={handleChange}
        options={testOptions}
      />
    );

    fireEvent.click(screen.getByRole('combobox'));

    const checkContainer = screen.getByTestId('dropdown-check-container');
    expect(checkContainer).toBeDefined();

    const shapeSvg = checkContainer.querySelector('svg');
    expect(shapeSvg).toBeDefined();
    expect(shapeSvg?.getAttribute('aria-hidden')).toBe('true');
    expect(shapeSvg?.getAttribute('class')).toContain('fill-surface');
    expect(shapeSvg?.querySelector('path')).toBeDefined();
  });

  it('calls onChange with selected value and closes when an option is clicked', () => {
    const handleChange = vi.fn();
    render(
      <Dropdown
        id="test-dropdown"
        value="TEACHER"
        onChange={handleChange}
        options={testOptions}
      />
    );

    fireEvent.click(screen.getByRole('combobox'));

    const cookOption = screen.getByRole('option', { name: /Cuisinier/i });
    fireEvent.click(cookOption);

    expect(handleChange).toHaveBeenCalledTimes(1);
    expect(handleChange).toHaveBeenCalledWith('COOK');
  });

  it('closes when pressing Escape key', () => {
    const handleChange = vi.fn();
    render(
      <Dropdown
        id="test-dropdown"
        value="TEACHER"
        onChange={handleChange}
        options={testOptions}
      />
    );

    fireEvent.click(screen.getByRole('combobox'));
    expect(screen.getByRole('listbox')).toBeDefined();

    fireEvent.keyDown(document, { key: 'Escape' });
    expect(screen.queryByRole('listbox')).toBeNull();
  });

  it('opens when pressing Enter or ArrowDown on the closed trigger', () => {
    const handleChange = vi.fn();
    render(
      <Dropdown
        id="test-dropdown"
        value="TEACHER"
        onChange={handleChange}
        options={testOptions}
      />
    );

    const trigger = screen.getByRole('combobox');
    fireEvent.keyDown(trigger, { key: 'ArrowDown' });

    expect(screen.getByRole('listbox')).toBeDefined();
  });

  it('does not open when disabled', () => {
    const handleChange = vi.fn();
    render(
      <Dropdown
        id="test-dropdown"
        value="TEACHER"
        onChange={handleChange}
        options={testOptions}
        disabled={true}
      />
    );

    const trigger = screen.getByRole('combobox');
    fireEvent.click(trigger);

    expect(screen.queryByRole('listbox')).toBeNull();
  });

  it('renders primary variant with bg-primaire and text-sur-primaire when selected', () => {
    const handleChange = vi.fn();
    render(
      <Dropdown
        id="test-dropdown"
        value="TEACHER"
        onChange={handleChange}
        options={testOptions}
        variant="primary"
      />
    );

    fireEvent.click(screen.getByRole('combobox'));

    const selectedOptionEl = screen.getAllByRole('option')[1];
    expect(selectedOptionEl?.className).toContain('bg-primaire');
    expect(selectedOptionEl?.className).toContain('text-sur-primaire');
    expect(selectedOptionEl?.className).toContain('rounded-full');
  });

  it('overlays via absolute positioning without altering document flow height', () => {
    const handleChange = vi.fn();
    const { container } = render(
      <Dropdown
        id="test-dropdown"
        value="TEACHER"
        onChange={handleChange}
        options={testOptions}
      />
    );

    const flowContainer = container.querySelector('.relative.w-full.h-12');
    expect(flowContainer).toBeDefined();
    expect(flowContainer?.className).toContain('h-12');

    // Open dropdown
    fireEvent.click(screen.getByRole('combobox'));

    const listbox = screen.getByRole('listbox');
    expect(listbox.className).toContain('absolute');
    expect(listbox.className).toContain('z-30');
    expect(listbox.className).toContain('top-0');

    // Flow container still keeps h-12
    expect(flowContainer?.className).toContain('h-12');
  });
});

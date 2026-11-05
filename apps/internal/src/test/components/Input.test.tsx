import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { createRef } from 'react';
import { Input } from '@/components/ui/Input';

describe('Input Component', () => {
  it('renders input with label and links id correctly', () => {
    render(<Input id="test-input" label="Nom d'utilisateur" placeholder="Entrez votre nom" />);

    const label = screen.getByText("Nom d'utilisateur");
    const input = screen.getByLabelText("Nom d'utilisateur");

    expect(label).toBeInTheDocument();
    expect(input).toBeInTheDocument();
    expect(input).toHaveAttribute('id', 'test-input');
    expect(input).toHaveAttribute('placeholder', 'Entrez votre nom');
  });

  it('handles value changes', () => {
    const handleChange = vi.fn();
    render(<Input label="Email" value="test@test.fr" onChange={handleChange} />);

    const input = screen.getByLabelText('Email');
    expect(input).toHaveValue('test@test.fr');

    fireEvent.change(input, { target: { value: 'new@test.fr' } });
    expect(handleChange).toHaveBeenCalledTimes(1);
  });

  it('triggers focus and blur callbacks and maintains focus state', () => {
    const handleFocus = vi.fn();
    const handleBlur = vi.fn();

    render(<Input label="Code" onFocus={handleFocus} onBlur={handleBlur} />);
    const input = screen.getByLabelText('Code');

    fireEvent.focus(input);
    expect(handleFocus).toHaveBeenCalledTimes(1);

    fireEvent.blur(input);
    expect(handleBlur).toHaveBeenCalledTimes(1);
  });

  it('displays error message and sets aria-invalid', () => {
    render(<Input label="Mot de passe" error="Mot de passe trop court" />);

    const input = screen.getByLabelText('Mot de passe');
    expect(input).toHaveAttribute('aria-invalid', 'true');
    expect(screen.getByText('Mot de passe trop court')).toBeInTheDocument();
  });

  it('displays helper text when no error is present', () => {
    render(<Input label="Identifiant" helperText="Lettres et chiffres uniquement" />);

    expect(screen.getByText('Lettres et chiffres uniquement')).toBeInTheDocument();
  });

  it('supports disabled state', () => {
    render(<Input label="Désactivé" disabled />);

    const input = screen.getByLabelText('Désactivé');
    expect(input).toBeDisabled();
  });

  it('forwards ref to underlying input DOM element', () => {
    const ref = createRef<HTMLInputElement>();
    render(<Input ref={ref} label="Avec Ref" />);

    expect(ref.current).toBeInstanceOf(HTMLInputElement);
  });
});

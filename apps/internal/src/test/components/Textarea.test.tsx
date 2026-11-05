import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { createRef } from 'react';
import { Textarea } from '@/components/ui/Textarea';

describe('Textarea Component', () => {
  it('renders textarea with label and links id correctly', () => {
    render(<Textarea id="test-textarea" label="Commentaire" placeholder="Écrivez ici..." />);

    const label = screen.getByText('Commentaire');
    const textarea = screen.getByLabelText('Commentaire');

    expect(label).toBeInTheDocument();
    expect(textarea).toBeInTheDocument();
    expect(textarea).toHaveAttribute('id', 'test-textarea');
    expect(textarea).toHaveAttribute('placeholder', 'Écrivez ici...');
  });

  it('handles value changes', () => {
    const handleChange = vi.fn();
    render(<Textarea label="Notes" value="Initial" onChange={handleChange} />);

    const textarea = screen.getByLabelText('Notes');
    expect(textarea).toHaveValue('Initial');

    fireEvent.change(textarea, { target: { value: 'Nouveau contenu' } });
    expect(handleChange).toHaveBeenCalledTimes(1);
  });

  it('triggers focus and blur callbacks', () => {
    const handleFocus = vi.fn();
    const handleBlur = vi.fn();

    render(<Textarea label="Description" onFocus={handleFocus} onBlur={handleBlur} />);
    const textarea = screen.getByLabelText('Description');

    fireEvent.focus(textarea);
    expect(handleFocus).toHaveBeenCalledTimes(1);

    fireEvent.blur(textarea);
    expect(handleBlur).toHaveBeenCalledTimes(1);
  });

  it('displays error message and sets aria-invalid', () => {
    render(<Textarea label="Message" error="Le message est requis" />);

    const textarea = screen.getByLabelText('Message');
    expect(textarea).toHaveAttribute('aria-invalid', 'true');
    expect(screen.getByText('Le message est requis')).toBeInTheDocument();
  });

  it('displays helper text when no error is present', () => {
    render(<Textarea label="Message" helperText="Max 500 caractères" />);

    expect(screen.getByText('Max 500 caractères')).toBeInTheDocument();
  });

  it('supports disabled state', () => {
    render(<Textarea label="Désactivé" disabled />);

    const textarea = screen.getByLabelText('Désactivé');
    expect(textarea).toBeDisabled();
  });

  it('forwards ref to underlying textarea DOM element', () => {
    const ref = createRef<HTMLTextAreaElement>();
    render(<Textarea ref={ref} label="Avec Ref" />);

    expect(ref.current).toBeInstanceOf(HTMLTextAreaElement);
  });
});

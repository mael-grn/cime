import { describe, it, expect } from 'vitest';
import { render, screen } from '@testing-library/react';
import { Badge } from '@/components/ui/Badge';

describe('Badge Component', () => {
  it('renders translated label for ADMIN role', () => {
    render(<Badge role="ADMIN" />);
    expect(screen.getByText('Administrateur')).toBeInTheDocument();
  });

  it('renders translated label for TEACHER role', () => {
    render(<Badge role="TEACHER" />);
    expect(screen.getByText('Formateur')).toBeInTheDocument();
  });

  it('renders translated label for STUDENT role', () => {
    render(<Badge role="STUDENT" />);
    expect(screen.getByText('Étudiant')).toBeInTheDocument();
  });

  it('renders custom label and variant', () => {
    render(<Badge label="En attente" variant="warning" />);
    expect(screen.getByText('En attente')).toBeInTheDocument();
  });
});

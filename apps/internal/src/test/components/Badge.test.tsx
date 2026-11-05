import { describe, it, expect } from 'vitest';
import { render, screen } from '@testing-library/react';
import { Badge } from '@/components/ui/Badge';

describe('Badge Component', () => {
  it('renders translated label for DIRECTOR role', () => {
    render(<Badge role="DIRECTOR" />);
    expect(screen.getByText('Direction')).toBeInTheDocument();
  });

  it('renders translated label for TEACHER role', () => {
    render(<Badge role="TEACHER" />);
    expect(screen.getByText('Enseignant')).toBeInTheDocument();
  });

  it('renders translated label for COOK role', () => {
    render(<Badge role="COOK" />);
    expect(screen.getByText('Cuisinier')).toBeInTheDocument();
  });

  it('renders administrator badge when isAdmin is true', () => {
    render(<Badge isAdmin={true} />);
    expect(screen.getByText('Administrateur')).toBeInTheDocument();
  });

  it('renders custom label and variant', () => {
    render(<Badge label="En attente" variant="warning" />);
    expect(screen.getByText('En attente')).toBeInTheDocument();
  });
});

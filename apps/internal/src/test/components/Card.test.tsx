import { describe, it, expect } from 'vitest';
import { render, screen } from '@testing-library/react';
import { Card } from '@/components/ui/Card';

describe('Card Component', () => {
  it('renders children with borderless rounded surface styling', () => {
    const { container } = render(
      <Card>
        <p>Contenu de la carte</p>
      </Card>
    );

    const card = container.firstChild as HTMLElement;
    expect(card).toBeInTheDocument();
    expect(card).toHaveClass('bg-surface');
    expect(card).toHaveClass('rounded-xl');
    expect(card).not.toHaveClass('ring-2');
    expect(card).not.toHaveClass('ring-trait');
    expect(card).not.toHaveClass('border');
    expect(screen.getByText('Contenu de la carte')).toBeInTheDocument();
  });

  it('renders title and subtitle when provided', () => {
    render(
      <Card title="Titre de section" subtitle="Description détaillée">
        <div>Contenu</div>
      </Card>
    );

    expect(screen.getByRole('heading', { level: 3, name: 'Titre de section' })).toBeInTheDocument();
    expect(screen.getByText('Description détaillée')).toBeInTheDocument();
  });

  it('merges custom className properly', () => {
    const { container } = render(
      <Card className="custom-class">
        <span>Test</span>
      </Card>
    );

    const card = container.firstChild as HTMLElement;
    expect(card).toHaveClass('custom-class');
    expect(card).toHaveClass('bg-surface');
  });
});

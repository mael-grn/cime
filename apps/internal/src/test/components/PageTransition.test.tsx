import { describe, it, expect } from 'vitest';
import { render, screen } from '@testing-library/react';
import { PageTransition } from '@/components/animations/PageTransition';

describe('PageTransition Component', () => {
  it('renders children wrapped in a motion container', () => {
    render(
      <PageTransition>
        <div>Contenu de la page</div>
      </PageTransition>
    );

    expect(screen.getByText('Contenu de la page')).toBeInTheDocument();
  });
});

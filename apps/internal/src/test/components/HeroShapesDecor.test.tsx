import { describe, it, expect } from 'vitest';
import { render } from '@testing-library/react';
import { HeroShapesDecor } from '@/components/animations/HeroShapesDecor';

describe('HeroShapesDecor Component', () => {
  it('renders default hero decor with aria-hidden', () => {
    const { container } = render(<HeroShapesDecor />);
    const decor = container.querySelector('[aria-hidden="true"]');
    expect(decor).toBeInTheDocument();
  });

  it('renders compact hero decor variant', () => {
    const { container } = render(<HeroShapesDecor compact />);
    const decor = container.querySelector('[aria-hidden="true"]');
    expect(decor).toBeInTheDocument();
  });
});

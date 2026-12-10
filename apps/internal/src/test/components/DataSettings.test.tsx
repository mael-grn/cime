import { describe, it, expect } from 'vitest';
import { render, screen } from '@testing-library/react';
import { DataSettings } from '@/components/settings/DataSettings';

describe('DataSettings Component', () => {
  it('renders "Fonctionnalité à venir" and does not display previous content', () => {
    render(<DataSettings />);

    expect(screen.getByText('Fonctionnalité à venir')).toBeInTheDocument();
    expect(screen.queryByText('Base de données dédiée')).not.toBeInTheDocument();
    expect(screen.queryByText('Architecture Single-Tenant')).not.toBeInTheDocument();
  });
});

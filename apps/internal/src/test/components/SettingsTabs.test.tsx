import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { SettingsTabs } from '@/components/settings/SettingsTabs';

describe('SettingsTabs Component', () => {
  it('renders the 3 required tabs: Établissement, Application, Données', () => {
    const handleTabChange = vi.fn();
    render(<SettingsTabs activeTab="etablissement" onTabChange={handleTabChange} />);

    expect(screen.getByRole('tab', { name: 'Établissement' })).toBeDefined();
    expect(screen.getByRole('tab', { name: 'Application' })).toBeDefined();
    expect(screen.getByRole('tab', { name: 'Données' })).toBeDefined();
  });

  it('marks the active tab with aria-selected=true', () => {
    const handleTabChange = vi.fn();
    render(<SettingsTabs activeTab="application" onTabChange={handleTabChange} />);

    const appTab = screen.getByRole('tab', { name: 'Application' });
    expect(appTab.getAttribute('aria-selected')).toBe('true');

    const etabTab = screen.getByRole('tab', { name: 'Établissement' });
    expect(etabTab.getAttribute('aria-selected')).toBe('false');
  });

  it('calls onTabChange with the correct id when clicked', () => {
    const handleTabChange = vi.fn();
    render(<SettingsTabs activeTab="etablissement" onTabChange={handleTabChange} />);

    const dataTab = screen.getByRole('tab', { name: 'Données' });
    fireEvent.click(dataTab);

    expect(handleTabChange).toHaveBeenCalledTimes(1);
    expect(handleTabChange).toHaveBeenCalledWith('donnees');
  });
});

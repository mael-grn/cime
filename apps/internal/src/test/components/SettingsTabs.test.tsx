import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { SettingsTabs } from '@/components/settings/SettingsTabs';

describe('SettingsTabs Component', () => {
  it('renders all 3 tabs with Application as the first tab when user is administrator', () => {
    const handleTabChange = vi.fn();
    render(<SettingsTabs activeTab="application" onTabChange={handleTabChange} isAdmin={true} />);

    const tabs = screen.getAllByRole('tab');
    expect(tabs).toHaveLength(3);
    expect(tabs[0]?.textContent).toBe('Application');
    expect(tabs[1]?.textContent).toBe('Établissement');
    expect(tabs[2]?.textContent).toBe('Données');
  });

  it('renders only the Application tab when user is not an administrator', () => {
    const handleTabChange = vi.fn();
    render(<SettingsTabs activeTab="application" onTabChange={handleTabChange} isAdmin={false} />);

    const tabs = screen.getAllByRole('tab');
    expect(tabs).toHaveLength(1);
    expect(tabs[0]?.textContent).toBe('Application');
    expect(screen.queryByRole('tab', { name: 'Établissement' })).toBeNull();
    expect(screen.queryByRole('tab', { name: 'Données' })).toBeNull();
  });

  it('marks the active tab with aria-selected=true', () => {
    const handleTabChange = vi.fn();
    render(<SettingsTabs activeTab="application" onTabChange={handleTabChange} isAdmin={true} />);

    const appTab = screen.getByRole('tab', { name: 'Application' });
    expect(appTab.getAttribute('aria-selected')).toBe('true');

    const etabTab = screen.getByRole('tab', { name: 'Établissement' });
    expect(etabTab.getAttribute('aria-selected')).toBe('false');
  });

  it('calls onTabChange with the correct id when clicked', () => {
    const handleTabChange = vi.fn();
    render(<SettingsTabs activeTab="application" onTabChange={handleTabChange} isAdmin={true} />);

    const dataTab = screen.getByRole('tab', { name: 'Données' });
    fireEvent.click(dataTab);

    expect(handleTabChange).toHaveBeenCalledTimes(1);
    expect(handleTabChange).toHaveBeenCalledWith('donnees');
  });
});

import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { Modal } from '@/components/ui/Modal';

describe('Modal Component', () => {
  it('renders modal with title and content when open', () => {
    render(
      <Modal isOpen={true} onClose={vi.fn()} title="Test Popup">
        <p>Contenu du popup</p>
      </Modal>
    );

    expect(screen.getByRole('dialog')).toBeInTheDocument();
    expect(screen.getByRole('heading', { level: 2, name: 'Test Popup' })).toBeInTheDocument();
    expect(screen.getByText('Contenu du popup')).toBeInTheDocument();
  });

  it('does NOT render a close button in the top right header', () => {
    render(
      <Modal isOpen={true} onClose={vi.fn()} title="Test Popup">
        <p>Contenu</p>
      </Modal>
    );

    // No close button in the header
    expect(screen.queryByLabelText('Fermer la boîte de dialogue')).not.toBeInTheDocument();
    expect(screen.queryByRole('button')).not.toBeInTheDocument();
  });

  it('calls onClose when clicking on the backdrop', () => {
    const handleClose = vi.fn();
    const { container } = render(
      <Modal isOpen={true} onClose={handleClose} title="Test Popup">
        <p>Contenu</p>
      </Modal>
    );

    const backdrop = container.querySelector('[aria-hidden="true"]');
    expect(backdrop).toBeInTheDocument();
    if (backdrop) {
      fireEvent.click(backdrop);
      expect(handleClose).toHaveBeenCalledTimes(1);
    }
  });

  it('calls onClose when pressing Escape key', () => {
    const handleClose = vi.fn();
    render(
      <Modal isOpen={true} onClose={handleClose} title="Test Popup">
        <p>Contenu</p>
      </Modal>
    );

    fireEvent.keyDown(document, { key: 'Escape' });
    expect(handleClose).toHaveBeenCalledTimes(1);
  });

  it('does not render anything when isOpen is false', () => {
    render(
      <Modal isOpen={false} onClose={vi.fn()} title="Test Popup">
        <p>Contenu</p>
      </Modal>
    );

    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });
});

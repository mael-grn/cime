interface BadgeProps {
  role?: string;
  isAdmin?: boolean;
  label?: string;
  variant?: 'success' | 'warning' | 'danger' | 'info';
}

/**
 * Composant d'affichage de pastille / badge respectant la charte graphique DESIGN.md.
 * Composant de présentation pur compatible Server Component (SSR).
 */
export function Badge({ role, isAdmin, label, variant }: BadgeProps) {
  let displayLabel = label || role || '';
  let colorClasses = 'bg-surface-2 text-encre';

  if (isAdmin) {
    displayLabel = label || 'Administrateur';
    colorClasses = 'bg-accent text-sur-accent';
  } else if (role) {
    switch (role) {
      case 'ADMIN':
        displayLabel = 'Administrateur';
        colorClasses = 'bg-accent text-sur-accent';
        break;
      case 'DIRECTOR':
        displayLabel = label || 'Direction';
        colorClasses = 'bg-accent text-sur-accent';
        break;
      case 'TEACHER':
        displayLabel = label || 'Enseignant';
        colorClasses = 'bg-ciel text-sur-ciel';
        break;
      case 'COOK':
        displayLabel = label || 'Cuisinier';
        colorClasses = 'bg-peche text-sur-peche';
        break;
      case 'SECRETARY':
        displayLabel = label || 'Secrétaire';
        colorClasses = 'bg-citron text-sur-citron';
        break;
      case 'SUPERVISOR':
        displayLabel = label || 'Vie scolaire';
        colorClasses = 'bg-ciel text-sur-ciel';
        break;
      case 'STUDENT':
        displayLabel = label || 'Élève';
        colorClasses = 'bg-menthe text-sur-menthe';
        break;
      case 'STAFF':
        displayLabel = label || 'Personnel';
        colorClasses = 'bg-peche text-sur-peche';
        break;
      default:
        displayLabel = label || role;
        colorClasses = 'bg-surface-2 text-encre';
        break;
    }
  } else if (variant) {
    switch (variant) {
      case 'success':
        colorClasses = 'bg-menthe text-sur-menthe';
        break;
      case 'danger':
        colorClasses = 'bg-rose text-sur-rose';
        break;
      case 'warning':
        colorClasses = 'bg-citron text-sur-citron';
        break;
      case 'info':
        colorClasses = 'bg-ciel text-sur-ciel';
        break;
    }
  }

  return (
    <span
      className={`inline-flex items-center px-3 py-1 rounded-full text-mini font-bold font-texte ${colorClasses}`}
    >
      {displayLabel}
    </span>
  );
}

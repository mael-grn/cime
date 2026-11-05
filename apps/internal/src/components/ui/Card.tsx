import type { ReactNode } from "react";

export interface CardProps {
  children: ReactNode;
  className?: string;
  title?: string;
  subtitle?: string;
  headerAction?: ReactNode;
}

export function Card({
  children,
  className = "",
  title,
  subtitle,
  headerAction,
}: CardProps) {
  const hasHeader = Boolean(title || subtitle || headerAction);

  return (
    <div
      className={`bg-surface rounded-xl p-7 flex flex-col gap-5 ${className}`}
    >
      {hasHeader && (
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
          {(title || subtitle) && (
            <div className="flex flex-col gap-1">
              {title && (
                <h3 className="font-titre text-carte text-encre">{title}</h3>
              )}
              {subtitle && <p className="text-corps text-encre-2">{subtitle}</p>}
            </div>
          )}
          {headerAction && (
            <div className="w-full sm:w-auto shrink-0 flex items-center justify-end">
              {headerAction}
            </div>
          )}
        </div>
      )}
      {children}
    </div>
  );
}

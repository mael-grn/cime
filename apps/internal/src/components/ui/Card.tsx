import type { ReactNode } from "react";

export interface CardProps {
  children: ReactNode;
  className?: string;
  title?: string;
  subtitle?: string;
}

export function Card({ children, className = "", title, subtitle }: CardProps) {
  return (
    <div
      className={`bg-surface rounded-xl ring-2 ring-inset ring-trait p-7 flex flex-col gap-5 ${className}`}
    >
      {(title || subtitle) && (
        <div className="flex flex-col gap-1">
          {title && (
            <h3 className="font-titre text-carte text-encre">{title}</h3>
          )}
          {subtitle && <p className="text-corps text-encre-2">{subtitle}</p>}
        </div>
      )}
      {children}
    </div>
  );
}

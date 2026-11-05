"use client";

import { motion } from "framer-motion";
import type { ReactNode } from "react";

export interface ButtonProps {
  children: ReactNode;
  variant?: "primary" | "secondary" | "danger" | "outline" | "tonal";
  type?: "button" | "submit" | "reset";
  onClick?: () => void;
  disabled?: boolean;
  className?: string;
}

export function Button({
  children,
  variant = "primary",
  type = "button",
  onClick,
  disabled = false,
  className = "",
}: ButtonProps) {
  const baseClasses =
    "group inline-flex items-center justify-center gap-2 h-12 px-6 rounded-full font-texte text-bouton cursor-pointer disabled:bg-surface-2 disabled:text-encre-2 disabled:cursor-not-allowed disabled:scale-100 disabled:rounded-full outline-none focus-visible:ring-2 focus-visible:ring-primaire";

  const variantClasses = {
    primary: "bg-primaire text-sur-primaire",
    secondary: "bg-surface-2 text-encre",
    tonal: "bg-lilas text-sur-lilas",
    danger: "bg-rose text-sur-rose",
    outline:
      "bg-transparent text-primaire ring-2 ring-inset ring-trait hover:ring-primaire",
  }[variant];

  return (
    <motion.button
      type={type}
      onClick={onClick}
      disabled={disabled}
      whileHover={disabled ? undefined : { scale: 1.02, borderRadius: "1rem" }}
      whileTap={disabled ? undefined : { scale: 0.94, borderRadius: "0.75rem" }}
      transition={{ type: "spring", stiffness: 400, damping: 25 }}
      className={`${baseClasses} ${variantClasses} ${className}`}
    >
      {children}
    </motion.button>
  );
}

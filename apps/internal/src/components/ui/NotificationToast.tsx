'use client';

import { useEffect, useState, useRef, useCallback } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { forme, formeAleatoireMaterial3, type NomForme } from '@/utils/formes';

export type NotificationVariant = 'success' | 'error' | 'warning' | 'info';

export interface NotificationItem {
  id: string;
  message: string;
  variant?: NotificationVariant;
  duration?: number;
  title?: string;
  shape?: NomForme;
}

type NotificationListener = (items: NotificationItem[]) => void;

let activeNotifications: NotificationItem[] = [];
const listeners = new Set<NotificationListener>();

function notifyListeners() {
  const current = [...activeNotifications];
  listeners.forEach((listener) => {
    try {
      listener(current);
    } catch (e) {
      console.error('Erreur listener notification:', e);
    }
  });
}

/**
 * Gestionnaire global de notifications toast en bas à droite.
 */
export const notify = {
  show(item: Omit<NotificationItem, 'id'> & { id?: string }): string {
    const id = item.id || `notif-${Date.now()}-${Math.random().toString(36).substring(2, 9)}`;
    const newItem: NotificationItem = {
      id,
      variant: item.variant || 'info',
      duration: item.duration ?? 4500,
      message: item.message,
      title: item.title,
      shape: item.shape,
    };
    activeNotifications = [...activeNotifications, newItem];
    notifyListeners();
    return id;
  },

  success(message: string, duration?: number): string {
    return notify.show({ message, variant: 'success', duration });
  },

  error(message: string, duration?: number): string {
    return notify.show({ message, variant: 'error', duration });
  },

  warning(message: string, duration?: number): string {
    return notify.show({ message, variant: 'warning', duration });
  },

  info(message: string, duration?: number): string {
    return notify.show({ message, variant: 'info', duration });
  },

  dismiss(id: string) {
    activeNotifications = activeNotifications.filter((n) => n.id !== id);
    notifyListeners();
  },

  clearAll() {
    activeNotifications = [];
    notifyListeners();
  },

  subscribe(listener: NotificationListener): () => void {
    listeners.add(listener);
    listener([...activeNotifications]);
    return () => {
      listeners.delete(listener);
    };
  },
};

/**
 * Hook d'accès aux notifications toast.
 */
export function useNotification() {
  return notify;
}

interface NotificationToastProps {
  item: NotificationItem;
  onDismiss: (id: string) => void;
}

interface VariantShapeConfig {
  enterShape: NomForme;
  restShape: NomForme;
  exitShape: NomForme;
  shapeFill: string;
  iconColor: string;
}

const VARIANT_CONFIG: Record<
  NotificationVariant,
  {
    classes: string;
    role: 'status' | 'alert';
    ariaLive: 'polite' | 'assertive';
    shapes: VariantShapeConfig;
    icon: (className: string) => React.ReactNode;
  }
> = {
  success: {
    classes: 'bg-menthe text-sur-menthe',
    role: 'status',
    ariaLive: 'polite',
    shapes: {
      enterShape: 'cercle',
      restShape: 'trefle',
      exitShape: 'cookie7',
      shapeFill: 'fill-sur-menthe',
      iconColor: 'text-menthe',
    },
    icon: (className: string) => (
      <svg
        className={className}
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        strokeWidth="2.8"
        strokeLinecap="round"
        strokeLinejoin="round"
        aria-hidden="true"
      >
        <path d="M20 6L9 17l-5-5" />
      </svg>
    ),
  },
  error: {
    classes: 'bg-rose text-sur-rose',
    role: 'alert',
    ariaLive: 'assertive',
    shapes: {
      enterShape: 'cercle',
      restShape: 'soleil',
      exitShape: 'cookie4',
      shapeFill: 'fill-sur-rose',
      iconColor: 'text-rose',
    },
    icon: (className: string) => (
      <svg
        className={className}
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        strokeWidth="2.8"
        strokeLinecap="round"
        strokeLinejoin="round"
        aria-hidden="true"
      >
        <circle cx="12" cy="12" r="10" />
        <line x1="12" y1="8" x2="12" y2="12" />
        <line x1="12" y1="16" x2="12.01" y2="16" />
      </svg>
    ),
  },
  warning: {
    classes: 'bg-citron text-sur-citron',
    role: 'alert',
    ariaLive: 'assertive',
    shapes: {
      enterShape: 'cercle',
      restShape: 'triangle',
      exitShape: 'pentagone',
      shapeFill: 'fill-sur-citron',
      iconColor: 'text-citron',
    },
    icon: (className: string) => (
      <svg
        className={className}
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        strokeWidth="2.8"
        strokeLinecap="round"
        strokeLinejoin="round"
        aria-hidden="true"
      >
        <path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z" />
        <line x1="12" y1="9" x2="12" y2="13" />
        <line x1="12" y1="17" x2="12.01" y2="17" />
      </svg>
    ),
  },
  info: {
    classes: 'bg-ciel text-sur-ciel',
    role: 'status',
    ariaLive: 'polite',
    shapes: {
      enterShape: 'cercle',
      restShape: 'pentagone',
      exitShape: 'cookie9',
      shapeFill: 'fill-sur-ciel',
      iconColor: 'text-ciel',
    },
    icon: (className: string) => (
      <svg
        className={className}
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        strokeWidth="2.8"
        strokeLinecap="round"
        strokeLinejoin="round"
        aria-hidden="true"
      >
        <circle cx="12" cy="12" r="10" />
        <line x1="12" y1="16" x2="12" y2="12" />
        <line x1="12" y1="8" x2="12.01" y2="8" />
      </svg>
    ),
  },
};

/**
 * Toast individuel sans contours, centré verticalement, avec icône dans un encadré
 * Material Expressive morphant à l'apparition et à la disparition.
 */
export function NotificationToast({ item, onDismiss }: NotificationToastProps) {
  const variant = item.variant || 'info';
  const config = VARIANT_CONFIG[variant];

  // Pour le succès (le check), la forme Material 3 est aléatoire parmi toutes celles possibles
  const [shapes] = useState<{
    enterShape: NomForme;
    restShape: NomForme;
    exitShape: NomForme;
  }>(() => {
    if (item.shape) {
      return {
        enterShape: 'cercle',
        restShape: item.shape,
        exitShape: formeAleatoireMaterial3(item.shape),
      };
    }
    if (variant === 'success') {
      const randomRest = formeAleatoireMaterial3();
      return {
        enterShape: 'cercle',
        restShape: randomRest,
        exitShape: formeAleatoireMaterial3(randomRest),
      };
    }
    return {
      enterShape: config.shapes.enterShape,
      restShape: config.shapes.restShape,
      exitShape: config.shapes.exitShape,
    };
  });

  const timerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const startTimeRef = useRef<number>(Date.now());
  const remainingRef = useRef<number>(item.duration ?? 4500);

  const startTimer = useCallback(() => {
    if (item.duration === 0 || item.duration === Infinity) return;
    startTimeRef.current = Date.now();
    timerRef.current = setTimeout(() => {
      onDismiss(item.id);
    }, remainingRef.current);
  }, [item.duration, item.id, onDismiss]);

  const pauseTimer = useCallback(() => {
    if (timerRef.current) {
      clearTimeout(timerRef.current);
      timerRef.current = null;
      const elapsed = Date.now() - startTimeRef.current;
      remainingRef.current = Math.max(500, remainingRef.current - elapsed);
    }
  }, []);

  useEffect(() => {
    startTimer();
    return () => {
      if (timerRef.current) {
        clearTimeout(timerRef.current);
      }
    };
  }, [startTimer]);

  const enterPath = forme(shapes.enterShape);
  const restPath = forme(shapes.restShape);
  const exitPath = forme(shapes.exitShape);

  return (
    <motion.div
      layout
      initial={{ opacity: 0, y: 32, scale: 0.9, x: 24 }}
      animate={{ opacity: 1, y: 0, scale: 1, x: 0 }}
      exit={{
        opacity: 0,
        scale: 0.85,
        x: 80,
        transition: {
          duration: 0.38,
          ease: [0.32, 0.72, 0, 1],
        },
      }}
      transition={{
        type: 'spring',
        stiffness: 360,
        damping: 25,
        mass: 0.85,
      }}
      onMouseEnter={pauseTimer}
      onMouseLeave={startTimer}
      role={config.role}
      aria-live={config.ariaLive}
      className={`pointer-events-auto flex items-center gap-3.5 p-4 rounded-xl shadow-none font-texte text-corps ${config.classes}`}
    >
      {/* Encadré Material Expressive avec morphing d'arrière-plan */}
      <div className="relative size-11 shrink-0 flex items-center justify-center">
        <svg
          viewBox="0 0 100 100"
          className="absolute inset-0 size-full pointer-events-none"
          aria-hidden="true"
        >
          <motion.path
            d={restPath}
            initial={{ d: enterPath, scale: 0.35, rotate: -45 }}
            animate={{ d: restPath, scale: 1, rotate: 0 }}
            exit={{
              d: exitPath,
              scale: 0.25,
              rotate: 60,
              transition: {
                duration: 0.35,
                ease: [0.32, 0.72, 0, 1],
              },
            }}
            style={{ transformOrigin: '50px 50px' }}
            transition={{
              type: 'spring',
              stiffness: 340,
              damping: 22,
              mass: 0.8,
            }}
            className={config.shapes.shapeFill}
          />
        </svg>

        {/* Icône centrée avec apparition en pop dynamique */}
        <motion.div
          initial={{ scale: 0, opacity: 0, rotate: -25 }}
          animate={{ scale: 1, opacity: 1, rotate: 0 }}
          exit={{
            scale: 0,
            opacity: 0,
            rotate: 25,
            transition: {
              duration: 0.28,
              ease: [0.32, 0.72, 0, 1],
            },
          }}
          transition={{
            type: 'spring',
            stiffness: 420,
            damping: 22,
            delay: 0.05,
          }}
          className={`relative z-10 flex items-center justify-center ${config.shapes.iconColor}`}
        >
          {config.icon('size-5')}
        </motion.div>
      </div>

      {/* Texte centré verticalement */}
      <div className="flex-1 min-w-0 flex flex-col justify-center">
        {item.title && (
          <p className="font-titre text-etiquette font-extrabold tracking-wide mb-0.5">
            {item.title}
          </p>
        )}
        <p className="font-bold select-none leading-snug">{item.message}</p>
      </div>

      {/* Bouton de fermeture dismissible */}
      <motion.button
        type="button"
        onClick={() => onDismiss(item.id)}
        whileHover={{ opacity: 1, scale: 1.08 }}
        whileTap={{ scale: 0.9 }}
        aria-label="Fermer la notification"
        className="shrink-0 size-8 rounded-full flex items-center justify-center cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire opacity-75"
      >
        <svg
          className="size-4"
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          strokeWidth="2.5"
          strokeLinecap="round"
          strokeLinejoin="round"
          aria-hidden="true"
        >
          <line x1="18" y1="6" x2="6" y2="18" />
          <line x1="6" y1="6" x2="18" y2="18" />
        </svg>
      </motion.button>
    </motion.div>
  );
}

/**
 * Conteneur flottant affichant les notifications en bas à droite de l'écran.
 * Conserve AnimatePresence monté afin que les animations de disparition (exit)
 * puissent se jouer complètement avant le démontage du DOM.
 */
export function NotificationContainer() {
  const [items, setItems] = useState<NotificationItem[]>([]);

  useEffect(() => {
    const unsubscribe = notify.subscribe((newItems) => {
      setItems(newItems);
    });

    return () => {
      unsubscribe();
    };
  }, []);

  return (
    <aside
      aria-label="Notifications"
      className="fixed bottom-6 right-6 z-50 flex flex-col gap-3 pointer-events-none max-w-sm w-full px-4 sm:px-0"
    >
      <AnimatePresence mode="popLayout">
        {items.map((item) => (
          <NotificationToast
            key={item.id}
            item={item}
            onDismiss={notify.dismiss}
          />
        ))}
      </AnimatePresence>
    </aside>
  );
}

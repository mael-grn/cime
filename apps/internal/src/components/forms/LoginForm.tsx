"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { motion, AnimatePresence } from "framer-motion";
import { userService } from "@/services/UserService";

export function LoginForm() {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [isLoading, setIsLoading] = useState(false);

  const handleSubmit = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    setError(null);
    setIsLoading(true);

    try {
      await userService.login({ email, password });
      router.push("/secure");
      router.refresh();
    } catch (err) {
      if (err instanceof Error) {
        setError(err.message);
      } else {
        setError("Identifiants incorrects.");
      }
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <motion.div
      initial={{ opacity: 0, scale: 0.96, y: 16 }}
      animate={{ opacity: 1, scale: 1, y: 0 }}
      transition={{ type: "spring", stiffness: 350, damping: 26 }}
      className="w-full max-w-md bg-surface p-8 md:p-10 rounded-xl ring-2 ring-inset ring-trait"
    >
      <h1 className="font-titre text-section text-encre mb-8">Connexion</h1>

      <form onSubmit={handleSubmit} className="flex flex-col gap-6" noValidate>
        <div className="flex flex-col gap-2">
          <label htmlFor="email" className="text-etiquette text-encre-2">
            Email
          </label>
          <input
            id="email"
            type="email"
            autoComplete="username"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            disabled={isLoading}
            required
            aria-invalid={!!error}
            className="h-14 px-5 rounded-champ bg-surface-2 text-corps-l font-bold text-encre outline-none placeholder:text-encre-2 focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire aria-invalid:bg-rose aria-invalid:ring-2 aria-invalid:ring-inset aria-invalid:ring-sur-rose"
          />
        </div>

        <div className="flex flex-col gap-2">
          <label htmlFor="password" className="text-etiquette text-encre-2">
            Mot de passe
          </label>
          <input
            id="password"
            type="password"
            autoComplete="current-password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            disabled={isLoading}
            required
            aria-invalid={!!error}
            className="h-14 px-5 rounded-champ bg-surface-2 text-corps-l font-bold text-encre outline-none placeholder:text-encre-2 focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire aria-invalid:bg-rose aria-invalid:ring-2 aria-invalid:ring-inset aria-invalid:ring-sur-rose"
          />
        </div>

        <AnimatePresence mode="wait">
          {error && (
            <motion.div
              initial={{ opacity: 0, y: -6 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -6 }}
              transition={{ duration: 0.2 }}
              className="p-4 rounded-m bg-rose text-sur-rose text-mini font-bold"
              role="alert"
            >
              {error}
            </motion.div>
          )}
        </AnimatePresence>

        <motion.button
          type="submit"
          disabled={isLoading}
          whileHover={
            isLoading ? undefined : { scale: 1.02, borderRadius: "1rem" }
          }
          whileTap={
            isLoading ? undefined : { scale: 0.94, borderRadius: "0.75rem" }
          }
          transition={{ type: "spring", stiffness: 400, damping: 25 }}
          className="group inline-flex items-center justify-center h-14 px-6 rounded-full font-texte text-bouton bg-primaire text-sur-primaire cursor-pointer disabled:bg-surface-2 disabled:text-encre-2 disabled:cursor-not-allowed outline-none focus-visible:ring-2 focus-visible:ring-primaire w-full mt-2"
        >
          Connexion
        </motion.button>
      </form>
    </motion.div>
  );
}

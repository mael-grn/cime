"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { motion } from "framer-motion";
import { userService } from "@/services/UserService";
import { Button } from "@/components/ui/Button";
import { Input } from "@/components/ui/Input";
import { notify, NotificationContainer } from "@/components/ui/NotificationToast";

export function LoginForm() {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [hasError, setHasError] = useState(false);
  const [isLoading, setIsLoading] = useState(false);

  const handleSubmit = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    setHasError(false);
    setIsLoading(true);

    try {
      await userService.login({ email, password });
      router.push("/secure");
      router.refresh();
    } catch (err) {
      setHasError(true);
      const msg = err instanceof Error ? err.message : "Identifiants incorrects.";
      notify.error(msg);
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
        <Input
          id="email"
          label="Email"
          type="email"
          autoComplete="username"
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          disabled={isLoading}
          required
          aria-invalid={hasError}
          sizeVariant="lg"
        />

        <Input
          id="password"
          label="Mot de passe"
          type="password"
          autoComplete="current-password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          disabled={isLoading}
          required
          aria-invalid={hasError}
          sizeVariant="lg"
        />

        <Button
          type="submit"
          size="lg"
          disabled={isLoading}
          className="w-full mt-2"
        >
          {isLoading ? "Connexion..." : "Connexion"}
        </Button>
      </form>

      <NotificationContainer />
    </motion.div>
  );
}

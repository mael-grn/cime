'use client';

import { useState, useMemo, type FormEvent } from 'react';
import Link from 'next/link';
import { motion, AnimatePresence } from 'framer-motion';
import { ArrowLeft, Mail, Phone, Users, Pencil, X, Check, GraduationCap } from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { forme } from '@/utils/formes';
import { HeroShapesDecor } from '@/components/animations/HeroShapesDecor';
import { notify } from '@/components/ui/NotificationToast';
import { guardianService, type GuardianWithStudentsDTO } from '@/services/GuardianService';
import { RELATIONSHIP_LABELS, type GuardianRelationship } from '@/models/Student';

export interface GuardianDetailClientProps {
  initialGuardian: GuardianWithStudentsDTO;
  canEdit?: boolean;
}

export function GuardianDetailClient({ initialGuardian, canEdit = true }: GuardianDetailClientProps) {
  const [guardian, setGuardian] = useState<GuardianWithStudentsDTO>(initialGuardian);
  const [isEditing, setIsEditing] = useState(false);
  const [firstName, setFirstName] = useState(initialGuardian.firstName);
  const [lastName, setLastName] = useState(initialGuardian.lastName);
  const [email, setEmail] = useState(initialGuardian.email);
  const [phone, setPhone] = useState(initialGuardian.phone || '');
  const [isSaving, setIsSaving] = useState(false);

  // Détection des modifications pour activer/désactiver le bouton Enregistrer
  const isDirty = useMemo(() => {
    return (
      firstName.trim() !== guardian.firstName ||
      lastName.trim() !== guardian.lastName ||
      email.trim().toLowerCase() !== guardian.email.toLowerCase() ||
      phone.trim() !== (guardian.phone || '')
    );
  }, [firstName, lastName, email, phone, guardian]);

  const handleCancel = () => {
    setFirstName(guardian.firstName);
    setLastName(guardian.lastName);
    setEmail(guardian.email);
    setPhone(guardian.phone || '');
    setIsEditing(false);
  };

  const handleSave = async (e?: FormEvent) => {
    if (e) {
      e.preventDefault();
    }

    if (!firstName.trim()) {
      notify.warning('Le prénom est obligatoire.');
      return;
    }
    if (!lastName.trim()) {
      notify.warning('Le nom est obligatoire.');
      return;
    }
    if (!email.trim() || !email.includes('@')) {
      notify.warning('Adresse email invalide.');
      return;
    }

    setIsSaving(true);
    try {
      const updated = await guardianService.updateGuardian(guardian.id, {
        firstName: firstName.trim(),
        lastName: lastName.trim(),
        email: email.trim().toLowerCase(),
        phone: phone.trim() || null,
      });

      setGuardian((prev) => ({
        ...prev,
        ...updated,
        fullName: updated.fullName,
        initials: updated.initials,
      }));
      setIsEditing(false);
      notify.success('Responsable légal mis à jour avec succès.');
    } catch (error) {
      const msg = error instanceof Error ? error.message : 'Échec de la mise à jour.';
      notify.error(msg);
    } finally {
      setIsSaving(false);
    }
  };

  return (
    <div className="w-full flex flex-col gap-8">
      {/* Barre supérieure : Bouton retour à gauche, Bouton Édition / Actions à droite */}
      <div className="flex items-center justify-between gap-4">
        <Link
          href="/secure/parents"
          aria-label="Retour à la liste des parents"
          className="inline-flex items-center gap-2 font-texte text-corps font-bold text-encre-2 hover:text-encre cursor-pointer outline-none group"
        >
          <ArrowLeft className="size-5 transition-transform group-hover:-translate-x-1" />
          <span>Tous les responsables</span>
        </Link>

        {/* Bouton d'édition ou Annuler/Valider réservé aux administrateurs */}
        {canEdit && (
          <div className="flex items-center gap-2.5">
            <AnimatePresence mode="wait" initial={false}>
              {!isEditing ? (
                <motion.div
                  key="edit-trigger"
                  initial={{ opacity: 0, scale: 0.95 }}
                  animate={{ opacity: 1, scale: 1 }}
                  exit={{ opacity: 0, scale: 0.95 }}
                  transition={{ type: 'spring', stiffness: 450, damping: 25 }}
                >
                  <Button
                    type="button"
                    variant="secondary"
                    onClick={() => setIsEditing(true)}
                    className="gap-2"
                  >
                    <Pencil className="size-4" />
                    <span>Modifier</span>
                  </Button>
                </motion.div>
              ) : (
                <motion.div
                  key="edit-actions"
                  initial={{ opacity: 0, scale: 0.95 }}
                  animate={{ opacity: 1, scale: 1 }}
                  exit={{ opacity: 0, scale: 0.95 }}
                  transition={{ type: 'spring', stiffness: 450, damping: 25 }}
                  className="flex items-center gap-2.5"
                >
                  <Button
                    type="button"
                    variant="secondary"
                    onClick={handleCancel}
                    disabled={isSaving}
                    className="gap-1.5"
                  >
                    <X className="size-4" />
                    <span>Annuler</span>
                  </Button>

                  <Button
                    type="button"
                    variant="primary"
                    onClick={handleSave}
                    disabled={!isDirty || isSaving}
                    className="gap-1.5"
                  >
                    <Check className="size-4" />
                    <span>{isSaving ? 'Enregistrement...' : 'Valider'}</span>
                  </Button>
                </motion.div>
              )}
            </AnimatePresence>
          </div>
        )}
      </div>

      {/* En-tête Hero du responsable légal avec forme organique décorative */}
      <section className="relative overflow-hidden rounded-2xl bg-surface p-6 sm:p-8 flex flex-col md:flex-row items-center gap-6 md:gap-8 border border-trait/50 shadow-soft">
        <HeroShapesDecor />

        {/* Avatar du responsable légal */}
        <div className="relative size-28 sm:size-36 md:size-40 shrink-0 flex items-center justify-center z-10">
          <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-accent">
            <path d={forme('cookie4')} />
          </svg>
          <span className="relative font-titre text-titre sm:text-affiche font-extrabold text-sur-accent select-none">
            {guardian.initials}
          </span>
        </div>

        {/* Informations d'identité */}
        <div className="flex flex-col items-center md:items-start text-center md:text-left min-w-0 z-10 flex-1">
          <span className="font-texte text-etiquette font-extrabold uppercase tracking-widest text-accent mb-1.5">
            Responsable légal
          </span>

          <h1 className="font-titre text-titre md:text-affiche font-extrabold text-encre truncate max-w-full">
            {guardian.fullName}
          </h1>

          <div className="flex flex-wrap items-center justify-center md:justify-start gap-4 font-texte text-corps font-bold text-encre-2 mt-2">
            <div className="inline-flex items-center gap-1.5">
              <Mail className="size-4 text-encre-2" />
              <span>{guardian.email}</span>
            </div>
            {guardian.phone && (
              <div className="inline-flex items-center gap-1.5">
                <Phone className="size-4 text-encre-2" />
                <span>{guardian.phone}</span>
              </div>
            )}
            <div className="inline-flex items-center gap-1.5">
              <Users className="size-4 text-encre-2" />
              <span>
                {guardian.students.length} élève{guardian.students.length > 1 ? 's' : ''} rattaché{guardian.students.length > 1 ? 's' : ''}
              </span>
            </div>
          </div>
        </div>
      </section>

      {/* Section des détails et formulaire d'édition */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Colonne 1 : Coordonnées du responsable */}
        <section className="rounded-2xl bg-surface p-6 sm:p-7 border border-trait/50 flex flex-col gap-5">
          <h2 className="font-titre text-section font-extrabold text-encre">
            Informations du responsable
          </h2>

          <div className="flex flex-col gap-4">
            {/* Prénom */}
            <div className="flex flex-col gap-1.5">
              <span className="font-texte text-etiquette font-bold text-encre-2">Prénom</span>
              <AnimatePresence mode="wait" initial={false}>
                {!isEditing ? (
                  <motion.p
                    key="read-fn"
                    initial={{ opacity: 0, y: 3 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -3 }}
                    className="font-texte text-corps font-bold text-encre py-1"
                  >
                    {guardian.firstName}
                  </motion.p>
                ) : (
                  <motion.div
                    key="edit-fn"
                    initial={{ opacity: 0, y: 3 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -3 }}
                  >
                    <Input
                      value={firstName}
                      onChange={(e) => setFirstName(e.target.value)}
                      disabled={isSaving}
                      placeholder="Prénom"
                    />
                  </motion.div>
                )}
              </AnimatePresence>
            </div>

            {/* Nom */}
            <div className="flex flex-col gap-1.5">
              <span className="font-texte text-etiquette font-bold text-encre-2">Nom de famille</span>
              <AnimatePresence mode="wait" initial={false}>
                {!isEditing ? (
                  <motion.p
                    key="read-ln"
                    initial={{ opacity: 0, y: 3 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -3 }}
                    className="font-texte text-corps font-bold text-encre py-1"
                  >
                    {guardian.lastName}
                  </motion.p>
                ) : (
                  <motion.div
                    key="edit-ln"
                    initial={{ opacity: 0, y: 3 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -3 }}
                  >
                    <Input
                      value={lastName}
                      onChange={(e) => setLastName(e.target.value)}
                      disabled={isSaving}
                      placeholder="Nom de famille"
                    />
                  </motion.div>
                )}
              </AnimatePresence>
            </div>

            {/* Email */}
            <div className="flex flex-col gap-1.5">
              <span className="font-texte text-etiquette font-bold text-encre-2">Adresse email</span>
              <AnimatePresence mode="wait" initial={false}>
                {!isEditing ? (
                  <motion.p
                    key="read-email"
                    initial={{ opacity: 0, y: 3 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -3 }}
                    className="font-texte text-corps font-bold text-encre py-1"
                  >
                    {guardian.email}
                  </motion.p>
                ) : (
                  <motion.div
                    key="edit-email"
                    initial={{ opacity: 0, y: 3 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -3 }}
                  >
                    <Input
                      type="email"
                      value={email}
                      onChange={(e) => setEmail(e.target.value)}
                      disabled={isSaving}
                      placeholder="Adresse email"
                    />
                  </motion.div>
                )}
              </AnimatePresence>
            </div>

            {/* Téléphone */}
            <div className="flex flex-col gap-1.5">
              <span className="font-texte text-etiquette font-bold text-encre-2">Numéro de téléphone</span>
              <AnimatePresence mode="wait" initial={false}>
                {!isEditing ? (
                  <motion.p
                    key="read-phone"
                    initial={{ opacity: 0, y: 3 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -3 }}
                    className="font-texte text-corps font-bold text-encre py-1"
                  >
                    {guardian.phone || 'Non renseigné'}
                  </motion.p>
                ) : (
                  <motion.div
                    key="edit-phone"
                    initial={{ opacity: 0, y: 3 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -3 }}
                  >
                    <Input
                      type="tel"
                      value={phone}
                      onChange={(e) => setPhone(e.target.value)}
                      disabled={isSaving}
                      placeholder="Numéro de téléphone (optionnel)"
                    />
                  </motion.div>
                )}
              </AnimatePresence>
            </div>
          </div>
        </section>

        {/* Colonne 2 : Élèves rattachés */}
        <section className="rounded-2xl bg-surface p-6 sm:p-7 border border-trait/50 flex flex-col gap-5">
          <div className="flex items-center justify-between">
            <h2 className="font-titre text-section font-extrabold text-encre">
              Élèves rattachés
            </h2>
            <span className="text-etiquette font-bold text-encre-2">
              {guardian.students.length} élève{guardian.students.length > 1 ? 's' : ''}
            </span>
          </div>

          {guardian.students.length === 0 ? (
            <div className="p-8 text-center rounded-xl bg-surface-2 flex flex-col items-center gap-2">
              <GraduationCap className="size-8 text-encre-2" />
              <p className="font-texte text-corps font-bold text-encre">
                Aucun élève rattaché pour le moment.
              </p>
              <p className="font-texte text-etiquette text-encre-2">
                Vous pouvez associer ce responsable depuis la fiche d’un élève.
              </p>
            </div>
          ) : (
            <div className="flex flex-col gap-3">
              {guardian.students.map((link) => {
                const relationLabel =
                  RELATIONSHIP_LABELS[link.relationship as GuardianRelationship] ||
                  link.relationshipCustom ||
                  link.relationship;

                return (
                  <Link
                    key={link.studentId}
                    href={`/secure/eleves/${link.studentId}`}
                    className="p-4 rounded-xl bg-surface-2 hover:bg-surface-3 transition-colors flex items-center justify-between gap-4 group cursor-pointer outline-none"
                  >
                    <div className="flex items-center gap-3 min-w-0">
                      <div className="relative size-10 shrink-0 flex items-center justify-center">
                        <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-menthe">
                          <path d={forme('cookie9')} />
                        </svg>
                        <span className="relative font-titre text-etiquette font-extrabold text-sur-menthe select-none">
                          {link.firstName.charAt(0)}{link.lastName.charAt(0)}
                        </span>
                      </div>
                      <div className="flex flex-col min-w-0">
                        <span className="font-titre text-corps font-extrabold text-encre truncate group-hover:text-primaire transition-colors">
                          {link.fullName}
                        </span>
                        <span className="font-texte text-etiquette text-encre-2">
                          Lien : {relationLabel} {link.isPrimary ? '• Responsable principal' : ''}
                        </span>
                      </div>
                    </div>

                    <ArrowLeft className="size-4 rotate-180 text-encre-2 group-hover:translate-x-1 transition-transform" />
                  </Link>
                );
              })}
            </div>
          )}
        </section>
      </div>
    </div>
  );
}

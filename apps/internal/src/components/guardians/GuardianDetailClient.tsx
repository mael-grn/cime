'use client';

import { useState, useMemo, type FormEvent } from 'react';
import Link from 'next/link';
import { motion } from 'framer-motion';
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

  // Détection des modifications pour activer/désactiver le bouton Valider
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

  const handleSubmit = async (e?: FormEvent) => {
    if (e) e.preventDefault();

    if (!canEdit) {
      notify.error('Seuls les administrateurs sont autorisés à modifier un responsable.');
      return;
    }

    if (!isDirty) return;

    if (!firstName.trim() || !lastName.trim() || !email.trim()) {
      notify.warning('Veuillez renseigner le nom, le prénom et l’email.');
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
    <div className="w-full flex flex-col gap-8 pb-12">
      {/* Barre supérieure : Bouton retour rond à gauche & Bouton(s) d'action à droite */}
      <div className="flex items-center justify-between">
        <Link
          href="/secure/parents"
          className="inline-flex items-center gap-2 font-texte text-corps font-bold text-encre-2 hover:text-encre cursor-pointer outline-none group"
        >
          <motion.div
            whileHover={{ x: -4 }}
            whileTap={{ scale: 0.94 }}
            className="size-10 rounded-full bg-surface flex items-center justify-center text-encre"
          >
            <ArrowLeft className="size-5" />
          </motion.div>
          <span>Retour aux parents</span>
        </Link>

        {/* Boutons d'action conditionnés aux droits admin avec transition fluide */}
        {canEdit && (
          <div className="flex items-center gap-2">
            {!isEditing ? (
              <motion.div
                key="btn-edit"
                initial={{ opacity: 0, scale: 0.95 }}
                animate={{ opacity: 1, scale: 1 }}
                exit={{ opacity: 0, scale: 0.95 }}
                transition={{ type: 'spring', stiffness: 450, damping: 25 }}
              >
                <Button
                  type="button"
                  variant="secondary"
                  onClick={() => setIsEditing(true)}
                >
                  <Pencil className="size-4" />
                  <span>Modifier</span>
                </Button>
              </motion.div>
            ) : (
              <motion.div
                key="btn-actions"
                initial={{ opacity: 0, scale: 0.95 }}
                animate={{ opacity: 1, scale: 1 }}
                exit={{ opacity: 0, scale: 0.95 }}
                transition={{ type: 'spring', stiffness: 450, damping: 25 }}
                className="flex items-center gap-2"
              >
                <Button
                  type="button"
                  variant="secondary"
                  onClick={handleCancel}
                  disabled={isSaving}
                >
                  <X className="size-4" />
                  <span>Annuler</span>
                </Button>

                <Button
                  type="button"
                  variant="primary"
                  onClick={() => handleSubmit()}
                  disabled={!isDirty || isSaving}
                >
                  <Check className="size-4" />
                  <span>{isSaving ? 'Enregistrement...' : 'Valider'}</span>
                </Button>
              </motion.div>
            )}
          </div>
        )}
      </div>

      {/* Section bandeau colorée en haut (identité responsable et avatar agrandi, formes animées partagées) */}
      <section className="relative overflow-hidden p-6 md:p-7 rounded-xxl max-md:rounded-xl bg-accent text-sur-accent flex flex-col sm:flex-row sm:items-center justify-between gap-6">
        <div className="relative z-10 flex items-center gap-5 sm:gap-6">
          {/* Avatar du responsable : plus grand, initiales équilibrées */}
          <div className="relative size-24 sm:size-32 md:size-36 shrink-0 flex items-center justify-center">
            <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-surface">
              <path d={forme('cookie4')} />
            </svg>
            <span className="relative font-titre text-section sm:text-titre font-black text-primaire select-none tracking-tight">
              {guardian.initials}
            </span>
          </div>

          <div className="flex flex-col min-w-0 gap-1">
            <span className="font-texte text-etiquette font-extrabold uppercase tracking-widest text-sur-accent opacity-80">
              Responsable légal
            </span>
            <h1 className="font-titre text-section sm:text-titre md:text-affiche font-black text-sur-accent tracking-tight leading-tight truncate">
              {guardian.fullName}
            </h1>
            <div className="flex flex-wrap items-center gap-3 font-texte text-corps font-bold text-sur-accent opacity-90 mt-0.5">
              <div className="flex items-center gap-1.5">
                <Mail className="size-4 shrink-0" />
                <span>{guardian.email}</span>
              </div>
              {guardian.phone && (
                <div className="flex items-center gap-1.5">
                  <Phone className="size-4 shrink-0" />
                  <span>{guardian.phone}</span>
                </div>
              )}
              <div className="flex items-center gap-1.5">
                <Users className="size-4 shrink-0" />
                <span>
                  {guardian.students.length} élève{guardian.students.length > 1 ? 's' : ''} rattaché{guardian.students.length > 1 ? 's' : ''}
                </span>
              </div>
            </div>
          </div>
        </div>

        {/* Décor animé continu avec plusieurs formes M3 Expressive à droite (composant partagé HeroShapesDecor) */}
        <HeroShapesDecor compact />
      </section>

      {/* Conteneur principal de la fiche : consultation texte ou formulaire d'édition */}
      <div className="bg-surface rounded-xl p-7 md:p-9 flex flex-col gap-8">
        <form onSubmit={handleSubmit} className="flex flex-col gap-8">
          {/* Section Coordonnées */}
          <div className="flex flex-col gap-4">
            <h2 className="font-titre text-carte font-bold text-encre">
              Informations du responsable
            </h2>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              {/* Prénom */}
              <div className="flex flex-col gap-1.5">
                <label
                  htmlFor="detail-guardian-first-name"
                  className="font-texte text-etiquette font-bold text-encre-2"
                >
                  Prénom
                </label>
                <div className="min-h-12 flex items-center">
                  {isEditing ? (
                    <motion.div
                      key="edit-first-name"
                      initial={{ opacity: 0, y: 3 }}
                      animate={{ opacity: 1, y: 0 }}
                      exit={{ opacity: 0, y: -3 }}
                      transition={{ duration: 0.15 }}
                      className="w-full"
                    >
                      <Input
                        id="detail-guardian-first-name"
                        value={firstName}
                        onChange={(e) => setFirstName(e.target.value)}
                        disabled={isSaving}
                        placeholder="Prénom"
                      />
                    </motion.div>
                  ) : (
                    <span className="font-texte text-corps font-bold text-encre">
                      {guardian.firstName}
                    </span>
                  )}
                </div>
              </div>

              {/* Nom */}
              <div className="flex flex-col gap-1.5">
                <label
                  htmlFor="detail-guardian-last-name"
                  className="font-texte text-etiquette font-bold text-encre-2"
                >
                  Nom de famille
                </label>
                <div className="min-h-12 flex items-center">
                  {isEditing ? (
                    <motion.div
                      key="edit-last-name"
                      initial={{ opacity: 0, y: 3 }}
                      animate={{ opacity: 1, y: 0 }}
                      exit={{ opacity: 0, y: -3 }}
                      transition={{ duration: 0.15 }}
                      className="w-full"
                    >
                      <Input
                        id="detail-guardian-last-name"
                        value={lastName}
                        onChange={(e) => setLastName(e.target.value)}
                        disabled={isSaving}
                        placeholder="Nom de famille"
                      />
                    </motion.div>
                  ) : (
                    <span className="font-texte text-corps font-bold text-encre">
                      {guardian.lastName}
                    </span>
                  )}
                </div>
              </div>

              {/* Email */}
              <div className="flex flex-col gap-1.5">
                <label
                  htmlFor="detail-guardian-email"
                  className="font-texte text-etiquette font-bold text-encre-2"
                >
                  Adresse email
                </label>
                <div className="min-h-12 flex items-center">
                  {isEditing ? (
                    <motion.div
                      key="edit-email"
                      initial={{ opacity: 0, y: 3 }}
                      animate={{ opacity: 1, y: 0 }}
                      exit={{ opacity: 0, y: -3 }}
                      transition={{ duration: 0.15 }}
                      className="w-full"
                    >
                      <Input
                        id="detail-guardian-email"
                        type="email"
                        value={email}
                        onChange={(e) => setEmail(e.target.value)}
                        disabled={isSaving}
                        placeholder="Adresse email"
                      />
                    </motion.div>
                  ) : (
                    <span className="font-texte text-corps font-bold text-encre">
                      {guardian.email}
                    </span>
                  )}
                </div>
              </div>

              {/* Téléphone */}
              <div className="flex flex-col gap-1.5">
                <label
                  htmlFor="detail-guardian-phone"
                  className="font-texte text-etiquette font-bold text-encre-2"
                >
                  Numéro de téléphone
                </label>
                <div className="min-h-12 flex items-center">
                  {isEditing ? (
                    <motion.div
                      key="edit-phone"
                      initial={{ opacity: 0, y: 3 }}
                      animate={{ opacity: 1, y: 0 }}
                      exit={{ opacity: 0, y: -3 }}
                      transition={{ duration: 0.15 }}
                      className="w-full"
                    >
                      <Input
                        id="detail-guardian-phone"
                        type="tel"
                        value={phone}
                        onChange={(e) => setPhone(e.target.value)}
                        disabled={isSaving}
                        placeholder="Numéro de téléphone (optionnel)"
                      />
                    </motion.div>
                  ) : (
                    <span className="font-texte text-corps font-bold text-encre">
                      {guardian.phone || 'Non renseigné'}
                    </span>
                  )}
                </div>
              </div>
            </div>
          </div>

          {/* Section Élèves rattachés */}
          <div className="flex flex-col gap-4 pt-4 border-t border-trait/50">
            <div className="flex items-center justify-between">
              <h2 className="font-titre text-carte font-bold text-encre">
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
              <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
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
                      <div className="flex items-center gap-3.5 min-w-0">
                        <div className="relative size-11 shrink-0 flex items-center justify-center">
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
                            Lien : {relationLabel} {link.isPrimary ? '• Principal' : ''}
                          </span>
                        </div>
                      </div>

                      <ArrowLeft className="size-4 rotate-180 text-encre-2 group-hover:translate-x-1 group-hover:text-encre transition-transform shrink-0" />
                    </Link>
                  );
                })}
              </div>
            )}
          </div>
        </form>
      </div>
    </div>
  );
}

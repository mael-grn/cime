'use client';

import { useState, type FormEvent } from 'react';
import { User, Mail, Phone } from 'lucide-react';
import { Modal } from '@/components/ui/Modal';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { notify } from '@/components/ui/NotificationToast';
import { guardianService } from '@/services/GuardianService';
import { type GuardianDTO } from '@/models/Guardian';

export interface AddGuardianModalProps {
  isOpen: boolean;
  onClose: () => void;
  onGuardianAdded: (newGuardian: GuardianDTO) => void;
}

export function AddGuardianModal({ isOpen, onClose, onGuardianAdded }: AddGuardianModalProps) {
  const [firstName, setFirstName] = useState('');
  const [lastName, setLastName] = useState('');
  const [email, setEmail] = useState('');
  const [phone, setPhone] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);

  const resetForm = () => {
    setFirstName('');
    setLastName('');
    setEmail('');
    setPhone('');
  };

  const handleClose = () => {
    resetForm();
    onClose();
  };

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();

    if (!firstName.trim()) {
      notify.warning('Le prénom est obligatoire.');
      return;
    }
    if (!lastName.trim()) {
      notify.warning('Le nom de famille est obligatoire.');
      return;
    }
    if (!email.trim() || !email.includes('@')) {
      notify.warning('Veuillez renseigner une adresse email valide.');
      return;
    }

    setIsSubmitting(true);
    try {
      const created = await guardianService.createGuardian({
        firstName: firstName.trim(),
        lastName: lastName.trim(),
        email: email.trim().toLowerCase(),
        phone: phone.trim() || undefined,
      });

      const dto = created.toDTO();
      onGuardianAdded(dto);
      notify.success(`Responsable légal ${dto.fullName} ajouté avec succès.`);
      handleClose();
    } catch (error) {
      const msg = error instanceof Error ? error.message : 'Échec lors de la création du responsable.';
      notify.error(msg);
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <Modal
      isOpen={isOpen}
      onClose={handleClose}
      title="Nouveau responsable légal"
      maxWidth="max-w-lg"
    >
      <form onSubmit={handleSubmit} className="flex flex-col gap-5 pt-2">
        <p className="font-texte text-corps text-encre-2">
          Renseignez l’identité et les coordonnées du responsable légal pour pouvoir le rattacher aux élèves de l’établissement.
        </p>

        {/* Champs Prénom & Nom */}
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
          <div className="flex flex-col gap-1.5">
            <label className="font-texte text-etiquette font-bold text-encre">
              Prénom *
            </label>
            <div className="relative">
              <Input
                placeholder="ex. Julie"
                value={firstName}
                onChange={(e) => setFirstName(e.target.value)}
                disabled={isSubmitting}
                className="pl-11"
              />
              <User className="size-5 absolute left-3.5 top-1/2 -translate-y-1/2 text-encre-2 pointer-events-none" />
            </div>
          </div>

          <div className="flex flex-col gap-1.5">
            <label className="font-texte text-etiquette font-bold text-encre">
              Nom *
            </label>
            <div className="relative">
              <Input
                placeholder="ex. Martin"
                value={lastName}
                onChange={(e) => setLastName(e.target.value)}
                disabled={isSubmitting}
                className="pl-11"
              />
              <User className="size-5 absolute left-3.5 top-1/2 -translate-y-1/2 text-encre-2 pointer-events-none" />
            </div>
          </div>
        </div>

        {/* Champ Email */}
        <div className="flex flex-col gap-1.5">
          <label className="font-texte text-etiquette font-bold text-encre">
            Adresse email *
          </label>
          <div className="relative">
            <Input
              type="email"
              placeholder="julie.martin@exemple.fr"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              disabled={isSubmitting}
              className="pl-11"
            />
            <Mail className="size-5 absolute left-3.5 top-1/2 -translate-y-1/2 text-encre-2 pointer-events-none" />
          </div>
        </div>

        {/* Champ Téléphone */}
        <div className="flex flex-col gap-1.5">
          <label className="font-texte text-etiquette font-bold text-encre">
            Numéro de téléphone
          </label>
          <div className="relative">
            <Input
              type="tel"
              placeholder="06 12 34 56 78"
              value={phone}
              onChange={(e) => setPhone(e.target.value)}
              disabled={isSubmitting}
              className="pl-11"
            />
            <Phone className="size-5 absolute left-3.5 top-1/2 -translate-y-1/2 text-encre-2 pointer-events-none" />
          </div>
        </div>

        {/* Boutons d'action */}
        <div className="flex items-center justify-end gap-3 pt-3 border-t border-trait/50 mt-2">
          <Button
            type="button"
            variant="secondary"
            onClick={handleClose}
            disabled={isSubmitting}
          >
            Annuler
          </Button>
          <Button
            type="submit"
            variant="primary"
            disabled={isSubmitting || !firstName.trim() || !lastName.trim() || !email.trim()}
          >
            {isSubmitting ? 'Création...' : 'Créer le responsable'}
          </Button>
        </div>
      </form>
    </Modal>
  );
}

# `main.contact_structure_administrative` — Rattachement contact ↔ structure

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle

Une ligne indique qu'un **contact** ([`main.contact`](main.contact.md)) est un interlocuteur d'une **structure administrative** ([`main.structure_administrative`](main.structure_administrative.md)). La table matérialise la relation plusieurs-à-plusieurs entre les deux : une structure a souvent plusieurs contacts (référent tableau de pilotage, dirigeant, référent de gouvernance…), et une même personne peut être contact de plusieurs structures.

Elle est alimentée par l'import des postes Conseiller numérique (`schema-idPoste.py`, rattachement de chaque référent du tableau de pilotage à sa structure) et par l'application **MIN** (ajout et retrait de contacts sur une fiche structure). Elle est lue par MIN et par l'outil d'analyse Nao, qui y a accès directement : la table ne contient que des identifiants, l'identité des contacts restant masquée par la vue `llm.contact`.

## Identité et clés

- Clé primaire : `id` (entier attribué automatiquement)
- Clés uniques : `(structure_administrative_id, contact_id)` — contrainte `contact_structure_administrative_unique` : un contact n'est rattaché qu'une fois à une même structure
- Clés étrangères :
  - `structure_administrative_id` → `main.structure_administrative.id` (mise à jour et suppression en cascade)
  - `contact_id` → `main.contact.id` (mise à jour et suppression en cascade)
- Volumétrie indicative : ~6 000 lignes, reliant ~4 380 structures et ~5 780 contacts (base dev au 2026-10-22). Environ 70 % des structures concernées ont un seul contact ; quelques-unes en ont jusqu'à six ou plus.

## Cycle de vie

- **Création** : à chaque import du fichier des postes, le référent tableau de pilotage est rattaché à la structure qui porte le même identifiant tableau de pilotage ; un rattachement déjà présent est ignoré. MIN crée un rattachement à chaque ajout de contact sur une fiche structure.
- **Mise à jour** : aucune en pratique ; un changement de structure se traduit par un retrait et un nouvel ajout.
- **Suppression** : **physique**. MIN supprime le rattachement lors du retrait d'un contact ; la suppression physique d'un contact ou d'une structure supprime ses rattachements en cascade. Comme les structures ne sont supprimées que logiquement (`deleted_at`), un rattachement peut pointer vers une structure supprimée ; à filtrer côté lecture *(aucun cas en base dev au 2026-10-22)*.
- L'import Conseiller numérique n'enlève jamais un rattachement : un référent remplacé dans le fichier source reste rattaché à la structure.

## Choix de conception

- **Table de liaison plutôt que clé étrangère sur le contact** : un même interlocuteur peut suivre plusieurs structures (réseaux, référents mutualisés) — V047.
- **Renommage lors de la refonte des structures** : la table s'appelait `main.contact_structure` et pointait vers l'ancienne table `main.structure`. Elle a été renommée et ses rattachements reportés sur les nouvelles structures administratives, les doublons créés par le regroupement par SIRET étant éliminés — V080.
- **Suppression en cascade** : un rattachement n'a pas de sens sans ses deux extrémités ; il disparaît avec elles. Aucune information propre (rôle, dates de validité) n'est portée par le lien : le rôle est porté par la fonction du contact.
- **Exposition à l'analyse** : la table ne contenant ni nom ni coordonnées, l'outil Nao la lit directement (droit de lecture `nao_ro`), sans vue intermédiaire.

## Liste des champs

Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-id) | entier | auto | Identifiant interne du rattachement |
| [`structure_administrative_id`](#structure-administrative-structure_administrative_id) | entier | **oui** | Structure concernée |
| [`contact_id`](#contact-contact_id) | entier | **oui** | Contact rattaché |
| [`created_at`](#date-du-rattachement-created_at) | horodatage | non | Date du rattachement |

### **Identifiant** — `id`
- Type : entier · Remplissage : attribué automatiquement par la base
- Alimenté par : séquence interne (héritée de l'ancienne table `main.contact_structure`)

Identifiant technique du rattachement. Sans signification métier.

*Exemple : 8231*

### **Structure administrative\*** — `structure_administrative_id`
- Type : entier · Remplissage : obligatoire
- Alimenté par : `schema-idPoste.py` (structure retrouvée par son identifiant tableau de pilotage), MIN · Lien : `main.structure_administrative.id`

Structure dont la personne est l'interlocutrice. Pensez à vérifier que la structure n'est pas supprimée (`deleted_at` vide) avant d'afficher le contact.

*Exemple : 4821*

### **Contact\*** — `contact_id`
- Type : entier · Remplissage : obligatoire
- Alimenté par : `schema-idPoste.py`, MIN · Lien : `main.contact.id`

Contact rattaché. L'identité (nom, prénom, coordonnées) est une donnée à caractère personnel lisible uniquement dans `main.contact`, avec les droits adéquats.

*Exemple : 1520*

### **Date du rattachement** — `created_at`
- Type : horodatage · Remplissage : facultatif · Défaut : date et heure d'insertion
- Alimenté par : base de données · Lien : —

Date de création du lien. Les liens repris lors de la création de la table (V047) portent la date de cette reprise (mars 2026).

*Exemple : 2026-09-15 06:12:40*

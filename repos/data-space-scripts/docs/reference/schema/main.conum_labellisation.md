# `main.conum_labellisation` — Attestation de labellisation Conseiller numérique

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle

Une ligne représente une **attestation sur l'honneur** déposée par une structure administrative à la fin du parcours de **labellisation Conseiller numérique** dans l'application **MIN** (Mon Inclusion Numérique). En cochant cette attestation, un utilisateur MIN habilité certifie, au nom de la structure, qu'elle remplit les conditions de la labellisation.

La table est écrite **exclusivement par MIN** (création de l'attestation) et lue par MIN (bandeau « structure labellisée », tableau de bord) ainsi que par l'outil d'analyse Nao, qui n'y voit que des identifiants et une date — l'identité de l'attestant restant masquée. Elle a été créée en V143 (ticket MIN #1776).

## Identité et clés

- Clé primaire : `id` (entier attribué automatiquement)
- Clés uniques : aucune — une même structure peut avoir plusieurs attestations successives
- Clés étrangères :
  - `structure_id` → `main.structure_administrative.id` (suppression interdite tant qu'une attestation existe ; mise à jour en cascade)
  - `utilisateur_id` → `min.utilisateur.id` (suppression interdite tant qu'une attestation existe ; mise à jour en cascade)
- Index : `structure_id` (lecture systématique par structure)
- Volumétrie indicative : 0 ligne en base dev au 2026-10-22 (les attestations sont déposées en production depuis MIN)

## Cycle de vie

- **Création** : une ligne par attestation, au moment où l'utilisateur valide l'attestation sur l'honneur dans MIN.
- **Mise à jour** : **jamais**. La table est en ajout seul : le compte applicatif de MIN n'a que les droits de lecture et d'insertion. Le **renouvellement** du label crée une nouvelle ligne.
- **Suppression** : jamais par l'application. Les clés étrangères empêchent aussi de supprimer physiquement une structure ou un utilisateur qui porte une attestation.
- **Label actif** : une structure est considérée comme labellisée si elle a au moins une attestation ; le label est **en cours de validité** si l'attestation la plus récente date de **moins d'un an**. Cette durée est calculée par MIN et n'est pas stockée, car elle n'est pas figée réglementairement à ce jour — V143.

## Choix de conception

- **Historique en ajout seul plutôt qu'un état sur la structure** : conserver chaque attestation trace qui a attesté et quand, et permet de recalculer le statut si la durée de validité change — V143.
- **Durée de validité non stockée** : pas de colonne « date de fin » ni « label actif » ; la règle (un an) vit dans MIN tant que le cadre métier n'est pas arrêté — V143.
- **Attestant référencé par la clé interne de MIN** : `utilisateur_id` pointe vers l'identifiant interne de l'utilisateur, jamais vers l'identifiant externe de connexion ProConnect, qui peut changer — V143.
- **Rattachement à l'entité légale** : la labellisation porte sur la structure administrative (celle qui conventionne et emploie), pas sur un lieu d'accueil ([`main.lieu_inclusion`](main.lieu_inclusion.md)).
- **Ouverture à l'analyse** : la table ne contient aucune donnée nominative ; elle est ouverte en lecture à l'outil Nao pour reconstruire les indicateurs du tableau de bord MIN — V179.

## Liste des champs

Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-id) | entier | auto | Identifiant de l'attestation |
| [`structure_id`](#structure-structure_id) | entier | **oui** | Structure labellisée |
| [`utilisateur_id`](#utilisateur-attestant-utilisateur_id) | entier | **oui** | Utilisateur MIN ayant attesté |
| [`date_attestation`](#date-de-lattestation-date_attestation) | horodatage | **oui** | Date de l'attestation |

### **Identifiant** — `id`
- Type : entier · Remplissage : attribué automatiquement par la base
- Alimenté par : séquence interne

Identifiant technique de l'attestation.

*Exemple : 312*

### **Structure\*** — `structure_id`
- Type : entier · Remplissage : obligatoire
- Alimenté par : MIN · Lien : `main.structure_administrative.id`

Structure administrative au nom de laquelle l'attestation est déposée. Le statut de labellisation d'une structure se lit en prenant la plus récente de ses attestations.

*Exemple : 4821*

### **Utilisateur attestant\*** — `utilisateur_id`
- Type : entier · Remplissage : obligatoire
- Alimenté par : MIN · Lien : `min.utilisateur.id`

Utilisateur MIN qui a validé l'attestation. L'identifiant ne permet pas, à lui seul, d'identifier la personne ; son identité (nom, adresse électronique) est une **donnée à caractère personnel** conservée dans MIN et masquée dans les vues d'analyse.

*Exemple : 1077*

### **Date de l'attestation\*** — `date_attestation`
- Type : horodatage (précision à la milliseconde, sans fuseau) · Remplissage : obligatoire
- Alimenté par : MIN · Lien : —

Date et heure auxquelles l'attestation a été validée. Point de départ de la durée de validité du label (un an, calculée par MIN).

*Exemple : 2026-09-02 14:31:07.512*

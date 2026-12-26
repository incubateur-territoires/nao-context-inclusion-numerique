# `main.ac_accompagnements_mensuels` — Accompagnements Aidants Connect par aidant et par mois

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
Une ligne donne **le nombre d'accompagnements réalisés par un aidant habilité Aidants Connect au cours d'un mois donné**. La table reconstitue une série mensuelle continue, alors que l'API Aidants Connect ne restitue qu'une fenêtre glissante des six derniers mois : en conservant chaque mois au fil des imports, l'entrepôt garde l'historique au-delà de cette fenêtre.

Elle est alimentée par l'import Aidants Connect (`aidants-connect-dag.py`). Elle est consommée par Mon Inclusion Numérique (MIN), qui en tire les volumes d'accompagnements Aidants Connect par structure, et elle est lisible par la Coop. Elle n'est pas exposée dans les API publiques.

## Identité et clés
- Clé primaire : `(aidant_connect_id, mois)`
- Clés uniques : aucune autre
- Clés étrangères : aucune contrainte déclarée. Le rattachement à la personne se fait par jointure `aidant_connect_id` = [`main.personne.aidant_connect_id`](main.personne.md#identifiant-aidants-connect-aidant_connect_id) (quelques dizaines d'aidants présents ici n'ont pas de fiche personne correspondante)
- Contrôle : `mois` doit être le premier jour d'un mois (contrainte `mois_premier_jour`)
- Volumétrie indicative : ~170 000 lignes pour ~19 000 aidants, mois de février à octobre 2026 (base dev au 2026-10-22)

## Cycle de vie
**Naissance.** À chaque import Aidants Connect, la fenêtre des six derniers mois renvoyée pour chaque aidant est dépliée en six couples (aidant, mois). Le premier élément de la fenêtre correspond au mois en cours au moment de l'import, le suivant au mois précédent, et ainsi de suite. Les mois encore inconnus sont créés.

**Mise à jour.** Les mois déjà présents sont **remplacés par la valeur la plus récente** et `fetched_at` est actualisé. Le mois en cours est donc partiel et se consolide au fil des imports ; un mois sorti de la fenêtre de l'API n'est plus modifié et sa dernière valeur connue est conservée.

**Suppression.** Aucune. La table est un historique cumulatif ; un aidant désactivé conserve ses mois passés.

Les éléments sans identifiant d'aidant sont écartés et placés en quarantaine de qualité. Règles de la source : [`aidants-connect.md`](../sources/aidants-connect.md).

## Choix de conception
- **Reconstituer l'historique côté entrepôt** : l'API n'offrant qu'une fenêtre glissante de six mois, chaque import écrit les six mois et met à jour ceux qui se recouvrent avec la valeur la plus fraîche (V126).
- **Clé naturelle (aidant, mois) sans identifiant technique** : un aidant n'a qu'un nombre par mois ; la clé composite rend l'écriture idempotente.
- **Identifiant Aidants Connect plutôt que fiche personne** : la table référence l'identifiant de la source et non `main.personne.id`, pour rester indépendante des fusions de personnes et des créations de fiches ; la jointure se fait à la lecture.
- **Mois normalisé au premier jour** : un contrôle impose le premier jour du mois, ce qui évite les doublons de date pour un même mois.

## Liste des champs
Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`aidant_connect_id`](#identifiant-de-laidant-aidant_connect_id) | entier long | oui | Identifiant de l'aidant dans Aidants Connect |
| [`mois`](#mois-mois) | date | oui | Premier jour du mois concerné |
| [`nb_accompagnements`](#nombre-daccompagnements-nb_accompagnements) | entier | oui | Nombre d'accompagnements du mois |
| [`fetched_at`](#date-de-collecte-fetched_at) | horodatage avec fuseau | oui (défaut heure courante) | Dernier import ayant écrit la ligne |

### **Identifiant de l'aidant\*** — `aidant_connect_id`
- Type : entier long · Remplissage : obligatoire
- Alimenté par : `aidants-connect-dag.py` (champ `id` de l'aidant dans l'API) · Lien : `main.personne.aidant_connect_id` (jointure, sans contrainte)

Identifiant de l'aidant dans Aidants Connect. Identifiant pseudonyme : **donnée à caractère personnel indirecte**, car il permet, par jointure avec `main.personne`, de retrouver la personne. Usage interne uniquement ; pour une diffusion, agréger par structure ou par territoire.
*Exemple : 98765 (fictif)*

### **Mois\*** — `mois`
- Type : date · Remplissage : obligatoire
- Alimenté par : calculé à l'import à partir de la position dans la fenêtre de six mois · Lien : —

Premier jour du mois auquel se rapporte le nombre d'accompagnements. Le mois en cours au moment de l'import est partiel.
*Exemple : 2026-09-01*

### **Nombre d'accompagnements\*** — `nb_accompagnements`
- Type : entier · Remplissage : obligatoire
- Alimenté par : `aidants-connect-dag.py` (fenêtre des six derniers mois renvoyée par l'API) · Lien : Aidants Connect

Nombre d'accompagnements réalisés par l'aidant pendant le mois, dernière valeur connue. Pour le mois en cours, la valeur est provisoire jusqu'à la fin du mois et aux imports suivants. Ne pas confondre avec [`main.personne.nb_accompagnements_ac`](main.personne.md#nombre-daccompagnements-aidants-connect-nb_accompagnements_ac), compteur global sans découpage mensuel.
*Exemple : 12*

### **Date de collecte\*** — `fetched_at`
- Type : horodatage avec fuseau · Remplissage : obligatoire · Défaut : heure courante
- Alimenté par : base de données à l'insertion, mis à jour à chaque remplacement de valeur · Lien : —

Date du dernier import ayant écrit ou mis à jour la ligne. Permet de savoir si la valeur d'un mois est définitive (mois sorti de la fenêtre de l'API) ou encore susceptible d'évoluer.
*Exemple : 2026-10-19 03:25:03+00*

# `main.lieu_divergences_coop` — Écarts entre le registre des lieux et la Coop (vue)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle

Cette **vue** liste, pour chaque lieu Coop encore actif dans l'application Coop, **chaque champ dont la valeur diffère** entre le registre de l'entrepôt ([`main.lieu_inclusion`](main.lieu_inclusion.md)) et la table de travail de l'application Coop (`coop.lieu_inclusion`). Une ligne = un couple (lieu, champ divergent).

Le registre fait foi pour tous, la Coop comprise (SEPT #2102, octobre 2026, [DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md)). Un écart n'est donc **pas une anomalie** : c'est en général une correction faite dans le registre en dehors de la Coop, typiquement par un gestionnaire dans MIN, que la Coop n'a pas encore reprise. L'application Coop lit cette vue pour afficher à ses médiateurs une **fenêtre d'écart** lorsqu'ils ouvrent un lieu divergent ; s'ils enregistrent, leur écriture réaligne les deux tables sur les champs écrits. Plus aucun traitement automatique ne réaligne le registre sur la Coop.

La vue est calculée à la lecture (aucune donnée stockée). Consommateurs : l'application Coop (fenêtre d'écart), les équipes de l'entrepôt (indicateur de suivi). Règles détaillées : [`cycle-de-vie-lieux-personnes.md` § 2.2 et 2.5](../regles/cycle-de-vie-lieux-personnes.md#22-le-modèle-de-vérité-décision-1724-sept-2026).

## Identité et clés

- Clé primaire : aucune (vue). Le couple (`lieu_id`, `champ`) est unique par construction.
- Clés uniques : (`lieu_id`, `champ`) *(par construction, non contraint)*
- Clés étrangères (logiques, non déclarées) :
  - `lieu_id` → `main.lieu_inclusion.id`
  - `structure_coop_id` → `coop.lieu_inclusion.id` (et `main.lieu_inclusion.structure_coop_id`)
- Volumétrie indicative : ~400 lignes portant sur ~280 lieux (base dev au 2026-10-22), dont ~400 sur les coordonnées (`contact.*`).

## Cycle de vie

La vue est recalculée à chaque lecture : une ligne apparaît dès qu'un champ diverge et disparaît dès que les deux valeurs redeviennent égales (par exemple quand un médiateur enregistre le lieu dans la Coop). Seuls les lieux non supprimés dans la Coop sont examinés ; la suppression côté registre (`deleted_at`) n'est pas un filtre.

Lecture recommandée :

- `referentiel_edited_by = 'min'` : correction MIN en attente de revue par un médiateur — situation normale ;
- divergences sur `contact.*` : stock hérité de la reconstitution du registre de septembre 2026 (V160), qui avait combiné les coordonnées venues de la Coop et de l'archive de la cartographie ;
- divergence **hors `contact.*` sur un lieu jamais modifié dans MIN** (`updated_at_min` vide dans le registre) : à investiguer, signe qu'une écriture Coop a contourné la double écriture ; plus rien ne la corrige automatiquement.

Historique : V161 (création), V166 (listes vides et valeurs absentes équivalentes), V176 (site web lu en texte ou en liste), V184 (commentaire : le registre fait foi).

## Choix de conception

- **Comparer les valeurs, pas les dates** : une réconciliation fondée sur les seules dates de mise à jour est aveugle (elle rate les changements faits sans mise à jour de date et prend pour des changements les mises à jour de date de masse). La vue compare donc les valeurs champ par champ.
- **Indicateur, pas alarme** (V184, SEPT #2102, [DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md)) : depuis que le registre fait foi, un écart est légitime par défaut. La vue sert à informer le médiateur et à suivre le volume des corrections MIN, non à déclencher une correction.
- **Normalisation avant comparaison** : liste vide et valeur absente sont équivalentes (V166) ; une chaîne vide côté Coop vaut valeur absente ; les listes sont comparées sous forme textuelle ; les courriels et sites web multiples côté Coop sont joints par `|` (V176). Sans ces règles, la vue fabriquerait de fausses divergences.
- **Une ligne par champ** : le format long (un couple lieu × champ par ligne) permet de compter et de filtrer par champ, et de présenter l'écart champ par champ au médiateur.
- **Périmètre limité aux champs descriptifs** : seuls les champs de données partagés par les deux tables sont comparés. L'adresse, le nom d'usage, le complément d'adresse, la visibilité et la suppression ne sont pas comparés *(raison à confirmer)*.

## Liste des champs

Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut). S'agissant d'une vue, aucun champ n'est contraint ; la colonne « Obligatoire » indique si la valeur est toujours présente par construction.

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`lieu_id`](#identifiant-du-lieu-lieu_id) | entier | toujours renseigné | Identifiant du lieu dans le registre |
| [`structure_coop_id`](#identifiant-coop-structure_coop_id) | identifiant (UUID) | toujours renseigné | Identifiant du lieu dans la Coop |
| [`nom_coop`](#nom-du-lieu-dans-la-coop-nom_coop) | texte | toujours renseigné | Nom du lieu dans la Coop |
| [`champ`](#champ-divergent-champ) | texte | toujours renseigné | Champ divergent |
| [`valeur_referentiel`](#valeur-dans-le-registre-valeur_referentiel) | texte | non | Valeur dans le registre |
| [`valeur_coop`](#valeur-dans-la-coop-valeur_coop) | texte | non | Valeur dans la Coop |
| [`referentiel_edited_by`](#dernier-écrivain-du-registre-referentiel_edited_by) | texte | non | Dernier écrivain du registre |
| [`referentiel_updated_at`](#fraîcheur-dans-le-registre-referentiel_updated_at) | horodatage | non | Fraîcheur du lieu dans le registre |
| [`coop_modification`](#date-de-modification-dans-la-coop-coop_modification) | horodatage | non | Date de modification dans la Coop |

### Identifiant du lieu — `lieu_id`
- Type : entier · Remplissage : toujours renseigné
- Alimenté par : `main.lieu_inclusion.id` · Lien : registre des lieux

*Exemple : `48213`*

### Identifiant Coop — `structure_coop_id`
- Type : identifiant (UUID) · Remplissage : toujours renseigné
- Alimenté par : `coop.lieu_inclusion.id` · Lien : application Coop de la médiation numérique

Clé de jointure entre les deux tables (égale à `main.lieu_inclusion.structure_coop_id`).

*Exemple : `0f3c2a1e-1111-4a2b-9c3d-123456789abc`*

### Nom du lieu dans la Coop — `nom_coop`
- Type : texte · Remplissage : toujours renseigné
- Alimenté par : `coop.lieu_inclusion.nom` · Lien : aucun

Nom du lieu tel qu'il figure dans la Coop, pour faciliter la lecture (même lorsque le champ divergent n'est pas le nom).

*Exemple : Médiathèque de la Ville-Exemple*

### Champ divergent — `champ`
- Type : texte · Remplissage : toujours renseigné
- Alimenté par : calcul de la vue · Lien : noms des colonnes de `main.lieu_inclusion`

Nom du champ comparé. Les coordonnées sont détaillées par sous-champ du contact (`contact.telephone`, `contact.courriels` — adresse publique `email` uniquement —, `contact.site_web`).

Valeurs possibles : `nom` | `fiche_acces_libre` | `presentation_resume` | `presentation_detail` | `horaires` | `prise_rdv` | `itinerance` | `services` | `modalites_acces` | `modalites_accompagnement` | `publics_specifiquement_adresses` | `prise_en_charge_specifique` | `frais_a_charge` | `formations_labels` | `autres_formations_labels` | `dispositif_programmes_nationaux` | `typologies` | `contact.telephone` | `contact.courriels` | `contact.site_web`
*Exemple : `contact.telephone`*

### Valeur dans le registre — `valeur_referentiel`
- Type : texte · Remplissage : facultatif (vide si le registre n'a pas de valeur)
- Alimenté par : `main.lieu_inclusion`, converti en texte · Lien : aucun

Valeur qui fait foi. Les listes apparaissent au format texte de PostgreSQL (`{valeur1,valeur2}`).

*Exemple : `+33100000000`*

### Valeur dans la Coop — `valeur_coop`
- Type : texte · Remplissage : facultatif (vide si la Coop n'a pas de valeur)
- Alimenté par : `coop.lieu_inclusion`, normalisé (chaîne vide → absent, listes multiples jointes par `|`) · Lien : aucun

*Exemple : `+33100000001`*

### Dernier écrivain du registre — `referentiel_edited_by`
- Type : texte · Remplissage : facultatif
- Alimenté par : `main.lieu_inclusion.edited_by` · Lien : aucun

Permet de distinguer les corrections MIN (`min`) des écarts hérités (`carto`, `app_python`, `sonum`…). Valeurs : voir le champ `edited_by` de [`main.lieu_inclusion`](main.lieu_inclusion.md#dernier-écrivain-edited_by).

*Exemple : `min`*

### Fraîcheur dans le registre — `referentiel_updated_at`
- Type : horodatage (sans fuseau) · Remplissage : facultatif
- Alimenté par : `main.lieu_inclusion.updated_at` (plus récente des dates par source) · Lien : aucun

*Exemple : `2026-10-15 10:03:22`*

### Date de modification dans la Coop — `coop_modification`
- Type : horodatage (sans fuseau) · Remplissage : facultatif
- Alimenté par : `coop.lieu_inclusion.modification` · Lien : aucun

À comparer avec `referentiel_updated_at` pour savoir quelle version est la plus récente ; cette comparaison n'est qu'indicative, la règle restant que le registre fait foi.

*Exemple : `2026-09-28 16:45:10`*

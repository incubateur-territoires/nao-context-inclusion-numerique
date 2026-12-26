# `main.personne_affectations_lieu` — Présence des médiateurs dans les lieux d'inclusion (vue)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
Une ligne indique qu'**une personne exerce, ou a exercé, une activité de médiation dans un lieu d'inclusion numérique**. Exemple : une médiatrice qui tient des permanences dans une médiathèque et dans un espace France Services aura deux lignes. Cet objet répond à la question « qui intervient dans quel lieu ? », distincte de la relation d'emploi portée par [`main.personne_affectations_emploi`](main.personne_affectations_emploi.md).

C'est une **vue**, calculée en temps réel à partir des périodes d'activité que les médiateurs déclarent dans la Coop de la médiation numérique (schéma `coop`, schéma propre de l'application Coop dans la même base). Aucun traitement de l'entrepôt ne l'alimente. Elle est lue par la règle de visibilité de la carte ([`main.personne_visibilite_carto`](main.personne_visibilite_carto.md)), par [`api.aidants_connect`](api.aidants_connect.md), par les fonctions de recherche de médiateurs de la cartographie, par MIN et par l'agent Nao.

## Identité et clés
- Clé primaire : aucune déclarée (vue). Le couple `(personne_id, lieu_id)` est unique par construction ; `id` est un numéro de ligne recalculé à chaque lecture
- Clés uniques : `(personne_id, lieu_id)` (par construction)
- Clés étrangères (logiques, non contraintes) : `personne_id` → `main.personne.id` ; `lieu_id` → `main.lieu_inclusion.id`
- Volumétrie indicative : ~14 600 lignes, dont ~12 800 actives (base dev au 2026-10-22)

## Cycle de vie
La vue n'a pas de cycle de vie propre : elle reflète **à chaque lecture** l'état de la Coop.
- **Apparition** : dès qu'un médiateur déclare dans la Coop une période d'activité dans un lieu, à condition que ce médiateur soit relié à une fiche personne (par son compte Coop, `main.personne.coop_id`) et que le lieu Coop soit relié au référentiel des lieux (`main.lieu_inclusion.structure_coop_id`).
- **Activité** : la ligne est active si au moins une période d'activité dans ce lieu n'est ni supprimée ni terminée (date de fin absente ou future). Une personne ayant quitté le lieu reste présente avec `est_active = false`.
- **Disparition** : la ligne disparaît si les périodes d'activité sont effacées dans la Coop (par exemple lors d'une fusion de lieux côté Coop), ou si le lien avec la fiche personne ou le lieu est rompu.

Conséquence structurante : **une personne sans compte Coop n'a aucun lieu**, et donc n'apparaît jamais sur la carte, même si elle est conseillère numérique ou aidante. Voir [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) § 3.4 et § 3.6.

## Choix de conception
- **Lecture directe plutôt que réplication** : jusqu'en août 2026, une table était recopiée chaque jour depuis l'API Coop ; cela créait un jour de décalage, des liens morts (comptes supprimés) et des liens manquants. La vue lit la source en direct, ce qui supprime toute divergence (V151 ; schéma propre de la Coop lu sans passer par son API, [DS-ADR-001](../../adr/001-entrepot-plateforme-applications-au-dessus.md)). L'ancienne table a été gelée sous le nom `main.personne_affectations_lieu_legacy`.
- **Contrat de colonnes conservé** : la vue reproduit à l'identique les colonnes de l'ancienne table (y compris un `id` entier et une `source` constante), pour que les consommateurs, dont MIN, n'aient rien à changer (V151).
- **Une ligne par couple personne × lieu** : plusieurs périodes d'activité dans un même lieu sont agrégées ; « l'actif gagne » (une seule période en cours suffit).
- **La Coop est la seule source** des présences en lieu : ni le fichier CoNum ni Aidants Connect ne déclarent de lieu d'exercice.

## Liste des champs
Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut). S'agissant d'une vue, aucune colonne n'est techniquement obligatoire ; la colonne « Obligatoire » indique le remplissage effectif.

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-de-ligne-id) | entier | toujours rempli | Numéro de ligne (non pérenne) |
| [`personne_id`](#personne-personne_id) | entier | toujours rempli | Personne |
| [`lieu_id`](#lieu-lieu_id) | entier | toujours rempli | Lieu d'inclusion |
| [`source`](#source-source) | texte | toujours rempli | Source (toujours `coop`) |
| [`est_active`](#présence-en-cours-est_active) | booléen | toujours rempli | Présence en cours dans le lieu |
| [`created_at`](#date-de-début-connue-created_at) | horodatage | non | Création de la première période d'activité |
| [`updated_at`](#date-de-dernière-modification-updated_at) | horodatage | non | Dernière modification d'une période d'activité |

### Identifiant de ligne — `id`
- Type : entier · Remplissage : toujours rempli
- Alimenté par : calcul (numérotation des lignes triées par personne puis lieu) · Lien : —

Numéro de ligne recalculé à chaque lecture : il **change** dès qu'une ligne apparaît ou disparaît. Il n'existe que pour compatibilité (MIN exige un identifiant entier) et ne doit jamais être conservé comme référence. Utiliser le couple `(personne_id, lieu_id)`.
*Exemple : 734*

### Personne — `personne_id`
- Type : entier · Remplissage : toujours rempli
- Alimenté par : jointure du médiateur Coop sur `main.personne.coop_id` · Lien : [`main.personne.id`](main.personne.md)

Personne qui intervient dans le lieu. La fiche personne porte des données à caractère personnel ; ce champ n'en contient pas directement.
*Exemple : 12345*

### Lieu — `lieu_id`
- Type : entier · Remplissage : toujours rempli
- Alimenté par : jointure du lieu Coop sur `main.lieu_inclusion.structure_coop_id` · Lien : `main.lieu_inclusion.id` (référentiel des lieux, aligné sur le schéma national des lieux de médiation numérique)

Lieu d'inclusion numérique où la personne exerce.
*Exemple : 8842*

### Source — `source`
- Type : texte · Remplissage : toujours rempli
- Alimenté par : constante · Lien : —

Toujours `coop` : la Coop est l'unique source des présences en lieu. La colonne est conservée pour compatibilité avec l'ancienne table.

Valeurs possibles : `coop`
*Exemple : coop*

### Présence en cours — `est_active`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : calcul sur les périodes d'activité Coop · Lien : —

`true` si au moins une période d'activité de la personne dans ce lieu n'est pas supprimée et n'a pas de date de fin passée ; `false` sinon. Pour compter les médiateurs en activité dans un lieu, filtrer sur `est_active = true`. Cette notion d'activité (présence en lieu) est distincte de l'emploi en cours et du contrat CoNum ; les trois ne sont pas alignés (voir [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) § 3.4).

Valeurs possibles : `true` | `false`
*Exemple : true*

### Date de début connue — `created_at`
- Type : horodatage (sans fuseau) · Remplissage : facultatif
- Alimenté par : date de création la plus ancienne des périodes d'activité Coop · Lien : —

Date de création, dans la Coop, de la première période d'activité de la personne dans ce lieu. Elle sert notamment à `api.aidants_connect` pour départager les employeurs.
*Exemple : 2025-01-15 09:30:00*

### Date de dernière modification — `updated_at`
- Type : horodatage (sans fuseau) · Remplissage : facultatif
- Alimenté par : date de modification la plus récente des périodes d'activité Coop · Lien : —

Date de la dernière modification, dans la Coop, d'une des périodes d'activité de la personne dans ce lieu.
*Exemple : 2026-09-30 16:45:12*

# Cycle de vie des lieux d'inclusion et des personnes

*D'où viennent-ils, pourquoi apparaissent-ils, pourquoi disparaissent-ils.*

> **À qui s'adresse ce document.** À quiconque veut comprendre la logique qui peut
> mettre à jour, faire apparaître ou faire disparaître un lieu d'inclusion ou une
> personne (médiateur, conseiller numérique, aidant, coordinateur) dans nos
> interfaces : cartographie nationale, MIN, opendata (Metabase et ses vues
> `dataviz` ont été supprimés en décembre 2026, V208, #2053).
> La section 1 suffit pour une vue d'ensemble ; les sections 2 et 3 détaillent ;
> la section 4 liste les pièges connus — c'est souvent là que se trouve la réponse
> à « pourquoi ce lieu/cette personne (n')apparaît (pas) ? ».
>
> **Ce document décrit l'état actuel des règles.** Quand une règle a changé,
> ce qu'elle disait avant et pourquoi :
> [`cycle-de-vie-evolutions.md`](cycle-de-vie-evolutions.md).
> Les reliquats connus du chantier #1724 vivent dans le ticket #1943.
>
> Une version **sans jargon, à destination du support**, existe :
> [`cycle-de-vie-lieux-personnes-support.md`](cycle-de-vie-lieux-personnes-support.md).
> ⚠️ **Les deux documents vivent ensemble** : toute mise à jour ici (nouvelle
> source, nouveau critère de visibilité, changement de délai…) doit être
> répercutée dans la version support, et réciproquement.
> Chaque assertion de ce document est tracée vers sa preuve (test, sonde, ou
> trou assumé) dans la **matrice de preuve** :
> [`cycle-de-vie-lieux-personnes-preuves.md`](cycle-de-vie-lieux-personnes-preuves.md).

---

## 1. Vue d'ensemble

### 1.1. Deux objets, deux tables pivot

| Objet | Table pivot | Type | Propriétaire |
|---|---|---|---|
| Lieu d'inclusion | `main.lieu_inclusion` | **table** (depuis V162/V163, sept. 2026) | dataspace (Flyway) |
| Personne | `main.personne` | table (V004) | dataspace (Flyway) |

Autour de chaque pivot gravitent des tables satellites (adresses, affectations,
contrats, postes) et des vues de consommation (`api.carto`, `min.personne_enrichie`,
`opendata.*`, `llm.*`).

**Cas particulier structurant (#1724, sept. 2026 ; révisé le 15/10/2026, #2102)** :
pour les lieux, `main.lieu_inclusion` (le **registre**) **fait foi pour tous**, la
Coop numérique comprise. La coop écrit chaque création ou modification dans sa
table `coop.lieu_inclusion` **et** dans le registre, dans la même transaction
(double écriture, cf. § 2.3), et son application **lit le registre**. L'équipe
Coop l'a confirmé le 15/10/2026 : une mise à jour faite dans le registre a
raison. Jusqu'à cette date, ce document présentait `coop.lieu_inclusion` comme la
« vérité de la coop » et le filet quotidien réalignait le registre sur elle ;
ce filet est supprimé : plus rien n'écrit le registre à la place de la coop
(§ 2.3).

### 1.2. Qui écrit quoi

| Écrivain | Lieux | Personnes |
|---|---|---|
| `carto-dag-import` (quotidien, 01:00) | fichier national mednum → lignes non-coop | — |
| `aidants-connect-import` (quotidien, 05:00) | — | upsert depuis l'API Aidants Connect |
| `verification-coherence-lieux-coop` (quotidien, 08:00 ; remplace `coop-import` depuis #2102) | **rien** : vérification en lecture seule (§ 2.5), verdict OK/NOK sur Mattermost | rien (`coop-import` n'écrivait plus les personnes depuis août 2026, #1707) |
| Application coop (temps réel) | **double écriture** vers le référentiel (PR coop #615) | `ensurePersonneMain` + affectations emploi |
| `schema-idPoste` (bi-mensuel) | — | upsert CoNum (personnes, postes, contrats) |
| `personne-reconciliation` (quotidien, 11:00) | — | détection + fusion de doublons |
| `lieu-appariement` (quotidien, 12:00) | appariement lieux coop ↔ mednum (file de revue humaine) | — |
| MIN (temps réel) | lieux issus de la mednum **et lieux coop** (droits par rôle, § 2.1 ; informations générales, masquage et suppression sous flag bêta-testeur) : données (`edited_by='min'`, `updated_at_min`, `source='Mon Inclusion Numérique'`), masquage carte, soft delete — **au registre seul**, jamais `coop.*` ni `updated_at_coop`. Lieux coop : en lecture seule depuis SEPT #1951, ouverts par le chantier MIN #2101, que #2102 rend possible côté dataspace | soft delete lors des fusions de structures |

L'orchestration est décrite dans [`ci-cd-orchestrator.md`](../../guides/ci-cd-orchestrator.md)
et les flux détaillés par source dans [`flux-globaux.md`](../../architecture/flux-globaux.md).

### 1.3. Le principe d'arbitrage entre sources

Plusieurs écrivains touchent les mêmes lignes. Les règles, actées sur #1724 :

- **Un `updated_at` par source** (`updated_at_carto/coop/min` pour les lieux,
  `updated_at_ac/coop/idposte` pour les personnes). Sur les lieux, `updated_at`
  tout court est une **colonne générée** (`GREATEST` des trois) — personne ne
  l'écrit jamais.
- **En cas de conflit, le plus frais gagne — à dates honnêtes.** Une date de mise
  à jour ne doit refléter qu'un vrai changement (cf. § 4 : la fraîcheur coop a été
  polluée par des bumps de masse).
- **Une valeur bat un vide** (« celui qui sait a raison ») : un NULL venu d'une
  source externe n'écrase jamais une valeur existante. ⚠️ **Portée exacte** : la
  règle est implémentée pour les **personnes** (`COALESCE` d'id-poste, fusion
  JSONB du contact, § 3.3) et l'a été pour le contact des **lieux** par la
  re-matérialisation V160, qui était ponctuelle. Elle ne vaut **pas** pour le
  flux quotidien des données de lieu : la fraîcheur se joue **à la ligne, pas au
  champ** (cf. ci-dessous), donc un champ vide d'un fichier national plus frais
  écrase bien la valeur connue. Constaté le 30/10/2026 dans
  `etl/load/carto_integration_lieux.py` (`SET_DONNEES_CARTO`, l. 60-88 : seul
  `adresse_id` est protégé par un `COALESCE`) — piège n° 14.
- **La fraîcheur se joue à la ligne, pas au champ.** La garde est
  `m.date_maj::timestamp > COALESCE(l.updated_at, '-infinity')`
  (`WHERE_PLUS_FRAIS`, l. 90-96), où `updated_at` est la colonne générée
  (`GREATEST` des trois). Quand elle passe, **tout** le bloc de données est
  réécrit d'un coup, que le champ soit renseigné dans le record ou non. Corollaire temporel :
  `date_maj` est de type `date` côté source, donc une édition MIN ou coop du
  jour bloque l'import du jour (piège n° 10).
- **L'état d'un lieu n'est pas une donnée** (SEPT #1950, sept. 2026). Deux
  familles de champs, deux régimes. Les **données** (nom, adresse, horaires,
  services, contact…) suivent l'arbitrage ci-dessus : le plus frais gagne, et
  **aucune source n'est supérieure à une autre** — ni la mednum, ni la Coop, ni
  MIN. L'**état** (`visible_pour_cartographie_nationale`, `deleted_at`) est une
  décision de gestion : il n'appartient qu'aux outils où un humain gère le lieu
  (la Coop pour les médiateurs, MIN pour les gestionnaires). Le fichier national
  est un flux automatique : il ne pilote l'état que des lignes que personne n'a
  jamais gérées (`structure_coop_id IS NULL AND updated_at_min IS NULL` —
  présent au fichier = allumé, absent = éteint et déréférencé) et ne rallume
  jamais un lieu supprimé. Corollaire : une ligne gérée par MIN continue de
  recevoir les **données** du fichier national s'il est plus frais.
  Spécification exécutable : `tests/carto/cas_cycle_de_vie_lieux.yml`.
  **Le drapeau a trois valeurs, pas deux** : `true` (publié), `false` (retiré
  par décision), `NULL` (**aucun écrivain désigné n'a répondu** — non publié, et
  qui se lit comme un faux, cf. § 2.4).
- **Un critère, trois écrivains** (décision PO du 30/10/2026). Le drapeau
  `visible_pour_cartographie_nationale` **est** la réponse à « ce lieu accueille-t-il
  du public ». Il n'existe pas de notion d'éligibilité distincte du consentement :
  la seule question est de savoir qui répond.

  | Population | Qui répond | Comment |
  |---|---|---|
  | **externe** — ni coop, ni touché par MIN | **la machine** | présent au fichier national = `true`, absent = `false` |
  | lieu **coop** | un **humain** dans la Coop | interrupteur de partage |
  | lieu **touché par MIN** | un **humain** dans MIN | réglage de visibilité |

  Tout lieu décrit par le fichier national est, par construction, un lieu qui
  accueille du public : c'est ce que la machine prend pour acquis quand elle
  l'allume. Le partage de responsabilité n'est pas un arbitrage souple mais un
  **interrupteur dur** : `GARDE_LIGNE_EXTERNE` (`structure_coop_id IS NULL AND
  updated_at_min IS NULL`), qui garde **à la fois** l'allumage
  (`SQL_REACTIVER_PRESENTS`) et l'extinction (`SQL_DESACTIVER_ABSENTS`). Le
  docstring de `sql_desactiver_absents` dit pourquoi : sans lui, l'extinction
  nocturne ferait « du ping-pong » avec l'interrupteur coop ou le masquage MIN.
  ⚠️ La garde teste **une écriture**, pas une décision : voir § 2.4, « le
  transfert de responsabilité non assumé ».
- **L'effacement humain est respecté** : quand un humain vide un champ, on retire
  *sa* contribution ; les valeurs venues d'autres sources restent et lui sont
  re-proposées (difftool) — **jamais d'arbitrage silencieux**, l'humain tranche.
- **Leçon structurelle** : toute réconciliation gardée *uniquement* par date est
  aveugle (elle rate les changements sans bump et gobe les bumps sans changement).
  C'est pourquoi le filet des lieux comparait **les valeurs**, pas les dates.
  Depuis le 15/10/2026 (#2102), ce filet est supprimé : le registre fait foi,
  et un réalignement sur la table coop effacerait les corrections MIN (§ 2.3).

### 1.4. Schéma global des flux

```mermaid
flowchart LR
    subgraph Amont
        MEDNUM[Fichier national mednum]
        COOPAPP[App Coop numérique]
        AC[API Aidants Connect]
        IDPOSTE[CSV id-poste / CoNum]
    end
    subgraph Référentiel
        LI[main.lieu_inclusion]
        CLI[coop.lieu_inclusion<br/>copie de l'app coop]
        P[main.personne]
        PAE[personne_affectations_emploi]
        PAL[personne_affectations_lieu<br/>vue temps réel sur coop]
    end
    subgraph Interfaces
        CARTO[api.carto → carte nationale]
        MIN[MIN]
        OD[opendata / data.gouv]
    end
    MEDNUM -->|carto-dag 01:00| LI
    COOPAPP -->|écrit sa vérité| CLI
    COOPAPP -->|double écriture temps réel| LI
    LI -.->|lu par l'app coop| COOPAPP
    MIN -->|lieux mednum et coop : données + état<br/>registre seul, jamais coop.*| LI
    COOPAPP -->|ensurePersonneMain| P
    AC -->|05:00| P
    IDPOSTE -->|bi-mensuel| P
    P --> PAE
    CLI -.->|jointure temps réel| PAL
    LI --> CARTO & MIN & OD
    P --> CARTO & MIN
```

### 1.5. Règle d'or : rien n'est supprimé physiquement — sauf par fusion

Aucun flux *courant* ne fait de `DELETE` sur les pivots. « Disparaître »
signifie presque toujours **ne plus passer un filtre de lecture** :

- lieux : `deleted_at` (soft delete), drapeau `visible_pour_cartographie_nationale`,
  présence/absence d'un `structure_cartographie_nationale_id` ;
- personnes : `deleted_at`/`deleted_by` (soft delete — ⚠️ **pas écrit par MIN
  seulement**, contrairement à ce que ce document a affirmé jusqu'au 22/09/2026 :
  les anciens imports l'ont écrit aussi — Aidants Connect au retrait d'une
  habilitation, jusqu'à V043 (11/02/2026), et la Coop — et il n'est jamais
  effacé quand une autre source continue de faire vivre la personne. C'est un marqueur **par source** posé sur un pivot partagé, pas un
  état de la personne — il ne vaut pas fin d'activité, cf. § 3.5),
  `est_active` sur les affectations, `is_visible` (choix de confidentialité),
  `date_rupture` des contrats CoNum.

**L'exception : les fusions.** Une fusion supprime physiquement la fiche
perdante, après avoir déplacé ce qu'elle portait vers la gagnante :

- fusion de **lieux côté coop** (`mergeLieuInclusion.ts` : rattachements,
  activités et listes déplacés/fusionnés vers la cible, puis `DELETE` du lieu
  source ; il existe aussi un job d'administration `apply-supprimer-lieux` qui
  supprime des lieux par lot) ;
- fusion de **personnes chez nous** (`personne-reconciliation-dag.py` :
  affectations et postes re-pointés, puis `DELETE FROM main.personne` de la
  ligne perdante, journalisé dans `audit.personne_merge_log`).

Corollaire : pour comprendre une disparition, il faut identifier **quel filtre**
la ligne ne passe plus — et si la ligne n'existe vraiment plus, chercher une
fusion (journaux d'audit côté dataspace).

> Les **structures administratives** et les **membres de gouvernance** sont hors
> du périmètre de ce document et ne suivent pas les mêmes règles — leur fusion,
> notamment, ne supprime pas la ligne perdante :
> [`cycle-de-vie-structures-membres.md`](cycle-de-vie-structures-membres.md).

### 1.6. Ordres de grandeur (mesurés le 17/09/2026, copie de la prod)

**Lieux vivants (`deleted_at IS NULL`) : ~24 300**, par origine :

| Origine | Total | Dont drapeau « visible » |
|---|---|---|
| Pur mednum (fichier national seul) | 11 539 | 11 031 |
| Mixte coop + mednum (appariés) | 7 761 | 7 738 |
| Pur coop (pas encore référencés carto) | 5 007 | 943 |

**Servis par `api.carto` (= visibles sur la carte) : 18 769** = les mednum purs
visibles + les mixtes visibles. Les 943 « purs coop visibles » n'y figurent
**pas** : sans `structure_cartographie_nationale_id`. ⚠️ **Cette dernière phrase
ne vaut plus** : depuis V192 (27/10/2026, § 2.4), l'identifiant mednum n'est plus
un critère et ces lieux sont servis — en production, `api.carto` est passée de
18 595 à **19 306** lignes le 29/10/2026 (**+711**). Les valeurs 18 908 → 19 617
qui ont circulé sont celles de la base de développement, pas de la production. Tout ce paragraphe est une photo du 17/09/2026, gardée pour les ordres
de grandeur par origine. Pour l'essentiel (~740,
mesuré le 21/09), ce n'est pas un retard de référencement mais la **règle de
publication de la coop** (`lieux-publies.query.ts`) : un lieu n'est transmis à
mednum-cli que s'il est visible, qu'au moins un médiateur visible y exerce
encore et qu'il déclare au moins un service. Le reste tient en une poignée de
cas (adresse incomplète, rejets à l'ingestion) suivis dans #1943. À l'inverse, **23 lieux déclarés par la mednum sont cachés
par le choix coop** (mixtes à drapeau `visible = false`) — ce sont précisément
les 23 du reliquat opendata (§ 4, piège n° 6).

**Personnes** : ~17 070 fiches vivantes, dont ~3 800 avec compte Coop.
~3 840 ont au moins un lieu d'activité.

⚠️ Deux périmètres à ne pas confondre, et c'est une confusion facile :

| | Visibilité **personne** seule<br/>(`personne_visibilite_carto.expose`) | Réellement **servi par `api.carto`**<br/>(+ critères de lieu du § 2.4) |
|---|---|---|
| Personnes | 2 344 | 2 213 |
| Paires personne × lieu | 9 800 | 7 819 |
| Lieux portant ≥ 1 médiateur | 8 323 | 6 486 |

*(mesures du 22/09/2026 après V171 ; au 17/09, colonne de gauche uniquement :
2 342 personnes, 9 781 paires, 8 308 lieux — l'écart de cinq jours est la dérive
normale. La parenthèse V170, qui a brièvement ramené la colonne de droite à
2 059 / 7 245 / 6 078, est annulée : cf. § 3.5.)*

La colonne de gauche ignore les critères de lieu : un médiateur peut y passer
alors que son lieu n'est pas référencé carto, est masqué ou supprimé. Rapportée
aux 18 769 lieux servis, la colonne de droite donne la seule proportion
publiable : **environ un tiers des lieux de la carte affichent au moins un
médiateur** (6 486 / 18 769). Contrôle : `scripts/rapport_exposition_carto.sql`,
ou directement

```sql
SELECT count(*) FILTER (WHERE mediateurs IS NOT NULL),
       sum(jsonb_array_length(mediateurs))
FROM api.carto;
```

---

## 2. Les lieux d'inclusion

### 2.1. Les sources

1. **Cartographie nationale mednum** (`carto-dag-import.py`, 01:00) : importe le
   fichier national, crée/met à jour les lignes **non-coop** et enrichit les
   lignes communes — **ligne par ligne**, pas champ par champ : sous la garde de
   fraîcheur, tout le bloc de données est réécrit (§ 1.3).
   Depuis **#2167** (27/10/2026) la source est le fichier **hors Coop et hors
   MIN** (12 790 records) et non plus le fichier complet (18 766) : les lieux
   de la Coop n'ont pas à revenir par mednum, le registre les détient déjà et
   leur double écriture les tient à jour. Ils sortent donc du flux sans rien
   perdre — `GARDE_LIGNE_EXTERNE` les protège de la désactivation des absents,
   et le cas `coop_masque_absent` de `cas_cycle_de_vie_lieux.yml` le vérifie.
   La **garde volumétrique** en tête de run compare le volume entrant à cette
   même population externe (`SQL_NB_REFERENCE`, construit par interpolation de
   `GARDE_LIGNE_EXTERNE`) : comparée à l'ensemble des lieux référencés, elle
   refuserait un fichier hors Coop parfaitement sain (0,673 contre un seuil de
   0,8 ; 1,168 une fois rebasée). Détails :
   [`cartographie-nationale.md`](../sources/cartographie-nationale.md) et
   [`api-carto-structures-regles.md`](../../archive/api-carto-structures-regles.md).
2. **La Coop numérique**, par deux canaux complémentaires :
   - **double écriture applicative** (temps réel, PR coop #615) — le chemin
     nominal, cf. § 2.3 ;
   - **vérification quotidienne** (`verification-coherence-lieux-coop-dag.py`,
     `etl/coherence_lieux_coop.py`, depuis #2102) — n'écrit rien : elle
     signale un lieu coop vivant absent du registre, une inscription
     orpheline, ou une inscription supprimée sous un lieu coop vivant
     (27/10/2026), cf. § 2.3 et 2.5. Elle remplace le filet du coop-dag.
3. **MIN** (édition, suppression, visibilité — sous flag bêta-testeur,
   sept. 2026 ; sortie du flag conditionnée à la mise en prod de SEPT #1950) :
   écrit **directement au référentiel** les **lieux issus de la mednum**
   (données avec `edited_by='min'`, `updated_at_min`,
   `source='Mon Inclusion Numérique'` ; état : masquage carte, soft delete).
   **Lieux coop** (règle du 15/10/2026, #2102) : MIN peut les modifier **au
   registre seul**, avec la même signature (`edited_by='min'`,
   `updated_at_min`, `source='Mon Inclusion Numérique'` sur les données) ;
   jamais `updated_at_coop`, jamais `coop.*` (MIN n'y a que SELECT). Le
   registre faisant foi, la correction MIN a raison ; plus aucun batch ne
   l'écrase (le filet est supprimé, § 2.3). La Coop prévient ses médiateurs de
   l'écart par sa modale d'écart. Jusque-là, ces lieux étaient en lecture seule dans MIN (SEPT
   #1951) parce que le filet réalignait toute édition dès le lendemain ;
   l'ouverture côté MIN est portée par le chantier #2101.

   **Deux règles d'état portées par le code de MIN**, vérifiées le 30/10/2026
   sur `main` du dépôt `suite-gestionnaire-numerique` (hors du périmètre
   gardable par `cycle-de-vie.gardes.yml`, cf. son en-tête) :

   - **sans identifiant BAN, un lieu créé dans MIN n'est pas publiable**, quel
     que soit le choix saisi au formulaire. Quand le géocodage BAN de l'adresse
     échoue, la création retombe sur les composants SIRENE (sans géométrie) et
     `visible_pour_cartographie_nationale` est forcé à `false` ; l'utilisateur
     en est informé (`visibilitePourCartographieForcee`). Règle reprise de la
     Coop d'après le commentaire du code —
     `src/use-cases/commands/CreerUnLieuInclusion.ts:45-47` et `:58`. ⚠️ Elle
     n'est posée qu'**à la création** : ni la modification des informations
     générales (`ModifierLieuInclusionInformationsGenerales`) ni le réglage de
     visibilité (`ModifierLieuInclusionVisibiliteCartographie`) ne la rejouent,
     si bien qu'un lieu sans adresse géocodée peut ensuite être rendu visible ;
   - **une suppression dans MIN force `visible_pour_cartographie_nationale =
     false`** en même temps qu'elle pose `deleted_at` — un lieu supprimé ne doit
     plus être publié, et ce double geste évite de dépendre du seul filtre
     `deleted_at` des interfaces
     (`src/gateways/PrismaLieuInclusionRepository.ts:90-101`). Ni la suppression
     ni le changement de visibilité ne touchent `source` : c'est un état, pas une
     donnée (§ 1.3).

   **Qui peut modifier quel lieu dans MIN** (SEPT #2081 et #2092, PR MIN
   #2088 et #2093, oct. 2026). Règle portée par
   `LieuInclusion.peutEtreModifiePar`, calculée de façon identique par la page
   d'un lieu et par les actions serveur (`verifierDroitsLieu`) :

   | Profil | Lieux modifiables |
   |---|---|
   | administrateur dispositif | tous |
   | gestionnaire région | ceux de sa région (région du département de l'adresse du lieu) |
   | gestionnaire département | ceux de son département |
   | gestionnaire d'une structure **co-porteuse** d'une gouvernance (`min.membre.is_coporteur`, membre confirmé) | ceux du département de cette gouvernance |
   | gestionnaire d'une structure **simple membre** | aucun au titre de la gouvernance |
   | gestionnaire structure | les lieux de sa structure, même définition que le listing (§ 3.6) : tous les employeurs d'un lieu, lieux Coop quittés compris |

   Le flag bêta-testeur ne porte que sur les informations générales, la
   suppression et la visibilité carto ; description, informations pratiques,
   services, modalités d'accès et publics sont ouverts à tous les profils
   ci-dessus.

   **Qui voit quel lieu dans le listing « Suivi des lieux »** et son export
   CSV (même chantier) : un gestionnaire de structure co-porteuse voit les
   lieux des départements qu'il co-porte **∪** les lieux de sa structure
   (`Contexte.scopeLieux()`) ; simple membre ou hors gouvernance, il ne voit
   que les lieux de sa structure. Les lieux modifiables sont ainsi exactement
   les lieux listés. Les statistiques et les listings
   aidants, postes et structures gardent le périmètre départemental de toutes
   les gouvernances (`scopeFiltre()`), à aligner dans un second temps.
4. **Appariement** (`lieu-appariement-dag.py`, 12:00) : rapproche lieux coop et
   records mednum (`main.lieu_appariement`), avec file de revue humaine
   (`dataviz.lieu_appariements_a_valider`, page MIN dédiée).
   Il retient aussi les segments des fiches non coop : une fiche dont l'identifiant
   est recomposé adopte le nouveau au lieu de se doubler ou de s'éteindre (L-12).

### 2.2. Le modèle de vérité (décision #1724, sept. 2026)

**Depuis le 15/10/2026** ([ADR-002](../../adr/002-registre-lieux-fait-foi.md), #2102), après confirmation de l'équipe Coop :

- `main.lieu_inclusion` (le registre) = **la vérité pour tous** : api.carto,
  opendata, MIN **et l'application coop**, qui le lit. Une mise à jour
  faite dans le registre a raison.
- `coop.lieu_inclusion` = la **copie de travail** de l'application coop,
  maintenue par sa double écriture. MIN ne l'écrit jamais : une correction MIN
  d'un lieu coop n'existe qu'au registre.
- Les deux peuvent donc diverger **durablement et légitimement** ; la vue
  `main.lieu_divergences_coop` (V161/V166/V176) expose une ligne par (lieu coop
  vivant, champ divergent). Quand un médiateur ouvre un lieu divergent, la Coop
  le prévient par sa **modale d'écart** (difftool) : c'est le garde-fou
  « l'humain tranche ». S'il enregistre, sa double écriture remet les deux
  tables d'accord sur les champs qu'il écrit — y compris, jugé légitime par la
  Coop, en **relevant une suppression faite dans MIN**.
- La vue divergences devient un **indicateur d'écarts légitimes**, plus une
  alarme. Elle compte surtout les corrections MIN pas encore revues par un
  médiateur (`referentiel_edited_by = 'min'`) et le stock `contact.*` hérité de
  la re-matérialisation V160. Avant #2102, toute divergence hors `contact.*`
  persistant plus de 24 h était une anomalie ; **ce n'est plus le cas**. Reste
  à investiguer : une divergence hors `contact.*` sur une ligne que MIN n'a
  jamais touchée (`updated_at_min IS NULL`), signe qu'un chemin d'écriture coop
  contourne la double écriture — plus aucun batch ne la corrige.
- Le commentaire SQL de la vue (`COMMENT ON VIEW`) dit la même chose depuis V184
  (#2102) ; celui de V176 annonçait « uniquement des lignes `contact.*` ».

⚠️ Gouvernance : l'application coop se connecte avec le rôle `sonum`,
**propriétaire** des tables `main` — aucun grant PostgreSQL ne la contraint. Sa
protection est son typage applicatif (`ColonnesDuRegistre`). Les grants du rôle
`coop` (V160) documentent le périmètre officiel, prêts pour un futur rôle borné
(reliquat #1943).

### 2.3. Comment un lieu est mis à jour

**Chemin nominal — la double écriture coop** (même transaction Prisma que
l'écriture dans `coop.lieu_inclusion`) :

- *update* si le lien `structure_coop_id` existe, sinon **adoption** d'une
  inscription existante sans lien (anti-doublon : matching par `carto_id` puis
  par identité du lieu), sinon *insert* ;
- écriture **par chemin** (seules les colonnes réellement modifiées), jamais
  toute la ligne ;
- adresse résolue par `main.trouver_ou_creer_adresse_lieu` (V155) ;
- `source = 'Coop numérique'` et `updated_at_coop` posés à chaque écriture ;
- suppression = `deleted_at` (jamais de DELETE).

Note de coordination du déploiement :
[`contrat-coop-lieux-v2-20260909.md`](../../chantiers/1724-lieux-inclusion/contrat-coop-lieux-v2-20260909.md)
(chantier #1724 ; son volet « filet » est caduc depuis #2102, le filet étant
supprimé).

**Plus de filet** (#2102, 15/10/2026). Le registre fait foi et la double
écriture coop est le **seul** chemin d'écriture coop vers le registre : plus
aucun traitement n'écrit le registre à la place de la coop. Le DAG
`coop-import` et son filet sont supprimés, remplacés par la vérification
`verification-coherence-lieux-coop` (§ 2.5). Le filet avait d'abord perdu son réalignement (premier temps de
#2102), puis ses trois rôles restants :

- **identité** — il inscrivait les lieux coop vivants absents du registre. Un
  tel lieu est désormais seulement **signalé** par la vérification quotidienne
  (§ 2.5) ; l'instruire avec l'équipe Coop, rien ne l'inscrit d'office ;
- **compteur** `mediateurs_en_activite` — il le recopiait chaque jour. Depuis
  **V185**, les trois vues qui le lisaient (`dataviz.lieux_inclusion_numerique`
  « nombre_de_médiateurs », `dataviz.structures`, `llm.lieu_inclusion`) le
  calculent à la lecture sur `coop.mediateurs_en_activite` (périodes ni
  supprimées ni terminées ; NULL hors coop). Les deux vues `dataviz` ont été
  supprimées par V208 (#2053) : seule `llm.lieu_inclusion` le lit encore. La colonne de la table reste
  (MIN la mappe) mais n'est plus maintenue : son commentaire SQL la dit
  obsolète. Ni `api.carto` ni MIN ne la lisaient ;
- **orphelins** (SEPT #1950) — il posait `deleted_at` sur une inscription dont
  le lieu coop avait disparu physiquement. Une telle inscription est désormais
  seulement **signalée** (§ 2.5) ; la fusion coop écrit l'écho elle-même
  (`retirerDuRegistre`, piège n° 8).

Le réalignement retiré en premier comprenait le complément d'adresse, le
rafraîchissement de l'adresse et de la fraîcheur sur `modification`, et le
**miroir métier** qui comparait référentiel et coop champ à champ (~20 champs,
`deleted_at` et visibilité compris) et réalignait le registre. Ce miroir servait
de ceinture pendant la fenêtre qui a précédé la double écriture coop, et
comparait les valeurs plutôt que les dates parce qu'on avait observé les deux
pannes symétriques en prod — un backfill coop sans bump de date (1 672 labels
perdus en juillet, cf.
[`analyse-updated-at-lieu-inclusion.md`](../../archive/analyse-updated-at-lieu-inclusion.md))
et des bumps de masse sans changement (12 086 lieux les 06-07/07/2026). Avec un
registre qui fait foi et que MIN corrige seul, il aurait effacé chaque nuit ces
corrections. Conséquence assumée : une écriture coop qui contournerait la double
écriture (script, backfill) n'est plus rattrapée ; elle n'apparaît que dans
`main.lieu_divergences_coop` (§ 2.2, piège n° 13), ou dans le verdict de la
vérification si elle crée un lieu sans l'inscrire.

**MIN** écrit les lieux — mednum et, depuis #2102, coop — dans
`main.lieu_inclusion` en direct (Prisma) : `edited_by = 'min'`,
`updated_at_min` à chaque écriture, `source = 'Mon Inclusion Numérique'` sur les
écritures de **données** seulement (jamais sur une suppression ni un changement
de visibilité — même règle que la signature coop). Jamais `updated_at_coop`,
jamais `coop.*`. `source` nomme le dernier producteur des données affichées, pas
un propriétaire : le fichier national la réécrit s'il repasse plus frais, la
double écriture coop aussi quand un médiateur enregistre le lieu.

**Conventions à connaître** :

- *Listes vides* : `{}` et `NULL` sont **équivalents** (V166). Prisma ne peut pas
  écrire NULL dans une liste scalaire → la coop pose `[]`, l'historique porte
  NULL ; tous les comparateurs normalisent les deux côtés.
- *Contact* : JSONB combiné clé par clé (`telephone`, `courriels`, `site_web`)
  par la re-matérialisation V160 — la coop gagnait, mais une clé issue de
  l'archive mednum survit là où la coop n'avait rien (dernière trace
  d'enrichissements éteints par la règle des 6 mois). Depuis #2102, plus aucun
  batch ne recombine ce champ : seules la double écriture coop (par chemin) et
  MIN l'écrivent.
- *Fraîcheur mednum* : le fichier national **n'expire pas** les vieux lieux ; la
  seule règle temporelle est `mergeOldLieux` (contribution d'un doublon de plus
  de ~6 mois éteinte à la fusion). La `date_maj` d'un record commun reflète la
  modification coop — fraîcheur dégénérée, documentée dans le docstring de
  `carto-dag-import.py`.

**Le rapprochement à l'ingestion** (SEPT #1855). Un record du fichier national
retrouve son lieu dans le registre par quatre voies, dans cet ordre :

1. `structure_cartographie_nationale_id` — même identifiant qu'au run précédent ;
2. `structure_coop_id` — le record porte un uuid coop, soit dans le champ du
   flux, soit comme segment `Coop-numérique_<uuid>` de son identifiant ;
3. **`main.lieu_appariement`** (V152) — un **segment** de l'identifiant désigne
   un lieu déjà connu, par preuve de fusion amont (`auto`) ou par décision
   humaine (`valide`). Les statuts `a_valider` et `rejete` ne rattachent rien :
   un candidat non décidé, ou infirmé, n'a aucun effet sur les données.
   Une paire `valide` peut aussi venir du traitement en masse des doublons
   (`scripts/apparier_doublons_lieux.py`, SEPT #2224, #2225), qui applique les
   règles arrêtées le 02/11/2026 : le lieu Coop survit ; sans lieu Coop, la fiche
   publiée la plus récemment mise à jour par la source survit (à égalité, la plus
   ancienne du registre) ; une fiche gérée dans MIN n'est jamais traitée ; deux
   lieux de typologies
   incompatibles (déclarées, sinon déduites du nom, comme la déduplication de la
   librairie `lieux-de-mediation-numerique` ; RFS et PIMMS compatibles) partent en
   `a_valider` au lieu d'être rattachés. Le script ne réécrit jamais une paire
   `valide` ou `rejete`, et signe les siennes dans `decide_par` ;
4. à défaut, le record **naît** comme un lieu neuf, allumé.

La troisième voie est la seule qui survive aux recompositions d'identifiant que
la déduplication amont fait et défait à chaque fusion. Elle porte deux règles :

- **masque à l'ingestion** — un record apparié ne naît jamais une seconde fois,
  même si le lieu qu'il décrit porte déjà une autre identité publique ;
- **transfert d'identité** — si une fiche externe porte l'identifiant alors que
  la mémoire le rattache à un autre lieu du registre, c'est la fiche du
  **registre** qui prend l'identité publique ; la fiche externe la perd, puis
  s'éteint par la désactivation des absents — sauf si un gestionnaire l'a
  reprise (coop, MIN), son état lui appartenant alors (§ 1.3). Même arbitrage
  que le double match carto + coop, et même ordre imposé par la contrainte
  UNIQUE : retirer la clef avant de la poser.

**Normalisation des identifiants portant un segment Coop** (SEPT #2180, V193
puis V194, 29-30/10/2026).
Depuis la bascule sur le fichier hors Coop (#2167), mednum ne publie plus les
lieux de la Coop : le registre conservait des identifiants
`Coop-numérique_<uuid>__Externe_Y` là où le fichier n'apporte plus que
`Externe_Y`. La **première** voie ne reconnaissait donc plus rien, et 2 027
records (run du 26/10) ne tenaient que par la **troisième** — une ligne de
`main.lieu_appariement` supprimée, ou passée en `rejete` par un relecteur,
suffisait à faire naître un doublon. V193 retire les segments Coop et conserve
les autres : 1 747 identifiants normalisés, 3 clefs libérées d'une fiche
supprimée qui les retenait (#2174), avant/après tracé dans
`audit.normalisation_id_segment_coop` pour un retour arrière exact (le segment
Coop reflète `structure_coop_id`, mais il n'est pas toujours en tête — 66 cas —
et peut apparaître plusieurs fois — 5 cas : il ne se recalcule pas).
L'identifiant reste **non nul**, donc aucun lieu ne quitte la carte.
Restaient les identifiants dont le retrait ne laisse **rien** —
`Coop-numérique_<uuid>` seul et trois composites faits **uniquement** de segments
Coop, soit 6 239 lieux en dev le 30/10. C'était le **lot 2** du ticket, écrit
comme « bloqué par #2166 » : les vider aurait sorti les lieux de la carte, du
temps où `api.carto` exigeait `carto_id IS NOT NULL`. Ce blocage est tombé avec
V192 (en production le 29/10/2026), la vue ne lisant plus l'identifiant comme
condition et exposant `li.id::text` comme `id`.

**V194 les vide** (30/10/2026). Ces lieux n'existent que dans la Coop : mednum
ne les publie pas, leur identifiant est donc une clef que plus personne n'émet,
pourtant publiée comme `id_cartographie_nationale`. Un lieu que mednum ne
référence pas n'a aucune correspondance mednum à porter
([ADR-003](../../adr/003-visibilite-carto-independante-de-l-identifiant-mednum.md)).
Mesures en dev : 6 239 porteurs, dont les 3 composites tout-Coop, **tous**
rattachés à la Coop, 6 171 visibles, **aucun présent au fichier national** du
run du 27/10. Deux gardes arrêtent la migration plutôt que de décider seules :
un identifiant encore émis par le fichier (le vider rendrait le record non
rapprochable, donc créerait un doublon) et un porteur sans `structure_coop_id`
(le vider le laisserait sans aucune clef d'identité). Trace dans
`audit.vidage_id_purement_coop`, **indispensable** : contrairement au lot 1 où le
composite restait reconstituable, vider détruit la valeur.

Le coût est assumé et il est fonctionnel, non technique : aucune URL canonique
ne change, mais les **liens hérités** `/…/lieux/Coop-numérique_<uuid>` de ces
lieux cessent de résoudre, la PR carto #228 les faisant vivre précisément par
l'identifiant que V194 efface. Perte de compatibilité ascendante sur des liens
partagés, pas rupture de l'adresse officielle ; les pages lieux ne sont pas au
sitemap. La trace garde la correspondance si l'on veut un jour servir ces alias.

⚠️ **L'en-tête de `V193_20261029__…` porte toujours l'ancienne formulation**
(« Bloqué par #2166 / V192 »), et il la portera définitivement : Flyway recompare
l'empreinte de chaque fichier appliqué, donc **une migration appliquée ne se
modifie plus**, pas même un commentaire. Une tentative de correction le
30/10/2026 a fait échouer `validate` sur la base de dev (`checksum mismatch` sur
193.20261029), bloquant du même coup l'application de V194 ; elle a été annulée.
La formulation à jour vit dans l'en-tête de V194 et dans ce paragraphe. La règle
est détaillée dans le [guide de développement](../../guides/dev-setup.md).

Le lieu apparié ne reçoit l'identifiant que s'il n'en porte pas déjà un : la
fiche du registre ressort toujours, seule varie l'identité publique qui la
porte.

Mesuré sur la base de dev avec le fichier national **hors coop**, en
transaction annulée (23/10/2026) : sans cette voie, le run crée **1 818** lieux,
dont **1 754 doublons** de lieux coop déjà présents ; avec elle, **64** lieux
neufs — ceux que rien ne rattache. 269 fiches externes rendent leur identifiant
à la fiche coop du même lieu, dont **266 doubles affichages** (cas #1838) ; les
8 restantes exposaient un lieu que la coop avait masqué, ce que la fiche externe
contournait.

### 2.4. Apparition / disparition, interface par interface

| Interface | Un lieu s'affiche si… |
|---|---|
| **Carte nationale** (`api.carto`) | depuis **V192** ([ADR-003](../../adr/003-visibilite-carto-independante-de-l-identifiant-mednum.md)) : `visible_pour_cartographie_nationale = true` **ET** `deleted_at IS NULL` — **l'identifiant mednum n'est pas un critère**, et un `NULL` de visibilité n'est pas publié (ci-dessous). `id` = identifiant du registre (`main.lieu_inclusion.id`), `id_cartographie_nationale` = identifiant mednum quand il existe. **Mesuré en production le 29/10/2026 : 18 595 → 19 306 lignes, soit +711 lieux coop visibles** qui n'avaient jamais été référencés par mednum. (Les valeurs 18 908 → 19 617 publiées le 27/10 étaient celles de la base de développement, étiquetées à tort comme l'effet attendu.) Avant V192, le filtre exigeait l'identifiant, ce qui en faisait un drapeau de visibilité déguisé |
| **MIN** | lecture directe de `main.lieu_inclusion` (les lieux supprimés sont filtrés applicativement) |
| **Opendata / data.gouv** | depuis **V187** ([ADR-003](../../adr/003-visibilite-carto-independante-de-l-identifiant-mednum.md)) : `visible` **ET** `deleted_at IS NULL` — **l'identifiant mednum n'est pas un critère**, et un `NULL` de visibilité n'est pas publié (ci-dessous). `id` = identifiant du registre, `id_cartographie_nationale` = identifiant mednum quand il existe. 19 306 lignes en production (même population que la carte depuis V192). Avant, la disjonction de V145 publiait 90 lieux masqués et excluait de fait 709 lieux coop visibles en leur donnant un `id` vide. Depuis V192, `api.carto` applique le même filtre : les deux interfaces répondent enfin la même chose |
| **App coop** | lit le registre (confirmé par l'équipe Coop le 15/10/2026) ; écrit `coop.lieu_inclusion` et le registre ; sa modale d'écart signale au médiateur ce qui diffère entre les deux |
| **Publication coop → fichier national** (`lieux-publies.query.ts`) | depuis le **28/10/2026** (coop-mediation-numerique, `Refs #2198`) : `visible_pour_cartographie_nationale` **ET** une adresse reconnue par la BAN **ET** au moins un service. La condition « au moins un médiateur visible exerce encore » **a été retirée** — « tout lieu est affiché, sauf si un utilisateur a décidé de le masquer », règle commune aux sources de la cartographie nationale ; le filtre des comptes supprimés est passé dans la jointure, il retirait de la moisson un lieu dont le seul médiateur avait supprimé son compte. ⚠️ Depuis V192 ce n'est **plus** une condition d'affichage sur la carte : un lieu coop visible y figure sans être passé par mednum ; cette règle ne commande que le référencement national (et donc l'identifiant mednum) |

**Label de lieu « Conseillers numériques » (V197, 03/11/2026).** Ce label n'est
pas une saisie : la Coop le dérivait à son export (`lieux-publies.query.ts`), et
il nous parvenait par le fichier national. Depuis V162 (`api.carto` lit le seul
registre) puis la bascule sur le fichier national hors Coop (!1042, 27/10), il
avait disparu de tous les lieux — dernier fichier complet du 26/10 : 7 237 lieux
Coop labellisés. Depuis V198 ([DS-ADR-004](../../adr/004-valeur-derivee-calculee-jamais-stockee.md)),
il est calculé par la vue de référence `main.lieu_dispositifs` (dispositifs
déclarés ∪ dérivés), **jamais stocké au registre** :
`dispositifs_publics` (au moins un conseiller en poste **affiché**, `expose` ET
`est_cn`) est lu par `api.carto` et l'open data — 5 095 lieux publiés ;
`dispositifs_internes` (au moins un conseiller en poste en activité, **masqué ou
non**) est destiné à MIN — 5 402 lieux publiés (base dev, 03/11/2026). ⚠️ MIN
lit encore `main.lieu_inclusion.dispositif_programmes_nationaux` (déclarés
seuls) tant que sa PR de bascule n'est pas déployée.

#### Pourquoi ces ~711 lieux sont arrivés — l'enchaînement, en trois temps

Attribuer cette arrivée au seul retrait de l'identifiant mednum est incomplet, et
ne permet pas de répondre aux questions reçues depuis.

1. **Avant.** Un lieu coop n'obtenait une référence nationale que si la Coop le
   transmettait à mednum — ce qu'elle ne faisait que pour les lieux où un
   médiateur exerçait encore (`lieux-publies.query.ts`, condition retirée depuis).
   Les autres n'avaient aucune référence, et le filtre d'alors l'exigeait : ils
   n'étaient pas publiables. **C'est là qu'était la cause de leur absence**, et
   elle était chez la Coop, pas chez nous.
2. **Entre-temps.** Le détour par le fichier national a disparu des deux côtés :
   nous lisons les lieux coop **directement** dans ses données (#1724, V153/V162)
   et nous prenons le fichier national **sans sa partie Coop** (#2167). La
   transmission de la Coop vers mednum ne commande donc plus rien chez nous —
   elle ne décide que du référencement national, c'est-à-dire de l'identifiant.
3. **Aujourd'hui.** La publication d'un lieu coop repose sur le **seul**
   interrupteur de partage, et **n'exige aucun médiateur en activité**.

Conséquence à connaître avant d'instruire un signalement : **702 des 710 lieux de
cette population n'ont aucun médiateur en activité** (mesure du 02/11/2026 sur la
base de développement, à confirmer en production). Une fiche de lieu publiée sans
aucun médiateur n'est donc pas une anomalie — c'est le régime normal depuis le
29/10/2026. Reste une question produit, non tranchée à ce jour : *publie-t-on un
lieu dont le partage est demandé mais dont aucun professionnel n'est déclaré en
activité ?* Le système répond oui.

**Ce que vaut un `NULL` : non publié.** `visible_pour_cartographie_nationale`
est un `BOOLEAN` **nullable, sans valeur par défaut**
(`V069_20260521__schema_lieu_inclusion.sql:33`). Les deux filtres publics
excluent le `NULL`, et ce n'est pas un accident de rédaction :

| Interface | Prédicat exact | Effet sur un `NULL` |
|---|---|---|
| `api.carto` | `li.visible_pour_cartographie_nationale = true AND li.deleted_at IS NULL` (V192, l. 124) | `NULL = true` vaut `NULL` → ligne écartée |
| `opendata.lieux_mednum` / `opendata.lieux_geojson` | `li.deleted_at IS NULL AND li.visible_pour_cartographie_nationale` (V187, l. 86 et 130) | prédicat `NULL` → ligne écartée |

Aucun écrivain connu ne **pose** un `NULL` : le flux national naît allumé
(`TRUE` positionnel à l'INSERT, `etl/load/carto_integration_lieux.py` étape 3)
et n'écrit ensuite que `TRUE`/`FALSE` (étapes 1b et 4) ; MIN écrit toujours un
booléen (création, réglage de visibilité, suppression). Un `NULL` est donc un
**stock hérité** : l'état d'un lieu dont personne n'a jamais tranché le partage.
Le chemin d'héritage le plus probable est la bascule V162, qui a recopié le
drapeau coop tel quel sur les lignes coop du registre — non vérifié ici, le
schéma coop ne nous appartenant pas. La double écriture coop n'est pas
vérifiable depuis ce dépôt (assertion 🤝).

**Décisions produit, 29 et 30/10/2026 (PO)** : on publie **par défaut**, sauf
demande explicite de non-publication, et on **ne bascule pas** le stock existant
d'un coup.

Mais le `NULL` n'est **pas** « le produit n'a pas encore tranché ». Par la règle
des trois écrivains (§ 1.3), tout lieu a un écrivain désigné : un `NULL` signifie
donc que **cet écrivain ne s'est jamais exprimé**. C'est un défaut de cohérence,
pas une décision en attente. Cas par cas :

| | Statut | Ce que ça veut dire |
|---|---|---|
| `NULL` + **coop** | **se lit comme un `false`** (décision PO du 30/10/2026) | l'interrupteur de partage n'a jamais été posé. Ne pas normaliser en `false` en base : ça ne changerait rien à l'affichage et effacerait la distinction « jamais écrit » / « refusé », seul signal exploitable par la vérification de cohérence |
| `NULL` + **externe** | **non produit, mais pas toujours réparé** | rien ne pose un `NULL` : à la création le lieu naît `TRUE`, et `SQL_REACTIVER_PRESENTS` le repasse à `TRUE` au run suivant (`visible IS DISTINCT FROM TRUE`). En revanche `SQL_DESACTIVER_ABSENTS` exige `visible IS TRUE` : un `NULL` externe **absent du fichier** n'est touché par personne et reste `NULL` indéfiniment |
| `NULL` + **touché par MIN** | **impossible en principe** | MIN écrit toujours un booléen à ses trois points d'écriture. Si le cas existe, c'est la signature du transfert de responsabilité non assumé décrit ci-dessous |

Conséquence à ne pas perdre de vue : si ce stock tient aujourd'hui des doublons
hors de la carte, c'est **par accident et non par garde-fou**. On ne peut pas s'y
appuyer, et l'accident disparaîtra le jour où le défaut sera corrigé — d'où
l'ordre : dédoublonner d'abord.

Le chemin d'héritage le plus probable reste la bascule V162 (recopie du drapeau
coop sur les lignes coop du registre) — non vérifié ici, le schéma coop ne nous
appartenant pas. La volumétrie n'est pas mesurée dans ce document : c'est une
requête de lecture sur la production.

### Le transfert de responsabilité non assumé

`GARDE_LIGNE_EXTERNE` teste `updated_at_min IS NULL` : **toute** écriture de MIN
fait sortir un lieu du pilotage machine, y compris la correction d'une faute de
frappe dans son nom. La garde ne distingue pas « MIN gère ce lieu » de « MIN a
touché ce lieu ».

D'où un cas où plus personne ne répond : un lieu externe, allumé par la machine,
dont un gestionnaire corrige le nom dans MIN, puis qui disparaît du fichier
national. La machine n'a plus le droit de l'éteindre, et aucun humain n'a jamais
décidé qu'il devait rester visible — il reste publié indéfiniment. Le cas coop
est différent et légitime : `structure_coop_id` signifie qu'un médiateur gère le
lieu, donc qu'un écrivain désigné existe.

Deux pièges pour qui voudra détecter ce cas :

- la colonne **`source` est inutilisable** sur cette population : MIN l'écrase
  avec sa propre valeur à ses trois points d'écriture. Le nom de la source
  d'origine ne survit que dans le **préfixe de l'identifiant mednum**, les
  segments étant de la forme `<Source>_<idLocal>` ;
- la colonne ne dit pas si MIN a réglé *la visibilité* ou modifié autre chose.
  Un contrôle fondé sur le seul `updated_at_min` signalerait aussi les
  gestionnaires qui ont **sciemment** rendu le lieu visible. Seul
  `source.min__evenements` sait quelle colonne une écriture MIN a touchée.

**Délai d'affichage sur la carte** : le site de la carte nationale garde sa
propre copie des données lues sur `api.carto`. Cette copie **n'a pas de TTL** :
elle est invalidée par le DAG `carto-cache-reset`, déclenché soit par les imports
quotidiens, soit — depuis **#2027** — par le DAG planifié
`carto-cache-reset-lieux-modifies` (`*/10 * * * *`, production uniquement). Ce
dernier déclenche un reset dès qu'un lieu porte un `updated_at_min` ou un
`updated_at_coop` postérieur au dernier reset réussi
(`SQL_LIEU_MODIFIE_DEPUIS`, `etl/core/carto_cache.py`). Une édition faite dans
MIN ou par la double écriture coop — y compris un masquage ou une suppression,
qui posent `updated_at_min` — atteint donc la carte en **une dizaine de
minutes**, et non plus en quelques heures.

Garde-fous contre les resets rapprochés, tous dans
`carto-cache-reset-lieux-modifies-dag.py` :

- **watermark partagé** (Variable Airflow `CARTO_CACHE_RESET_DERNIER_SUCCES`,
  posée par la tâche de reset juste avant un POST réussi, quel qu'en soit le
  déclencheur) : un reset fait par `carto-dag-import` ou `aidants-connect-dag`
  couvre les éditions antérieures, pas de doublon ;
- **pas de déclenchement** si un run `carto-cache-reset` est déjà en file ou en
  cours, ni moins de `INTERVALLE_MINIMUM` (5 min) après le dernier reset : les
  éditions restent au-delà du watermark et sont rattrapées au tick suivant ;
- `max_active_runs=1` sur les deux DAGs ;
- **sans watermark** (premier déploiement, Variable effacée ou illisible) : un
  reset est déclenché sans condition — seul choix qui ne rate aucune édition.

⚠️ Le ticket #2027 est encore **ouvert** côté GitHub alors que le code est sur
`main` (vérifié le 30/10/2026) : à clore par son auteur, pas par une MR de
documentation.

**Pour un lieu géré par un outil** (coop : `structure_coop_id` ; MIN :
`updated_at_min`), la visibilité carte = son drapeau
`visible_pour_cartographie_nationale`, décision du médiateur ou du
gestionnaire ; le `carto_id` est conservé même masqué. Le cycle de vie
automatique du carto-dag (extinction nocturne quand un record disparaît du
fichier national, réactivation quand il revient) est **restreint aux lignes
externes** (`structure_coop_id IS NULL AND updated_at_min IS NULL`,
`etl/load/carto_integration_lieux.py`) et ne rallume jamais un lieu supprimé :
le fichier national ne peut ni éteindre ni rallumer un lieu qu'un humain gère.
Un lieu créé dans MIN sans `carto_id`, comme un lieu coop tout juste inscrit,
**apparaît désormais sur la carte sans attendre mednum** (V192, #1495 levé) : sa
visibilité est son drapeau, pas la présence d'un identifiant. Il recevra son
identifiant mednum plus tard, quand le fichier national le décrira — c'est une
corrélation qui s'ajoute, plus une condition d'existence.

**La suppression est une pierre tombale** (#2174) : le flux national ne recrée
jamais un lieu supprimé et n'écrit plus dedans — ni ses données (étape 2), ni
son déréférencement (étape 4), ni sa réactivation. La clef de cette tombale est
le **segment** d'identifiant porté par `main.lieu_appariement`, pas
l'identifiant composite : celui-ci se recompose à chaque fusion faite ou défaite
en amont, et les étapes 0b/0c doivent pouvoir le retirer à son porteur — même
supprimé — puisque la contrainte UNIQUE n'est pas déférable. Un appariement
`rejete` ou `a_valider` ne vaut pas tombale : c'est l'échappatoire si un segment
est réattribué en amont à un autre endroit. À l'inverse, une paire `valide`
(ou `auto`) vers un lieu supprimé ne se contente pas d'empêcher la naissance :
la fiche externe qui porte déjà le record perd son identifiant (étape 0d,
#2233) et sort de la carte. Apparier un record à un lieu supprimé, c'est dire
qu'il n'a plus sa place sur la carte, comme l'apparier à un lieu Coop masqué.
Un lieu vivant apparié au même record l'emporte (0c), et une fiche reprise dans
la Coop ou MIN n'est pas touchée. Trois lieux supprimés **dans la
Coop** le 25/09/2026 avaient ainsi été recréés par le run du lendemain — leur
`deleted_at` au registre égale `coop.lieu_inclusion.suppression` à la
milliseconde, signature de la double écriture, et `updated_at_min` est nul sur
les trois.

### 2.5. Sondes et contrôles

- `main.lieu_divergences_coop` : **indicateur**, plus anomalie (#2102, § 2.2).
  Volume des corrections MIN en attente de revue par un médiateur
  (`referentiel_edited_by = 'min'`) ; à investiguer seulement une divergence hors
  `contact.*` sur une ligne jamais touchée par MIN (`updated_at_min IS NULL`).
- **Vérification quotidienne** `verification-coherence-lieux-coop` (08:00,
  `etl/coherence_lieux_coop.py`, #2102), en **lecture seule** : constate trois
  cas qui ne devraient pas arriver — (1) un lieu coop vivant absent du registre
  (un chemin d'écriture coop a contourné la double écriture), (2) une
  inscription orpheline, ligne vivante du registre dont le lieu coop n'existe
  plus (#1950), (3) **une inscription supprimée sous un lieu coop vivant**
  (27/10/2026) : la ligne registre existe mais porte un `deleted_at`, et
  `updated_at_min IS NULL` — aucune main de MIN ne l'a jamais touchée, donc
  aucune décision humaine ne l'explique. Le cas 1 ne le voyait pas, cherchant
  l'absence de ligne quand la ligne est là : c'est l'asymétrie sur `deleted_at`
  entre les deux premières requêtes (les orphelines le filtraient, l'absence du
  registre non). Le lieu manque pourtant à MIN et à la carte. Cas 1 et 3 restent
  **disjoints** — causes et actions correctives différentes, aucun lieu compté
  deux fois. Verdict **OK** ou **NOK** publié sur Mattermost (comptes et
  jusqu'à 20 identifiants par cas) ; un NOK fait échouer la tâche. **Rien n'est
  corrigé** : c'est un humain qui instruit, avec l'équipe Coop. Un lieu
  supprimé ou corrigé par MIN n'est jamais signalé — la suppression MIN d'un
  lieu coop reste légitime (§ 2.2), et `updated_at_min` est sa seule marque,
  MIN ne signant pas ses suppressions par `source`. Le même DAG porte la tâche
  `tests_main` (tests qualité, mode warn). Les trois cas sont à **0 en
  production** au 27/10/2026, sur 12 850 lieux Coop vivants : le verdict
  quotidien est un OK sincère, et le troisième cas est un contrôle préventif.
- Spécifications exécutables sur base (`DATABASE_URL=… pytest tests/carto
  tests/coop`) : `tests/carto/cas_cycle_de_vie_lieux.yml` (cycle de vie carto,
  16 cas, exécute le SQL réel de la tâche) et
  `tests/coop/test_coherence_lieux_coop.py` (les trois cas détectés sans aucune
  écriture ; un lieu corrigé ou supprimé par MIN ni signalé ni touché).
- Script rejouable : `controle_sante_lieux_temporaire_20260915.sql` (racine du repo,
  `psql $PROD_URL -f …`) — 7 sections, lecture seule. ⚠️ Ses sections 2 et 3
  datent d'avant #2102 : elles comptent comme anomalies des écarts désormais
  légitimes (corrections MIN).

> **Ces spécifications exécutables ne sont pas lancées par la CI.**
> `.gitlab-ci.yml` exécute `tests-unitaires/` (sans base) et `docs-guard` ;
> **aucun job n'exécute `tests/`**. Elles sont donc lancées à la main, contre la
> base que pointe `DATABASE_URL` — en pratique une base de développement, jamais
> la production. Une assertion peut donc être verte ici et fausse en production,
> ce qui est arrivé. La matrice de preuve en fait son constat structurel
> d'entrée et son action **A-01**.

---

## 3. Les personnes

### 3.1. Les sources

1. **id-poste / CoNum** (`schema-idPoste.py`, bi-mensuel, CSV sur S3) : personnes,
   postes, contrats, subventions. Détails :
   [`conseillers-numeriques.md`](../sources/conseillers-numeriques.md) et
   [`id-poste-regles.md`](id-poste-regles.md).
2. **Aidants Connect** (`aidants-connect-dag.py`, 05:00, API) : aidants et
   organisations. Détails : [`aidants-connect.md`](../sources/aidants-connect.md).
3. **La Coop** : depuis août 2026 (#1707, ADR-002), **le coop-dag n'écrivait plus
   les personnes** (il est supprimé depuis #2102) ; c'est l'application coop qui écrit directement `main.personne`
   et `main.personne_affectations_emploi` (`ensurePersonneMain.ts`,
   `ensureAffectationEmploiMain.ts`), avec rapprochement par email quand le
   `coop_id` n'est pas encore posé.
4. **Réconciliation** (`personne-reconciliation-dag.py`, 11:00) : photo quotidienne
   des doublons intra-source (non fusionnables) + **fusion automatique** des
   doublons complémentaires sous gardes strictes (même nom+prénom normalisés,
   affectation active sur la même structure des deux côtés, aucun chevauchement
   d'identifiants, paire non ambiguë), journalisée dans `audit.personne_merge_log`.

### 3.2. Le modèle

`main.personne` porte **un identifiant unique par système amont** — `coop_id`,
`cn_pg_id`, `conseiller_numerique_id`, `aidant_connect_id` — c'est le cœur du
rapprochement inter-sources. S'y ajoutent :

- les drapeaux de rôle (`is_mediateur`, `is_coordinateur`, `is_referent_ac`, …) ;
- un `updated_at` **par source** (`updated_at_ac`, `updated_at_coop`,
  `updated_at_idposte`) pour l'arbitrage de fraîcheur ;
- `is_visible` (choix de confidentialité, V062) ;
- `deleted_at` / `deleted_by` (soft delete, V033).

Le cycle de vie n'est **pas** porté par `main.personne` mais par ses satellites :
`personne_affectations_emploi` (personne ↔ structure administrative, avec
`est_active` par source), `personne_affectations_lieu` (personne ↔ lieu, cf.
§ 3.6), `main.contrat` (CoNum : `date_debut`, `date_fin`, `date_rupture`),
`main.poste`.

### 3.3. Politiques de mise à jour, par source

| Source | Politique |
|---|---|
| Aidants Connect | update conditionnel par fraîcheur (`WHERE updated_at_ac` amont > local), insert `ON CONFLICT DO NOTHING` pour les nouveaux |
| id-poste | « ne pas écraser » : `COALESCE(valeur locale, valeur import)` + fusion JSONB du contact ; postes/contrats en `ON CONFLICT DO NOTHING` |
| Coop | garantie d'existence au moment du besoin (« la coop n'assure PAS une synchro continue de main.personne ») |
| Fusions | uniquement le DAG réconciliation (auto, gardé) et MIN (fusions de structures) |

### 3.4. Les trois notions d'« activité » (⚠️ non alignées)

1. **Emploi** : `personne_affectations_emploi.est_active`, par source —
   recalculée pour `idposte` à chaque import **depuis les contrats**
   (`date_rupture IS NULL`), pour toutes les affectations idposte (piège n° 1) ; posée par l'API pour `aidants-connect` ; posée par
   l'application pour `coop`.
2. **Présence en lieu** : `personne_affectations_lieu.est_active` — vue **temps
   réel** sur `coop.mediateurs_en_activite` (période non supprimée, fin nulle ou
   future).
3. **Contrat CoNum** : `main.contrat.date_rupture`.

Seule la 3ᵉ alimente mécaniquement la 1ʳᵉ, et seulement pour la source
`idposte`. Une source ne peut pas éteindre l'affectation posée par une autre :
**un CN à contrat rompu garde l'emploi déclaré dans la coop tant que celle-ci ne
le clôt pas**. Depuis V186 (#2126), la carte ne s'appuie plus sur cet emploi
pour le maintenir visible : il est masqué tant qu'il n'a pas confirmé sa
visibilité après la rupture (critère `rupture_sans_choix`, § 3.5).

### 3.5. Apparition / disparition, interface par interface

**Carte nationale** — règle formalisée dans la vue
`main.personne_visibilite_carto` (V165), une ligne par (personne, lieu), avec un
`motif_exclusion` lisible :

```
expose = lieu_actif  ET  compte_coop_actif  ET  visible_coop  ET  emploi_autorise
         ET  NON rupture_sans_choix
```

| Critère | Signification |
|---|---|
| `lieu_actif` | au moins une période `coop.mediateurs_en_activite` en cours sur ce lieu |
| `compte_coop_actif` | `coop.users.deleted IS NULL` |
| `visible_coop` | la personne n'a pas choisi d'être masquée (`coop.mediateurs.is_visible`) |
| `emploi_autorise` | aidant AC, **ou** ex-CN ou CN (`a_ete_cn`) *avec* emploi actif hors AC, **ou** ni l'un ni l'autre (déclaratif) |
| `rupture_sans_choix` (V186) | au moins une rupture passée, aucun contrat actif, et pas de choix de visibilité depuis la dernière rupture — détail ci-dessous |

**Être conseiller numérique : deux notions distinctes (V196).** `est_cn` =
affectation `idposte` **active** (`personne_affectations_emploi.source = 'idposte'
AND est_active`, donc contrat non rompu, P-03) — même règle que la Coop
(`conseillersNumeriquesUserIdsSql`). Depuis V198, cette règle n'est écrite qu'une
fois, dans la vue `main.conseiller_numerique_en_poste`, lue aussi par
`min.personne_enrichie` ([DS-ADR-004](../../adr/004-valeur-derivee-calculee-jamais-stockee.md)). Il pilote le **libellé** « Conseiller
Numerique ». `a_ete_cn` = identifiant CoNum renseigné (`conseiller_numerique_id`
ou `cn_pg_id`, jamais effacé) : « a été ou est CN ». Il ne sert qu'au critère
`emploi_autorise`, qui exige d'un ex-CN un emploi actif. Jusqu'à V196, `est_cn`
portait ce second sens : un ex-CN resté médiateur gardait le libellé
« Conseiller Numerique » (121 personnes, 460 couples personne × lieu publiés au
03/11/2026) ; il est désormais « Médiateur numérique » (ou « Aidant Connect »
seul). Aucune exposition n'a changé.

**Masquage après rupture (V186, #2126) — règle partagée avec la Coop.** La date
de rupture arrive de façon asynchrone par le DAG idposte ; un ex-CN gardait
jusque-là sa place sur la carte grâce à l'emploi qu'il déclare dans la coop,
souvent sur la structure même où son contrat a été rompu. La règle, écrite à
l'identique des deux côtés :

```
rupture_sans_choix =
      au moins une date_rupture passée
  ET  aucun contrat actif
  ET  (coop.mediateurs.visibilite_choisie_le IS NULL
       OU antérieur à minuit, heure de Paris, de la dernière rupture passée)

contrat actif = (date_debut NULL ou passée) ET pas de date_rupture passée — date_fin ignorée
« passée »    = au plus tard aujourd'hui, jour calendaire de Paris
```

Tant que c'est vrai, la Coop affiche à la personne un **écran bloquant** qui lui
demande si elle exerce encore ; `visibilite_choisie_le` (timestamp UTC, posé
par la Coop) est renseigné par cet écran et par le réglage de visibilité
habituel. Il valait NULL pour tous au départ, sans rattrapage : au déploiement,
**376 personnes** quittent la carte (base dev, 21/10/2026 : 2 323 → 1 947
personnes exposées) et y reviennent dès qu'elles répondent « j'exerce encore ».
Le motif `rupture_sans_choix_visibilite` vient après `masque_coop` : une
personne qui s'est elle-même masquée garde ce motif. La règle porte sur les
contrats, pas sur le statut CN. Côté Coop : PR coop-mediation-numerique #683
(`rupture-en-attente.ts`).

⚠️ **`main.personne.deleted_at` ne figure pas dans cette liste, et c'est
délibéré.** V170 l'y avait ajouté le 22/09/2026 (critère `personne_active`), par
analogie avec la doctrine V167 sur les lieux ; V171 l'a retiré le jour même,
après mesure. L'analogie ne tient pas : `deleted_at` est un marqueur **de
source** — hérité des anciens imports (Aidants Connect jusqu'à V043, Coop), MIN
par ailleurs — et n'est jamais effacé quand une autre source continue de faire
vivre la personne. Sur les 154 personnes que V170 retirait de la carte :

| | |
|---|---:|
| emploi actif hors `aidants-connect` | 154 / 154 |
| contrat CoNum non rompu | 129 / 154 |
| mise à jour coop **postérieure** au `deleted_at` | 154 / 154 |
| `deleted_by` = `{aidants-connect}` seul | 144 / 154 |

Cas témoin, personne 1549 : `deleted_at` posé le 27/10/2022 par
`aidants-connect`, affectations `coop` et `idposte` actives, compte coop vivant
et visible, contrat CoNum 2023-09-26 → 2026-09-25 sans rupture. Conseillère
numérique en poste, que V170 retirait de la carte.

La colonne `personne_active` subsiste dans la vue (on ne retire pas une colonne
par `CREATE OR REPLACE`), **informative uniquement** : son commentaire SQL le
dit. Exclure les personnes réellement parties reste un besoin ouvert, mais
demande un signal fiable — absence d'emploi actif toutes sources confondues — et
un arbitrage métier ; encodé en `manque` dans la spec
(`manque_personne_reellement_partie`).

S'y ajoutent les critères côté lieu (§ 2.4). Conséquence structurelle : **la
carte n'affiche que des personnes ayant un compte Coop** — `lieu_actif` passe
par `coop.mediateurs_en_activite` joint sur le `coop_id` (§ 3.6) ; le critère
`compte_coop_actif` couvre, lui, le compte qui a existé puis a été supprimé.
Email et `is_visible` sont lus **en direct dans le schéma coop** (pas de
lag). Le téléphone l'est aussi, mais n'est plus publié depuis V204 (§ 3.7).

L'**adresse publiée** vaut `COALESCE(coop.users.email,
contact->'idposte'->>'mail_pro')` : champs professionnels uniquement. Le repli
sur `contact->'idposte'->>'mail_perso'` a été retiré par V170 — même règle que
côté MIN pour la fiche aidant. Garde plus que correction : une personne publiée
ayant par construction un compte Coop dont l'adresse est renseignée, ce repli
n'était atteint par aucune ligne publiée à la mesure du 2026-09-22. Attention en
revanche : une même adresse peut être enregistrée **des deux côtés** (Coop et
`mail_perso`), auquel cas elle reste publiée — le filtre porte sur le champ
d'origine, pas sur la valeur.

Spécification exécutable : `tests/carto/cas_visibilite.yml` ; contrôle du
périmètre servi : `scripts/rapport_exposition_carto.sql` ; vulgarisation et
manques connus : `docs/reference/regles/visibilite-api-carto-20260914.md` (racine du repo).

**Recherche de médiateurs par nom (carte)** — `api.get_carto_mediateur`
(barre de recherche de la carte, route cartographie `/api/mediateurs/search`)
applique la même règle depuis V206 (GitLab #240) : un médiateur n'est
trouvable que sur les lieux où `personne_visibilite_carto.expose` est vrai, le
lieu étant publié (`visible_pour_cartographie_nationale` ET `deleted_at IS
NULL`) et porteur d'un `structure_cartographie_nationale_id` (clé `id` du
contrat). Avant V206, elle filtrait sur la copie figée `main.personne.is_visible`
et sur « emploi actif hors AC », sans `lieu_actif`, `rupture_sans_choix` ni
`deleted_at` du lieu. Mesure sur une copie de la prod du 2026-12-13 : 1 025
personnes trouvables avant, 786 après ; 258 retirées (113
`rupture_sans_choix_visibilite`, 107 `lieu_inactif`, 38 `masque_coop` en premier
motif — 69 masquées dans la Coop au total), 19 ajoutées (8 masquées à tort par
la copie, 11 AC ou « autre médiateur » sans emploi hors AC, admis par
`emploi_autorise`).

**MIN** — tout passe par la vue `min.personne_enrichie` (V092), jamais
`main.personne` en direct :

- listes et compteurs : `est_actuellement_mediateur_en_poste` **OU**
  `est_actuellement_aidant_numerique_en_poste` ;
- « en activité » = au moins une affectation emploi `est_active` ; le filtre UI
  « anciens » est le seul moyen de voir les sortants ;
- `est_actuellement_conseiller_numerique` = affectation `idposte` active, donc
  **piloté par `date_rupture`** ;
- ⚠️ ni la vue ni les loaders ne filtrent `deleted_at` : une personne
  soft-deletée avec une affectation encore active **reste listée** (seul le
  loader des doublons filtre).

**Dataviz / Metabase** — vues personnes supprimées par V208 (#2053).

### 3.6. Le lien personne ↔ lieu ↔ structure

- **personne ↔ structure** : `main.personne_affectations_emploi`, table physique,
  trois écrivains distingués par `source` (`idposte`, `aidants-connect`, `coop`),
  upsert idempotent, jamais de DELETE.
- **personne ↔ lieu** : `main.personne_affectations_lieu` est une **VUE temps
  réel** sur la coop depuis V151 (l'ancienne réplique quotidienne créait un jour
  de lag et des liens morts) :
  `coop.mediateurs_en_activite → coop.mediateurs → main.personne (par coop_id)`
  et `→ main.lieu_inclusion (par structure_coop_id)`.
- Conséquence directe : **une personne sans `coop_id` n'a aucun lieu, donc
  n'apparaît jamais sur la carte** — quel que soit son statut CN ou AC.
- **lieu ↔ structure** : il n'existe **plus de lien direct** (le compteur
  `emplois` des lignes coop est NULL depuis V158 ; l'association lieu ↔ SA est
  une projection « lâche » de `structure_coop_id`, cf. #1711). La chaîne passe
  obligatoirement par la personne.
- **« lieu de ma structure » dans MIN** (`conditionLieuDeLaStructure`, seule
  définition pour le listing, le tableau de bord structure et les droits de
  modification depuis SEPT #2092) : une personne employée par la structure y
  est affectée, **ou** un médiateur Coop y a eu de l'activité pendant son
  emploi dans la structure (chevauchement des périodes Coop). Un lieu quitté
  reste à la structure ; un lieu fréquenté par un ancien salarié pour un autre
  employeur n'y est pas. L'historique n'existe que pour les lieux coop.

### 3.7. Les coordonnées des personnes (nom, email, téléphone)

**Où elles sont stockées.** `main.personne` porte le nom/prénom et un JSONB
`contact` organisé **par source** : `contact->'coop'` (email, téléphone du
compte Coop), `contact->'idposte'` (`mail_pro`, `mail_perso`, `telephone` du
dossier CoNum), etc. Ce sont les données personnelles à protéger (cf.
mémoire/doctrine : les données SIRENE sont publiques, les contacts des
médiateurs ne le sont pas).

⚠️ **Depuis V164, `contact->'coop'` et `main.personne.is_visible` sont des
copies GELÉES** : plus personne ne les écrit. La vérité vivante est dans le
schéma coop (`coop.users.email`, `coop.users.phone`, `coop.mediateurs.is_visible`).

**Qui affiche quoi, et depuis où :**

| Interface | Nom | Email / téléphone | Condition d'affichage |
|---|---|---|---|
| **Carte** (`api.carto`) | `main.personne` (prenom/nom) | email **en direct** `coop.users.email`, **repli** `contact->'idposte'->>'mail_pro'` (`mail_perso` exclu, V170) ; **aucun téléphone** depuis V204 | seulement si la personne est exposée (§ 3.5) — donc jamais si elle s'est masquée |
| **MIN** (fiche médiateur) | `min.personne_enrichie` | le JSONB `contact` — **dont la clé `coop` gelée** (V164) : risque de coordonnées périmées | accès restreint gestionnaires |
| **Opendata** | — | **aucune coordonnée personnelle** : seuls les contacts *du lieu* (`lieu_inclusion.contact`) sont publiés | — |

À bien distinguer : le **contact du lieu** (`main.lieu_inclusion.contact` —
téléphone/courriels/site web de la structure, donnée professionnelle publique,
cf. § 2.3) et le **contact de la personne** (ci-dessus). Sur la carte, la fiche
d'un lieu montre les deux : le contact du lieu, et la liste de ses médiateurs
exposés avec leur email.

**Pas de téléphone de médiateur publié (V204, 10/12/2026, #2431).** Le numéro
du compte Coop (`coop.users.phone`) remonte de ProConnect et est souvent
personnel : des médiateurs se plaignaient de le voir sur la carte sans l'avoir
choisi. `api.carto.mediateurs` ne porte plus la clé `telephone` ; la cartographie
avait déjà cessé de l'afficher. `main.personne_visibilite_carto.telephone` reste
calculée (vue interne, non exposée). Mesuré sur la base locale le 10/12/2026 :
4 824 téléphones retirés sur 6 573 médiateurs publiés, aucun autre écart. Le
téléphone d'accueil du lieu reste publié. Côté Coop, la récupération du
numéro depuis ProConnect relève de l'équipe Coop.

**Conséquence pratique** : pour corriger un email affiché sur la
carte, la personne modifie **son compte Coop** (effet au prochain
rafraîchissement de la carte, une dizaine de minutes depuis #2027, § 2.4). Une coordonnée fausse dans MIN
peut en revanche venir de la copie gelée ou du dossier CoNum d'époque — cf.
piège n° 9.

---

## 4. Pièges et dettes connus

1. **Aucun flux ne désactive une personne disparue d'un export amont**, sauf
   id-poste. Les écrivains sont en upsert ; la disparition amont est
   silencieuse (la ligne et ses affectations restent en l'état). Depuis le
   2026-10-20, id-poste recalcule **toutes** ses affectations depuis
   `main.contrat` (rechargé en entier) : une personne sortie de l'export, ou un
   couple quitté pour une autre structure, perd son affectation active. Avant,
   seuls les couples du fichier étaient recalculés (114 affectations restées
   actives à tort sur la base du 08/10/2026). Contrepartie : un export partiel
   désactiverait massivement, d'où la garde de volume en tête de run (baisse
   de plus de 5 % des contrats ou des contrats non rompus face à la base
   cible → run bloqué avant tout TRUNCATE ; seuil distinct de celui du
   rapport CI/CD, cf. [guide de l'orchestrateur](../../guides/ci-cd-orchestrator.md#deux-seuils-rapport-cicd-et-garde-du-dag-cible)).
2. **CN à contrat rompu : affectation `coop` encore active** (~230 au
   17/09/2026) tant que la coop ne la clôt pas (§ 3.4). Depuis **V186**
   (#2126, oct. 2026) ils ne sont plus pour autant visibles sur la carte : il
   leur faut confirmer leur visibilité après la rupture (`rupture_sans_choix`,
   § 3.5). L'affectation reste fausse pour MIN et les statistiques. Les « autres
   médiateurs » (déclaratifs) n'ont, eux, aucun contrôle d'activité.
3. **`deleted_at` personne ignoré** par `min.personne_enrichie` (§ 3.5).
4. **Grants `sonum` sur `main.personne` posés à la main en base, hors Flyway**
   (cf. `ensurePersonneMain.ts` côté coop) — non reproductibles sur un
   environnement neuf. Même sujet de gouvernance que le rôle `sonum`
   propriétaire côté lieux (§ 2.2) — reliquat #1943.
5. **Fraîcheur coop polluée** : 12 086/12 708 lieux « bumpés » les 06-07/07/2026
   sans changement réel. Toute logique fondée sur `updated_at_coop` antérieur à
   cette date est suspecte ; préalable au canal carto → référentiel arbitré
   (#1943).
6. ~~**Opendata : 23 lieux masqués encore publiés**~~ — **corrigé** par **V187**
   (26/10/2026, ADR-003) : le filtre combine désormais visibilité et
   non-suppression par un `AND`, et 0 ligne publiée porte `visible IS NOT TRUE`
   (90 avant la migration). Le reliquat #1943 est levé sur ce point.
7. **Listes vides** : toujours comparer avec la convention `{} ≡ NULL` (V166) —
   une comparaison naïve fabrique de fausses divergences.
8. **Suppression physique côté coop sans écho au référentiel** (instruit le
   18/09/2026, SEPT #1950). La fusion manuelle coop écrit désormais l'écho
   (`retirerDuRegistre` → `deleted_at`, coop 11/09). Les 5 orphelins constatés
   (ids 15686, 194973, 3487, 229407, 63124) venaient du job coop
   `update-structures-cartographie-nationale` (run du 11/09, retiré du code le
   09/09) qui fusionnait les composites coop↔coop de mednum-cli sans rien dire
   au registre. Il n'y a toujours pas de FK inter-schémas. De #1950 à #2102,
   le filet retirait les orphelins (`deleted_at` posé) ; depuis #2102, la
   vérification quotidienne les **signale** (verdict NOK) sans les retirer, et
   le contrôle de santé §7 doit rester à 0.
9. **Les colonnes coop de `main.personne` ne sont plus synchronisées depuis
   le 11/08/2026** (`f372fe3`, branche personnes du coop-dag décommissionnée).
   La coop n'y écrit que `coop_id`, plus `contact->'coop'->'email'` à la
   création (`ensurePersonneMain.ts`, côté coop) ; elle tient à jour
   `personne_affectations_emploi`, pas la personne. La vérité vivante est dans
   le schéma coop (`coop.users`, `coop.mediateurs`), que la carte lit en direct
   depuis V164. Lecteurs restants de la copie :
   - `is_mediateur` / `is_coordinateur` : `min.personne_enrichie` (listes,
     compteurs et fiches MIN) — rôle potentiellement périmé ;
   - `contact->'coop'` (email, téléphone) : fiche aidant MIN
     (`AidantDetailsLoader`). MIN la
     réécrit aussi à l'édition des informations personnelles
     (`PrismaAidantRepository`) : la copie peut diverger dans les deux sens ;
   - `is_visible` : lu par `llm.personne` (Nao), `scripts/rapport_structures.py`
     et la fusion de `personne-reconciliation-dag.py` ; MIN ne s'en sert
     pas. `api.get_carto_mediateur` le lisait aussi jusqu'à V206
     (recherche par nom de la carte : médiateurs masqués dans la Coop
     trouvables, GitLab #240). 290 écarts « masqué Coop / visible copie » (et 25
     en sens inverse) sur la copie de la prod du 2026-12-13.

   À aligner : lire coop en direct, puis retirer `is_visible` (modèle Prisma
   MIN + `nao sync`) — suite de GitLab #240.
10. **Un changement d'état dans MIN retarde les données carto sur ce lieu** :
    la garde de fraîcheur de la branche données lit `updated_at` global
    (GREATEST des trois), que MIN bump aussi sur un masquage ou une suppression.
    Le fichier national ne réécrit alors les données qu'avec une `date_maj`
    postérieure à ce geste. Pratiquement inerte (le DAG tourne chaque nuit, les
    données antérieures étaient déjà appliquées) ; la correction propre serait
    une fraîcheur dédiée à l'état. Documenté, non corrigé (SEPT #1950).
11. **Le `structureId` du détail d'un lieu MIN n'est pas « la » structure du
    lieu** (§ 3.6 : aucun lien direct lieu ↔ structure). Il ne retient qu'**un**
    employeur, le premier par id parmi les affectations **actives**. Jusqu'à
    SEPT #2092 il fondait les droits de modification, d'où des lieux listés
    mais non modifiables (lieu partagé entre plusieurs employeurs, lieu coop
    quitté). Corrigé (PR MIN #2093) : les droits passent par
    `conditionLieuDeLaStructure`, comme le listing. Ne jamais fonder une
    autorisation sur ce `structureId`.
12. **Le tableau de bord d'un co-porteur reste territorial** : ses points de
    vigilance comptent tous les lieux du département affiché, y compris un
    département où la structure n'est que membre, alors que son listing n'en
    montre que les lieux de sa structure. Écart connu, soumis au PO (suite de
    SEPT #2092).
13. **Plus aucun rattrapage des écritures coop hors double écriture** (#2102,
    15/10/2026). Le filet étant supprimé, un script ou un backfill coop qui
    n'écrit que sa table laisse un écart durable, visible seulement dans
    `main.lieu_divergences_coop` (ou dans le verdict NOK de la vérification
    quotidienne s'il crée un lieu sans l'inscrire). Corollaire voulu : une suppression faite dans
    MIN sur un lieu coop tient tant qu'aucun médiateur ne réenregistre le lieu ;
    s'il le fait, la double écriture coop peut la relever (jugé légitime par la
    Coop).
14. **Un champ vide d'un fichier national plus frais écrase la valeur connue**
    (constaté le 30/10/2026, non corrigé). « Une valeur bat un vide » (§ 1.3)
    n'est pas implémentée dans le flux quotidien des lieux : la garde de
    fraîcheur passe ou ne passe pas **pour toute la ligne**, et
    `SET_DONNEES_CARTO` réécrit alors tout le bloc de données, y compris avec les
    champs absents du record. Seul `adresse_id` est protégé
    (`COALESCE(m.adresse_id, l.adresse_id)`). Les champs concernés sont
    précisément ceux que le contrat `contracts/carto__structures.yml` déclare
    `required: false` (téléphone, courriels, site web, horaires, prise de rdv,
    présentation, typologies…). Aucune décision n'est prise ici : corriger
    demanderait de choisir entre « le plus frais gagne » à la ligne et la
    protection champ par champ.

---

## 5. Index des références

**Migrations clés (lieux)** : V153 (vue d'union), V155 (`trouver_ou_creer_adresse_lieu`),
V160 (grants + re-matérialisation du stock coop), V161/V166/V176 (vue divergences,
équivalence listes vides ; V176 : `site_web` coop lu en texte ou en liste),
V162 (bascule vue → table), V163 (renommage
`lieu_inclusion_registre` → `lieu_inclusion`), V145 (filtre opendata), V158
(`emplois` NULL), V167 (`api.carto` : `deleted_at` filtré pour toutes les
origines), V184 (commentaire de la vue divergences : indicateur, plus anomalie),
V185 (compteur `mediateurs_en_activite` calculé à la lecture par les vues),
**V187** (opendata : visibilité seule, `id` du registre),
**V192** (`api.carto` : visibilité seule, `id` du registre — migration d'abord
numérotée V188 puis renumérotée V192 avant merge, un document qui citerait V188
serait à corriger).

**Migrations clés (personnes)** : V004 (schéma), V033 (soft delete), V062
(confidentialité), V064 (`updated_at` par source), V071/V072 (affectations),
V092 (`min.personne_enrichie`), V151 (affectations lieu en vue temps réel),
V165 (`personne_visibilite_carto`).

**Docs métier existantes** (ce document les référence, il ne les remplace pas) :
[`flux-globaux.md`](../../architecture/flux-globaux.md) ·
[`cartographie-nationale-metier.md`](../sources/cartographie-nationale-metier.md) ·
[`coop-metier.md`](../sources/coop-metier.md) ·
[`aidants-connect-metier.md`](../sources/aidants-connect-metier.md) ·
[`conseillers-numeriques-metier.md`](../sources/conseillers-numeriques-metier.md) ·
[`regles-survivance.md`](regles-survivance.md) ·
[`api-carto-structures-regles.md`](../../archive/api-carto-structures-regles.md) ·
[`id-poste-regles.md`](id-poste-regles.md)

**Autres documents** : [`visibilite-api-carto-20260914.md`](visibilite-api-carto-20260914.md)
(visibilité carto vulgarisée + manques),
[`contrat-coop-lieux-v2-20260909.md`](../../chantiers/1724-lieux-inclusion/contrat-coop-lieux-v2-20260909.md)
(coordination de la double écriture, volet filet caduc depuis #2102) ; à la
racine du repo, `controle_sante_lieux_temporaire_20260915.sql` (contrôle prod
rejouable).

**Tests exécutables** : `tests/carto/cas_visibilite.yml` +
`tests/carto/test_visibilite_api_carto.py` (spécification vivante de la
visibilité carto), `tests/carto/cas_cycle_de_vie_lieux.yml` +
`tests/carto/test_cycle_de_vie_lieux.py` (16 cas ; cycle de vie d'un lieu au
passage du carto-dag — exécute le SQL réel de `etl/load/carto_integration_lieux.py`),
`tests/coop/test_coherence_lieux_coop.py` (vérification sur base : les trois
cas détectés sans écriture, corrections MIN ni signalées ni touchées),
`tests-unitaires/coop/test_coherence_lieux_coop.py` (lecture seule, verdict,
message Mattermost).

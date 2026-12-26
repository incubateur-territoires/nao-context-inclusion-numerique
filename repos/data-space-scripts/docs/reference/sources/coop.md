# Coop (lecture directe du schéma `coop`, vérification `verification-coherence-lieux-coop`)

> **Statut (15/10/2026, SEPT #2102)** : le dataspace **n'importe plus rien** de la
> Coop. Le DAG `coop-import` (`coop-dag.py`) est **supprimé**. Toutes les données
> Coop sont lues en direct dans le schéma `coop` (même cluster Postgres, schéma
> Prisma de la Coop) ou écrites par l'application Coop elle-même dans `main`
> (double écriture des lieux, `ensurePersonneMain`). Seule subsiste une
> **vérification quotidienne en lecture seule** des lieux (ci-dessous). Les
> sections « Modèle de données » plus bas décrivent l'**ancien pipeline
> d'import** (code supprimé entre V144 et #2102) : elles sont conservées pour
> l'historique des règles et des colonnes, pas comme description du
> fonctionnement actuel.
>
> **Questions métier ouvertes** : voir [`questions-metier-en-cours.md`](../../chantiers/questions-metier/questions-metier-en-cours.md) (Q1-Q5, Q20-Q21).

## Vue d'ensemble

La Coop (CoopNumérique) est l'outil des médiateurs. Elle expose une API REST
(structures, utilisateurs, activités), que le dataspace **n'appelle plus** : il
lit directement les tables de la Coop.

| Donnée | Comment le dataspace la lit | Depuis |
|---|---|---|
| Activités | lues en direct dans `coop.activites` (la vue de compatibilité `main.activites_coop` a été supprimée, voir [Lire les activités](#lire-les-activites)) | V144 (#1805), V209 (#2015) |
| Lieux | `main.lieu_inclusion` (le **registre**) : la Coop y double-écrit chaque modification, dans la même transaction que `coop.lieu_inclusion`, et le lit | V153→V163 (#1724), registre qui fait foi depuis #2102 |
| Affectations personne ↔ lieu | `main.personne_affectations_lieu` = vue sur `coop.mediateurs_en_activite` | V151 |
| Coordonnées et visibilité des médiateurs | lues en direct (`coop.users`, `coop.mediateurs`) par `api.carto` | V164/V165 |
| Personnes, emplois | écrits par l'application Coop (`ensurePersonneMain`, `ensureAffectationEmploiMain`) | août 2026 (#1707) |
| Nombre de médiateurs d'un lieu | calculé à la lecture par la vue `llm.lieu_inclusion` sur `coop.mediateurs_en_activite` (les deux vues `dataviz` qui le lisaient aussi ont été supprimées par V208) | V185 (#2102), V208 (#2053) |

> **Étapes du retrait de l'import**
>
> - **#1805 (V144)** : activités plus répliquées (`build_activites_endpoint`,
>   `fetch_all_activites`, `transform_activites`, `ingest_activities` supprimés,
>   silver `staging.coop__activites` droppé).
> - **#2015 (V209)** : la vue de compatibilité `main.activites_coop` (et
>   `llm.activites_coop`) est supprimée ; MIN, Nao et les scripts lisent
>   `coop.activites` en direct.
> - **#1707 (V157, 2026-08-28)** : `insert_coordination_mediation` supprimée avec
>   la table `main.coordination_mediation` (unique consommateur `api.get_mediateur`,
>   supprimé aussi).
> - **#1724 lot 2 / #1707 (V159, 2026-08-28)** : plus d'import des structures par
>   API (`fetch_all_structures`, `transform_structures`, `geocode_new_lieux`,
>   `ingest_structures`, `build_role_index`, param `freeze`,
>   `source.coop__structures`, `source.coop__activites`, `staging.coop__structures`,
>   contrat `coop__structures`). Le DAG ne gardait qu'un filet SQL sur le
>   registre et une capture des utilisateurs sans consommateur.
> - **#2102 (2026-10-15) — le registre fait foi** (confirmé par l'équipe Coop) :
>   MIN modifie les lieux coop au registre seul ; plus rien n'écrit le registre à
>   la place de la Coop. Le DAG `coop-import` est supprimé avec :
>   - le **filet** (`etl/load/registre_lieux_coop.py`) : réalignement du registre
>     sur `coop.lieu_inclusion` (miroir métier, adresses, fraîcheur), inscription
>     des lieux coop absents, retrait des orphelins (SEPT #1950) ;
>   - le **compteur** `main.lieu_inclusion.mediateurs_en_activite`, plus écrit :
>     calculé à la lecture par les vues (V185) ; la colonne reste (Prisma MIN)
>     et son commentaire SQL la dit obsolète ;
>   - la **capture des utilisateurs** (`/api/v1/utilisateurs`,
>     `transformer_utilisateurs`, contrat `coop__utilisateurs`), sans consommateur
>     depuis V159. Les tables `source.coop__utilisateurs` et
>     `staging.coop__utilisateurs` restent en base : leur suppression est le
>     ticket SEPT #2114 ;
>   - le déclenchement du reset du cache carto (plus aucune écriture) ;
>   - la chaîne `ci-cd-coop-import` (restore, snapshots, verdict, déploiement).
>
> Règles : [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) § 2.2-2.5.

## Lire les activités {#lire-les-activites}

Une activité est un accompagnement individuel ou un atelier collectif déclaré
par un médiateur. Elle se lit dans `coop.activites`, schéma propre de la Coop
([DS-ADR-001](../../adr/001-entrepot-plateforme-applications-au-dessus.md)).
L'entrepôt n'en garde aucune copie ni vue intermédiaire depuis V209.

| Besoin | Lecture |
|---|---|
| Activités en vigueur | `coop.activites` avec **`suppression IS NULL`** (les activités supprimées restent dans la table) |
| Lieu de l'activité (registre) | `main.lieu_inclusion` joint sur `structure_coop_id = coop.activites.structure_id` ; `structure_id` vide = à distance ou à domicile |
| Médiateur dans l'entrepôt | `coop.mediateurs.id = mediateur_id`, puis `main.personne.coop_id = coop.mediateurs.user_id` (peut manquer si le médiateur n'a pas de fiche entrepôt) |
| Structure employeuse | `structure_employeuse_main_id` → `main.structure_administrative.id` : l'employeur **au moment de l'activité** (règle retenue pour filtrer par structure, #2015) |
| Nombre d'accompagnements | `accompagnements_count` (1 en individuel, le nombre de participants en collectif) |
| Thématiques | `thematiques`, codes d'énumération en `snake_case` (`aide_aux_demarches_administratives`…) |
| Bénéficiaires (comptages) | `coop.accompagnements` (`activite_id`) × `coop.beneficiaires` ; ne jamais exposer de donnée nominative |

Les deux jointures vers `main` ne dupliquent pas de ligne (`structure_coop_id`
et `coop_id` sont uniques). Volumétrie : plusieurs millions de lignes,
toujours filtrer par date ou agréger. Côté agent Nao, mêmes jointures sur
`llm.coop_activites`, `llm.lieu_inclusion`, `llm.coop_mediateurs` et
`llm.personne`.

## La vérification `verification-coherence-lieux-coop`

```
[coop.lieu_inclusion]   [main.lieu_inclusion]      (même cluster, lecture seule)
          └──────────┬──────────┘
      verifier_coherence_lieux_coop  → verdict OK / NOK sur Mattermost
                                       (NOK : la tâche échoue)
      tests_main                     → tests qualité, mode warn (branche indépendante)
```

- **Fichiers** : `verification-coherence-lieux-coop-dag.py`,
  `etl/coherence_lieux_coop.py` (`verifier_coherence`, `message_mattermost`).
- **Ce qu'elle constate**, trois cas qui ne devraient pas arriver :
  1. un lieu coop vivant (`suppression IS NULL`) **absent du registre** (aucune
     ligne avec ce `structure_coop_id`) : un chemin d'écriture coop a contourné
     la double écriture ;
  2. une **inscription orpheline** : ligne vivante du registre dont le lieu coop
     n'existe plus du tout (suppression physique sans écho, SEPT #1950) ;
  3. une **inscription supprimée sous un lieu coop vivant** : la ligne du
     registre porte un `deleted_at` alors que `updated_at_min IS NULL`, donc
     aucune décision de MIN ne l'explique.
- **Ce qu'elle fait** : rien d'autre que lire. Verdict **OK** ou **NOK** publié
  sur Mattermost (comptes, et jusqu'à 20 identifiants par cas) ; un NOK fait
  échouer la tâche. Rien n'est corrigé : les cas NOK s'instruisent avec l'équipe
  Coop. No-op si le schéma `coop` ou le registre est absent.
- **Tests** : `tests-unitaires/coop/test_coherence_lieux_coop.py` (CI : lecture
  seule, verdict, message) ; `tests/coop/test_coherence_lieux_coop.py` (sur base,
  manuel : détection des trois cas sans écriture, lieu corrigé ou supprimé par MIN
  ni signalé ni touché).

## Schedule et déclenchement

- **Schedule** : `0 8 * * *`, porté directement par le DAG (plus de chaîne CI/CD :
  une vérification en lecture seule n'a rien à restaurer ni à déployer).
- **Retries** : 0 (un NOK doit remonter tel quel). **Timeout** : 30 minutes.
- **Déclenchement manuel** : directement depuis Airflow, param `db_conn_id` ∈
  `sonum-test-db` / `sonum-dev-db` / `sonum-prod-db` (défaut prod).
- **Variables** : `MATTERMOST_WEBHOOK_URI`, `MATTERMOST_NOTIFICATION_CHANNEL`.
  Plus de token ni de connexion API Coop utilisés.

## Déploiement de #2102

L'ancien `coop-dag.py` (DAG `coop-import`) a été retiré du serveur Airflow et
son historique purgé lors du nettoyage du 2026-12-14. Depuis, `deploy-dag`
supprime du serveur les fichiers retirés du dépôt : plus d'action manuelle.

## Règle "coordinateurs sont médiateurs" (historique)

L'ancien DAG exécutait la tâche SQL `force_coordinators_to_mediators` après
l'ingest des utilisateurs :

```sql
UPDATE main.personne
SET is_mediateur = TRUE
WHERE is_coordinateur = TRUE AND is_mediateur = FALSE;
```

Elle a disparu avec l'ingest des personnes (#1707). Raison métier jamais
clarifiée — voir `questions-metier-en-cours.md` Q1.

## Périmètre API Coop

L'API Coop (`https://coop-numerique.anct.gouv.fr/api/v1/`) expose 7 endpoints,
tous en GET. **Aucun n'est plus appelé par le dataspace** depuis #2102.

| Endpoint | Importé ? | Note |
|---|---|---|
| `/api/v1/structures` | ❌ | plus importé depuis V159 — registre `main.lieu_inclusion` + lecture directe de `coop.lieu_inclusion` |
| `/api/v1/utilisateurs` | ❌ | plus importé depuis #2102 (sans consommateur depuis V159) ; tables source/staging à supprimer (#2114) |
| `/api/v1/activites` | ❌ | plus importé depuis #1805 — les activités se lisent dans `coop.activites` |
| `/api/v1/lieux-activite` | ❌ | jamais importé |
| `/api/v1/archives-v1/cras` | ❌ | voir Q2 |
| `/api/v1/statistiques` | ❌ | voir Q2 |
| `/api/v1/health`, `/api/v1/openapi`, `/api/v1/documentation` | ❌ | utilitaires (normal) |

---

> ⚠️ **Tout ce qui suit décrit l'ancien pipeline d'import** (structures retirées
> en V159, personnes en #1707, DAG supprimé en #2102) : les pointeurs vers
> `coop-dag.py` et `http_airflow.py` renvoient à du code qui n'existe plus. Ces
> sections restent comme mémoire des règles et des colonnes ; ne pas s'en servir
> pour décrire le fonctionnement actuel.

## Affectations cross-source `main.personne_affectations` (historique)

Le DAG Coop posait deux types d'affectation, selon une règle métier importante (`http_airflow.py:687-713`) :

- **`type='lieu_activite'`** — toujours, depuis `attributes.mediateur.en_activite` de chaque utilisateur.
- **`type='structure_emploi'`** — uniquement si **`cn_pg_id IS NULL` OU `conseiller_numerique_id IS NULL`** côté incoming Coop (= utilisateur pas pleinement identifié comme CoNum). Sinon, c'est `schema-idPoste` qui pose `structure_emploi` avec `source='idposte'` → évite le doublon cross-source.

Tableau cross-source consolidé : voir [`questions-metier-en-cours.md`](../../chantiers/questions-metier/questions-metier-en-cours.md) section "Notes pour doc transverse".

---

## Modèle de données — Structures

> **Format** : pour chaque champ ou groupe de champs, **comportement attendu** (INSERT / UPDATE / skip) + **règle métier** en français + pointeur code pour la mécanique exacte. La prose ne reproduit jamais les `CASE WHEN` du SQL — pour ça, lire le code (les revues répétées ont trop souvent fait dériver les paraphrases).

### Où chercher

| Étape | Référence code |
|---|---|
| Fetch + transform incoming | `etl/extract/connectors/http_airflow.py` (data_type=`coop_structures`) |
| Enrichissement SIRENE+BAN (cutoff 4 mois) | `coop-dag.py` `enrich_structures_batch` — cf [`enrichissement-sirene-ban.md`](enrichissement-sirene-ban.md) |
| UPSERT principal | `coop-dag.py` `structures_ingest` — CTE 3 branches `up_by_coop` / `up_by_ukey` / `ins` |
| Re-push SIRENE post-enrichissement | `coop-dag.py` `enrich_structures_batch` § batch UPDATE (avec `last_sirene_enrich_at`) |
| Réconciliation aval | DAG `structures-similarities-merge` (partiel : [`CONTACT_MERGE.md`](../regles/contact-personne.md)) |

### Schéma cible — `main.structure`

Schéma commun aux 4 sources. **Source de vérité** :
- [`database/data_dict.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/database/data_dict.md) (généré 2026-03-13 commit `27683c9`, fraîcheur Q17)
- [`database/MCD.svg`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/database/MCD.svg)
- Migrations `database/migrations/V*.sql` pour les évolutions post-mars 2026

Migrations qui touchent `main.structure` :
- V004 (CREATE), V025 (contraintes adresse), V026 (`edited_by`), V033 soft delete (`deleted_at`/`deleted_by`, aussi sur `main.personne`)
- V047 (`main.contact` + `main.contact_structure` séparées de `main.structure.contact` JSONB désormais déprécié — Q14)
- V059 (smart `updated_at` trigger — mitige les bumps cross-source ; fix complet via V064 et `d8ca7ab`)
- V060 (FK `import.carto.structure_id` ON DELETE SET NULL — cf doc carto), V061/V063 (vues API carto filtrées sur actifs)

### Identifiants externes par source

- `structure_coop_id` (UUID) — Coop
- `structure_ac_id` (UUID) — Aidants Connect
- `structure_tp_id` (INT) — schema-idPoste (TP = Tableau de Pilotage CoNum)
- `structure_cartographie_nationale_id` (VARCHAR ; rejet applicatif > 2 000 octets UTF-8, cf doc carto et `0a77db0`)

Index unique clé naturelle : `(siret, nom, COALESCE(adresse_id, 0))`. Marqueur source : `edited_by` ∈ `{'coop','id-poste','aidants-connect','carto'}`.

### Comportement par champ — Coop sur `main.structure`

**Identité (`siret`, `rna`, `nom`, `structure_coop_id`)**
- INSERT : depuis `attributes.*` après normalisation (strip + null si vide).
- UPDATE : jamais — `siret` et `nom` sont les composants de la clé naturelle de matching ; `structure_coop_id` est la clé du `up_by_coop`.
- Adoption croisée : la branche `up_by_ukey` **renseigne** le `structure_coop_id` (incoming Coop) sur une ligne en base créée par idposte qui n'en avait pas (cf "Stratégie de matching" ci-dessous).
- Règle : si l'identité change réellement (renommage, fusion d'établissements), on ne modifie pas la ligne existante — soit on en crée une nouvelle (clé naturelle différente), soit la réconciliation aval s'en charge.

**`adresse_id`**
- INSERT : résolution en cascade (lookup `clef_interop` → lookup `code_ban` → INSERT `main.adresse` ON CONFLICT clé naturelle → NULL si données insuffisantes).
- UPDATE : oui dans `up_by_coop` / `up_by_ukey` — sous la garde temporelle générique (cf "Stratégie temporelle").
- Règle : on suit le déménagement d'une structure mais on ne le force pas si la donnée incoming est plus ancienne que ce qui est en base.

**SIRENE (`etat_administratif`, `code_activite_principale`, `categorie_juridique`, `denomination_sirene`)**
- INSERT : depuis API INSEE batch, mappés tel quel.
- UPDATE : **pas** par les CTE `up_by_coop` / `up_by_ukey`. Mis à jour par le **batch UPDATE post-enrichissement** (`coop-dag.py` `enrich_structures_batch`, recherche `last_sirene_enrich_at = v.ts`), avec `COALESCE(incoming, existing)` — l'API INSEE peut renvoyer NULL sur un champ, on garde alors la valeur déjà en base.
- Cutoff fraîcheur : 4 mois (re-enrichir si dernier enrichissement > 4 mois). Détail dans [`enrichissement-sirene-ban.md`](enrichissement-sirene-ban.md).
- Règle : la donnée légale d'autorité (INSEE) écrase la donnée Coop, mais pas avec NULL.

**Catégories métier `TEXT[]` updatées (`typologies`, `services`, `publics_specifiquement_adresses`, `dispositif_programmes_nationaux`, `modalites_accompagnement`)**
- INSERT : depuis `attributes.<même_nom>` via `_normalize_array` (gère list, JSON string, PG-array `"{a,b}"`, string seule).
- UPDATE : oui dans `up_by_coop` / `up_by_ukey`, sous garde temporelle `incoming_ts > COALESCE(s.updated_at, s.created_at)`.
- Règle : on ne régresse pas avec une donnée plus ancienne que ce qui est en base.

**Catégories `TEXT[]` insérées mais jamais updatées (`prise_en_charge_specifique`, `frais_a_charge`, `formations_labels`, `autres_formations_labels`, `itinerance`, `modalites_acces`)**
- INSERT : oui (mêmes règles de normalisation).
- UPDATE : jamais — absentes des SET de `up_by_coop` / `up_by_ukey`.
- Règle : asymétrie non explicitement documentée. **Q20 ouverte**.

**Présentation longue (`presentation_resume`, `presentation_detail`)**
- INSERT : depuis `attributes.*`, null si vide.
- UPDATE : oui dans `up_by_coop` / `up_by_ukey`, sous garde temporelle.
- Règle : même logique anti-régression que les catégories updatées.

**Présentation utile mais figée (`horaires`, `prise_rdv`)**
- INSERT : oui.
- UPDATE : jamais.
- Règle : asymétrie non explicitement documentée — `horaires` est exactement le type de donnée qui change (extension d'amplitude, fermeture estivale). **Q21 ouverte**.

**Compteurs**
- `mediateurs_en_activite` : INSERT oui, UPDATE jamais — **Q3 ouvert** (oubli ou décision ? autre source d'autorité prime ?).
- `emplois` : INSERT oui, UPDATE oui dans les deux CTE sous garde temporelle.

**Contact JSONB**
- INSERT : oui depuis `attributes.contact`.
- UPDATE : jamais via les CTE structure.
- Règle : colonne **dépréciée depuis V047** (migration vers `main.contact` + `main.contact_structure`). Coop continue d'écrire malgré la dépréciation — **Q14 ouverte**.

**Métadata source**
- `edited_by = 'coop'` : posé à chaque INSERT / UPDATE par Coop (force, sans CASE WHEN).
- `source = 'coop-numerique'` : INSERT depuis `attributes.source` si la valeur vaut `'coop-numerique'`, NULL sinon. Jamais updaté.
- `last_sirene_enrich_at` : posé par le batch UPDATE post-enrichissement (timestamp `now()` côté DAG).
- `incoming_ts` : pas écrit en base — utilisé uniquement comme comparator (= `attributes.modification` de l'API).
- `created_at`, `updated_at` : gérés par triggers V059, jamais écrits par le DAG.

**Champs cibles non touchés par Coop**
- Identifiants des autres sources : `structure_ac_id`, `structure_tp_id`, `structure_cartographie_nationale_id`.
- Champs propres à d'autres sources : `nb_mandats_ac` (AC), `visible_pour_cartographie_nationale` (Carto), `publique` (idposte — Q16), `fiche_acces_libre` (Carto — Q16).
- Soft delete côté structure (`deleted_at`, `deleted_by`) : écrit par AC uniquement (via `is_active_ac=FALSE`). Coop écrit `deleted_at`/`deleted_by` côté **personne**, pas côté structure.

### Stratégie de matching `main.structure` — comportement attendu

3 branches en cascade dans `structures_ingest` (CTE `WITH ... up_by_coop, up_by_ukey, ins`). Pour la condition exacte de chaque branche, lire `coop-dag.py` (recherche : `up_by_coop AS`).

| Cas réel | Branche déclenchée | Action |
|---|---|---|
| Cette structure existe déjà avec ce `structure_coop_id` | `up_by_coop` | UPDATE des champs Coop (sous garde temporelle) |
| La structure existe par clé naturelle (`siret + nom + adresse_id`) mais sans `structure_coop_id` (typiquement créée par idposte) | `up_by_ukey` | UPDATE des champs Coop **+ adoption du `structure_coop_id`** |
| Aucun match | `ins` | INSERT |

**Pourquoi `up_by_ukey` ?** Cas réel fréquent : une mairie a été créée d'abord par idposte (qui ne connaît pas l'UUID Coop), puis remontée plus tard via l'API Coop. Sans cette branche, on créerait un doublon avec deux identités légales identiques. L'adoption du `structure_coop_id` Coop sur la ligne idposte unifie. Voir Q4.

**Garde temporelle générique** : les UPDATE de `up_by_coop` / `up_by_ukey` n'écrasent un champ que si `incoming_ts > COALESCE(s.updated_at, s.created_at)`. Évite la régression. Note : `updated_at` est un timestamp **global** (toutes sources confondues) — un autre DAG qui a bumpé `updated_at` sans modif métier réelle peut faire skipper une MAJ Coop légitime. Le fix `d8ca7ab` (V064) introduit `updated_at_coop`/`updated_at_idposte` côté `main.personne` pour résoudre ça côté personne ; côté structure, la mitigation passe par V059 (smart trigger qui ne bumpe que sur changement réel).

### Coordinateurs forcés en médiateurs

Tâche SQL post-ingest `force_coordinators_to_mediators` (rechercher ce nom dans `coop-dag.py`) : passe `is_mediateur = TRUE` pour toute personne ayant `is_coordinateur = TRUE AND is_mediateur = FALSE`. **Q1 ouverte** : règle métier voulue (un coordinateur exerce de fait l'activité de médiation) ou palliatif d'un bug API ?

### Garde-fous historiques (structures)

| Hash | Date | Sujet |
|---|---|---|
| `bb06430` | 22/04 | Typologies corrompues `{"['MUNI']"}` — double normalisation arrays PG (Python list → repr → re-parse) ; le merge cross-source contaminait ensuite les doublons propres |
| `30f77fa` | 21/04 | Structures avec `id_pg` skippées par `transform_coop_structures` (réputées prises par idposte, mais idposte n'importe que les structures employant un CN). Communes-mères de médiateurs non-CN perdues + affectations `structure_emploi` perdues. Dédup désormais case-insensitive |

Garde-fous personnes : voir section Personnes ci-dessous. Liste exhaustive cross-source : [`../CHANGELOG.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/CHANGELOG.md).

---

## Modèle de données — Personnes

### Où chercher

| Étape | Référence code |
|---|---|
| Fetch + transform incoming | `etl/extract/connectors/http_airflow.py` (data_type=`coop_utilisateurs`) |
| UPSERT principal | `coop-dag.py` `utilisateurs_ingest` — staging + cascade 4 étapes (3 UPDATE + 1 INSERT) |
| Règle post-ingest | `coop-dag.py` tâche `force_coordinators_to_mediators` |

### Schéma cible — `main.personne`

Schéma commun aux 3 sources qui écrivent (Coop, schema-idPoste, Aidants Connect). Carto n'y touche pas. Source de vérité :
- [`database/data_dict.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/database/data_dict.md) (généré 2026-03-13, fraîcheur Q17)
- [`database/MCD.svg`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/database/MCD.svg)

Migrations qui touchent `main.personne` :
- V004 (CREATE — `coop_id`, `cn_pg_id`, `conseiller_numerique_id`, `aidant_connect_id` chacun UNIQUE, `is_mediateur`, `is_coordinateur`, `contact JSONB`, champs AC)
- V019 (DROP `structure_id` → bascule sur `main.personne_affectations`)
- V026 (`edited_by`), V033 soft delete (`deleted_at`/`deleted_by`)
- V043 (DROP `is_active_ac` → bascule sur `main.personne_affectations.est_active`)
- V057 (`is_referent_ac`), V058 (`updated_at_ac`)
- V062 (`is_visible BOOLEAN DEFAULT NULL`, fix `9d19646`)
- V064 (`updated_at_coop`/`updated_at_idposte`, fix `d8ca7ab`)

### Comportement par champ — Coop sur `main.personne`

**Identifiants externes (`coop_id`, `cn_pg_id`, `conseiller_numerique_id`)**
- INSERT : `coop_id` depuis `item.id` (UUID) ; `cn_pg_id` depuis `attributes.conseiller_numerique.id_pg` (entier) ; `conseiller_numerique_id` depuis `attributes.conseiller_numerique.id` (UUID).
- UPDATE : adoption conditionnelle via `_guard(field)` selon l'étape de matching (cf "Stratégie de matching"). Une étape qui matche par X peut **adopter** Y et Z si :
  - l'incoming a une valeur non-NULL pour Y/Z,
  - et p.Y/Z est NULL ou égal à l'incoming,
  - et aucune autre ligne en base ne porte déjà cette valeur (`NOT EXISTS`).
- Règle métier : on ne casse jamais une valeur déjà posée par une autre source (prudence). On adopte uniquement si la place est libre.

**Identité (`nom`, `prenom`)**
- INSERT : depuis `attributes.nom` / `attributes.prenom` après `normalize_nom` / `normalize_prenom` (strip + casse, null si vide).
- UPDATE : **réécrit systématiquement** (force, sans CASE WHEN) sur toute étape de matching qui passe la garde temporelle.
- Règle : Coop est source d'autorité sur le nom/prénom dès lors que la donnée incoming est plus récente.

**Rôles (`is_mediateur`, `is_coordinateur`)**
- INSERT : `is_mediateur = TRUE si attributes.mediateur.id présent` ; `is_coordinateur = TRUE si attributes.coordinateur.id présent`.
- UPDATE : réécrits systématiquement.
- Post-ingest : tâche SQL `force_coordinators_to_mediators` passe `is_mediateur = TRUE` pour toute ligne `is_coordinateur=TRUE AND is_mediateur=FALSE`.
- Règle métier : un coordinateur exerce de fait l'activité de médiation. **Q1 ouverte** : règle voulue ou palliatif d'un bug API ?

**Confidentialité (`is_visible`, V062)**
- INSERT : depuis `attributes.mediateur.is_visible` (BOOLEAN nullable). ⚠️ Lu sur `attributes.mediateur`, **pas** `attributes.is_visible` (fix `9d19646` après 24 835 personnes mal filtrées).
- UPDATE : `COALESCE(s.is_visible, p.is_visible)` — Coop peut poser FALSE si vide, mais **ne supprime jamais** une valeur déjà posée par une autre source.
- Règle métier : la confidentialité est cumulative — une fois posée, jamais effacée par absence dans un payload incoming.

**Contact JSONB (déprécié V047)**
- INSERT : `s.contact::jsonb` direct (depuis `build_contact(attributes)`).
- UPDATE : **merge JSONB** via `p.contact = COALESCE(p.contact, '{}') || COALESCE(s.contact::jsonb, '{}')` — préserve les clés posées par d'autres sources, ajoute / écrase les clés Coop.
- Règle : colonne dépréciée par V047 au profit de `main.contact` + `main.contact_structure`. Coop continue d'écrire — **Q14 ouverte**.

**Soft delete (`deleted_at`, `deleted_by`, V033)**
- Côté staging : `deleted_at_coop` (suffixe disambiguation) ← `parse_timestamp(attributes.suppression)`.
- INSERT : `deleted_at = s.deleted_at_coop` (peut être NULL) ; `deleted_by = ARRAY['coop']` si suppression set, NULL sinon.
- UPDATE :
  - `deleted_at` : "dernière date gagne" — n'écrase la date existante que si l'incoming est strictement plus récent.
  - `deleted_by` : append `'coop'` sans doublon (vérification `'coop' = ANY(deleted_by)` avant `array_append`).
- Règle métier : trace l'historique des sources ayant marqué la suppression. Un aidant peut être marqué supprimé par Coop **et** par AC à des dates différentes — les deux dates sont conservées dans deleted_by, la plus récente dans deleted_at.
- ⚠️ **Important** : Coop écrit deleted_at/deleted_by côté **personne**. AC écrit ces champs côté **structure** (pas personne — voir AC). idposte ne les écrit nulle part.

**Stratégie temporelle (`updated_at_coop`, V064)**
- INSERT : `updated_at_coop = parse_timestamp(attributes.modification)` (pas de fallback).
- UPDATE : posé systématiquement à la valeur incoming, sert ensuite de comparator pour les prochains runs.
- `created_at`, `updated_at` (timestamps globaux) : gérés par triggers V059, jamais écrits par le DAG.
- Règle métier : chaque source compare contre son propre horodatage. Évite les skip croisés quand un autre DAG bumpe `updated_at` global sans modif métier réelle (commentaire explicite dans `coop-dag.py`, recherche : "garde temporelle"). Fix `d8ca7ab` via V064.

**Métadata source**
- `edited_by = 'coop'` : posé sur INSERT et UPDATE (force).

**Champs cibles non touchés par Coop**
- AC seulement : `aidant_connect_id`, `is_referent_ac`, `formation_fne_ac`, `profession_ac`, `nb_accompagnements_ac`, `updated_at_ac`.
- idposte seulement : `updated_at_idposte`.

### Stratégie de matching `main.personne` — comportement attendu

Cascade 4 étapes dans `utilisateurs_ingest`. Chaque UPDATE pose `staging.matched = TRUE` sur les lignes traitées pour éviter le retraitement par les étapes suivantes. La dernière étape INSERT n'agit que sur `matched = FALSE`. Pour la condition exacte, lire `coop-dag.py` (recherche : `_set_common`, `_where_newer`, `_guard`).

| Cas réel | Étape déclenchée | Adoption croisée |
|---|---|---|
| La personne est déjà connue côté Coop (matche par `coop_id`) | 1 | adopte `cn_pg_id` et `conseiller_numerique_id` si libres |
| Pas connue côté Coop, mais déjà importée par idposte avec `cn_pg_id` | 2 | adopte `coop_id` et `conseiller_numerique_id` si libres |
| Pas connue par `coop_id` ni `cn_pg_id`, mais existe avec un `conseiller_numerique_id` | 3 | adopte `coop_id` et `cn_pg_id` si libres |
| Aucun match | 4 | INSERT (ON CONFLICT DO NOTHING — sécurité contre race avec étapes précédentes) |

**Garde temporelle (`_where_newer`)** : un UPDATE n'écrase l'existant que si `updated_at_coop incoming > updated_at_coop existant`, **OU** si `deleted_at_coop incoming` est plus récent que `deleted_at` existant. Évite la régression et permet une nouvelle suppression de prendre effet.

**Garde anti-conflit (`_guard`)** : pour chaque identifiant externe à adopter, vérifie que l'incoming est non-NULL, que la place est libre côté p, et que personne d'autre en base ne porte déjà cette valeur. Si conflit → garde l'existant (prudence).

**Pourquoi cette cascade ?** Une même personne peut apparaître d'abord côté idposte (avec `cn_pg_id`), puis côté Coop (avec `coop_id`). Sans cette cascade, on créerait deux lignes pour la même personne. La cascade unifie : on matche sur l'identifiant disponible, on adopte ceux qui se révèlent libres.

### Garde-fous historiques (personnes)

| Hash | Date | Sujet |
|---|---|---|
| `9d19646` | 21/04 | `is_visible` lu sur `attributes.is_visible` (toujours absent) au lieu de `attributes.mediateur.is_visible`. Filtre V062 inopérant — 24 835 personnes ayant désactivé leur visibilité côté Coop restaient publiques |
| `d8ca7ab` | 20/04 | V064 `updated_at_coop`/`updated_at_idposte`. Avant : idposte bumpait `updated_at` global sans modif métier réelle, Coop comparait contre `p.updated_at` et skippait des MAJ légitimes. Solution : chaque source compare contre son propre horodatage |

---

## Modèle de données — Affectations

### Où chercher

| Étape | Référence code |
|---|---|
| Construction côté incoming | `etl/extract/connectors/http_airflow.py` (data_type=`coop_utilisateurs`, recherche `personne_affectations_list`) |
| Lookup + UPSERT | `coop-dag.py` `insert_personne_affectations` |

### Schéma cible — `main.personne_affectations`

Schéma commun aux 3 sources (Coop, idposte, AC). Carto n'y touche pas.

Migrations à connaître :
- V014 (CREATE — `personne_id NOT NULL FK`, `structure_id` FK nullable, `structure_coop_id`, `mediateur_coop_id`, `type` CHECK `('structure_emploi','lieu_activite')`, `suppression` TIMESTAMP). DROP des tables historiques `main.personne_structures_emplois` et `main.personne_lieux_activites`.
- V019 (data-migration de `personne.structure_id` → `personne_affectations`, recrée vues `dataviz` impactées).
- V042 (ADD `source CHARACTER VARYING` CHECK `IN ('idposte','aidants-connect','coop')`).
- V043 (ADD `est_active BOOLEAN NOT NULL DEFAULT TRUE` = `suppression IS NULL` ; DROP `suppression`). Recrée 2 indices uniques :
  - `personne_affectations_unique_key (structure_id, personne_id, type, source)` — clé métier post-V043
  - `personne_affectations_ukey (structure_coop_id, mediateur_coop_id, type)` — clé alternative diagnostic Coop

Particularités schéma :
- `structure_id` est nullable côté schéma (V014 : `INTEGER DEFAULT NULL`), mais le DAG Coop **skippe** une affectation quand le lookup `structure_coop_id → structure.id` échoue (compteur `skipped_struct_not_in_base`). Donc en pratique pas de NULL inséré côté Coop ; idposte et AC sont symétriques.
- Pas de colonne `edited_by` ; le marqueur source est porté par la colonne `source` (V042).

### Construction côté incoming (Coop)

Pour chaque utilisateur Coop, le DAG construit une liste d'affectations selon ces règles métier :

- **`lieu_activite`** : toujours posé pour chaque entrée de `attributes.mediateur.en_activite` (= les lieux où le médiateur intervient effectivement). Champs source : `structure_coop_id` (UUID lieu), `mediateur_coop_id` (UUID utilisateur), `suppression` (TIMESTAMP ou NULL).

- **`structure_emploi`** : posé pour chaque entrée de `attributes.emplois`, **uniquement si l'utilisateur n'est pas pleinement identifié comme CoNum** (= `cn_pg_id IS NULL OR conseiller_numerique_id IS NULL`). Si CoNum complet, c'est `schema-idPoste` qui pose `structure_emploi` avec `source='idposte'`.

Règle métier : on évite le doublon sémantique côté CoNum officiels (idposte fait foi). Voir Q4. La clé d'unicité `(structure_id, personne_id, type, source)` permet de toute façon à plusieurs sources de coexister, donc l'asymétrie est une optimisation, pas une contrainte d'intégrité.

### Comportement par champ — Coop sur `main.personne_affectations`

**Identifiants résolus par lookup**
- `personne_id` : lookup `main.personne` par `coop_id`. Si pas trouvé → **skip toute la ligne** (compteur `skipped_no_personne`).
- `structure_id` : lookup `main.structure` par `structure_coop_id`. Si pas trouvé → **skip toute la ligne** (compteur `skipped_struct_not_in_base`, log d'échantillon de 20 cas).
- Skip aussi si l'incoming n'a pas de `structure_coop_id` (compteur `skipped_no_struct_coop_id`).
- Règle : pas d'orphelinage volontaire — pas d'insertion d'affectation sans personne ET structure résolues.

**Identifiants traçabilité**
- `structure_coop_id`, `mediateur_coop_id` : INSERT depuis incoming, UPDATE réécrits sur ON CONFLICT (préservés à valeur incoming).

**`type`, `source`**
- INSERT : `type ∈ {'structure_emploi','lieu_activite'}` selon construction incoming, `source = 'coop'` (constante).
- UPDATE : jamais — clés du `unique_key`.

**`est_active`**
- INSERT : `incoming.suppression IS NULL`.
- UPDATE : réécrit à chaque run (ON CONFLICT DO UPDATE SET est_active = EXCLUDED.est_active).
- Règle : reflète l'état courant côté Coop. Si une affectation passe en `suppression IS NOT NULL`, le run suivant la marque `est_active = FALSE`. Pas de mémoire historique côté affectations Coop (la trace est ailleurs : `deleted_at` côté `main.personne`).

**Déduplication intra-batch**
- Avant l'INSERT, dictionnaire Python clé `(structure_id, personne_id, type, source)`, dernière ligne gagne. Évite d'envoyer plusieurs lignes pour la même clé d'unicité.

### Stratégie de matching

Match unique par `(structure_id, personne_id, type, source)`. Pas de cascade — la clé d'unicité est l'unique vecteur de déduplication. ON CONFLICT DO UPDATE réécrit `est_active`, `structure_coop_id`, `mediateur_coop_id` à chaque run.

### Règles cross-source

Voir tableau consolidé dans [`questions-metier-en-cours.md`](../../chantiers/questions-metier/questions-metier-en-cours.md) — section "Tableau cross-source `main.personne_affectations`".

Synthèse pour Coop : pose toujours `(coop, lieu_activite)` + `(coop, structure_emploi)` uniquement si CoNum incomplet. Cas extrême : une personne avec `coop_id` + (cn_pg_id et conseiller_numerique_id complets) + `aidant_connect_id` aura 3 lignes pour la même `(personne, structure)` : `(coop, lieu_activite)`, `(idposte, structure_emploi)`, `(aidants-connect, structure_emploi)`. Si l'un des deux identifiants CoNum est NULL, on monte à 4 lignes (Coop ajoute alors `(coop, structure_emploi)`).

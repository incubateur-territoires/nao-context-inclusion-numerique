# Contexte, sources et gouvernance de l'entrepôt

> **Statut** : vivant · **Public** : métier et tech · **Mis à jour** : 2026-10-22 · **Tickets** : — · **Base de référence** : migration Flyway V185

Cette page présente le contexte de l'entrepôt « Data Space – Société Numérique » : pourquoi il existe, quelles sources il rapproche, comment il est organisé, qui le fait évoluer, les grands choix de conception et les conditions d'accès aux données. Le modèle de données lui-même (ce que représente chaque objet et comment les objets sont reliés), ainsi que l'index des fiches détaillées, figurent sur la page [Modèle de données](README.md).

**Sommaire**

1. [Pourquoi un entrepôt de données de l'inclusion numérique](#1-pourquoi-un-entrepôt-de-données-de-linclusion-numérique)
2. [Les sources rapprochées](#2-les-sources-rapprochées)
3. [Architecture en couches](#3-architecture-en-couches)
4. [Gouvernance et évolution du schéma](#4-gouvernance-et-évolution-du-schéma)
5. [Les grands choix de conception](#5-les-grands-choix-de-conception)
6. [Données personnelles et conditions d'accès](#6-données-personnelles-et-conditions-daccès)

---

## 1. Pourquoi un entrepôt de données de l'inclusion numérique

### Le besoin

L'offre d'accompagnement au numérique en France est portée par une multitude d'acteurs et de dispositifs : lieux de médiation numérique recensés par la cartographie nationale, médiateurs inscrits à la Coop de la médiation numérique, conseillers numériques financés par l'État, aidants habilités Aidants Connect, structures employeuses publiques et associatives. Chaque dispositif dispose de son propre outil et de sa propre base, avec ses identifiants, ses conventions et son rythme de mise à jour.

Sans point de consolidation, il est impossible de répondre simplement à des questions pourtant élémentaires pour le pilotage d'une politique publique : combien de lieux d'inclusion numérique sont ouverts dans un département ? Quelles structures emploient des conseillers numériques, et lesquelles accueillent aussi des aidants ? Un même lieu est-il recensé deux fois sous deux noms différents ?

L'entrepôt répond à ce besoin : il rapproche ces sources, les relie aux référentiels publics (SIRENE pour l'identité légale des structures, Base Adresse Nationale pour les adresses, découpages administratifs de l'IGN et de l'INSEE), réconcilie les doublons et produit une **vision nationale unique de l'offre et des acteurs** : lieux, structures, médiateurs, conseillers numériques et aidants Connect.

### Qui le porte

L'entrepôt est porté par l'**Agence nationale de la cohésion des territoires (ANCT)**, au sein du programme **Société Numérique**, et développé selon l'approche des startups d'État **beta.gouv.fr**. Le code (pipelines de traitement, migrations du schéma, documentation) est publié dans le dépôt GitLab du projet.

### Qui l'utilise

| Consommateur | Usage | Accès |
|---|---|---|
| **Mon Inclusion Numérique (MIN)** | Outil de pilotage et de gestion des gestionnaires de l'inclusion numérique (gouvernances, feuilles de route, structures, lieux, conseillers numériques). Lit et corrige les données consolidées. | Accès direct à la base (schémas `main` et `min`) |
| **Cartographie nationale** des lieux de médiation numérique | Affiche les lieux et les médiateurs qui y exercent. | API REST, vue `api.carto` et vues de comptage |
| **Coop de la médiation numérique** | Outil des médiateurs. Écrit ses lieux et ses médiateurs dans le référentiel de l'entrepôt et lit ce référentiel. | Accès direct à la base (schéma `coop` et tables de `main`) |
| **Data Inclusion** | Réutilise l'offre de médiation numérique dans le référentiel national de l'inclusion. | API REST, vue `api.carto` |
| **Nao** (assistant d'analyse en langage naturel) | Répond aux questions de l'équipe et du support sur les données. | Vues en lecture seule, sans données nominatives (schéma `llm`) |
| **data.gouv.fr** | Publication en open data des lieux. | Export quotidien depuis les vues du schéma `opendata` |

---

## 2. Les sources rapprochées

| Source | Ce qu'elle apporte | Mode d'alimentation | Documentation |
|---|---|---|---|
| **Cartographie nationale** (fichier national consolidé par l'outil `mednum-cli` à partir des sources régionales et nationales) | Les lieux de médiation numérique : nom, adresse, horaires, services, publics, modalités d'accès, identifiant mednum. | DAG `carto-dag-import.py`, quotidien | [cartographie-nationale-metier.md](../sources/cartographie-nationale-metier.md), [cartographie-nationale.md](../sources/cartographie-nationale.md) |
| **Coop de la médiation numérique** | Les lieux gérés par les médiateurs, les médiateurs et coordinateurs, leurs lieux d'activité, leur visibilité, leurs activités d'accompagnement. | Plus d'import depuis octobre 2026 : l'application Coop écrit directement ses lieux et ses médiateurs dans l'entrepôt, et l'entrepôt lit en direct le schéma `coop` (vues de `main`). Une vérification quotidienne de cohérence, en lecture seule, alerte l'équipe en cas d'écart. | [coop-metier.md](../sources/coop-metier.md), [coop.md](../sources/coop.md) |
| **Conseiller numérique** (tableau de pilotage du dispositif, dit « idPoste » ou CoNum) | Les postes financés, leurs titulaires, les structures employeuses, les contrats, les formations, les subventions. | DAG `schema-idPoste.py`, toutes les deux semaines | [conseillers-numeriques-metier.md](../sources/conseillers-numeriques-metier.md), [conseillers-numeriques.md](../sources/conseillers-numeriques.md), [id-poste-regles.md](../regles/id-poste-regles.md), [subventions-conseiller-numerique.md](../regles/subventions-conseiller-numerique.md) |
| **Aidants Connect** (API publique du dispositif) | Les aidants habilités, les structures habilitées, les liens aidant ↔ structure, le nombre d'accompagnements mensuels. | DAG `aidants-connect-dag.py`, quotidien | [aidants-connect-metier.md](../sources/aidants-connect-metier.md), [aidants-connect.md](../sources/aidants-connect.md) |
| **SIRENE** (INSEE) | L'identité légale des structures à partir du SIRET : dénomination, état administratif, activité principale (NAF), catégorie juridique. | Enrichissement à l'import et DAG `sirene-backfill-dag.py` ; résultats mis en cache | [enrichissement-sirene-ban.md](../sources/enrichissement-sirene-ban.md) |
| **Base Adresse Nationale** (géocodage via la Géoplateforme IGN) | L'adresse normalisée et géolocalisée : identifiant BAN, voie, code INSEE, code postal, coordonnées. | Enrichissement à l'import ; résultats mis en cache | [enrichissement-sirene-ban.md](../sources/enrichissement-sirene-ban.md) |
| **Zonages France Ruralités Revitalisation (FRR) et quartiers prioritaires de la politique de la ville (QPV)** | Les communes et périmètres prioritaires, utilisés pour qualifier les territoires (et les bonifications de subventions). | DAGs `zonage-frr-dag.py` et `zonage-qpv-dag.py`, mensuels | — |
| **Découpages administratifs** (IGN ADMIN EXPRESS, référentiel BANATIC de la DGCL, INSEE) | Régions, départements, communes, EPCI et leur rattachement, correspondance codes INSEE / codes postaux, historique des fusions de communes. | DAG `init_ref_data.py`, à la demande | Voir l'[annexe](README.md#4-annexe-référentiels-et-données-territoriales) |
| **Mon Inclusion Numérique** (saisies des gestionnaires) | Corrections humaines sur les lieux et les structures, masquage ou suppression de lieux, attestations de labellisation conseiller numérique. | Écriture directe par l'application MIN | [cycle-de-vie-lieux-personnes.md](../regles/cycle-de-vie-lieux-personnes.md) |

Qui écrit quoi, à quelle heure, et dans quel ordre : [flux-globaux.md](../../architecture/flux-globaux.md) et le tableau « Qui écrit quoi » de [cycle-de-vie-lieux-personnes.md](../regles/cycle-de-vie-lieux-personnes.md#12-qui-écrit-quoi).

---

## 3. Architecture en couches

L'entrepôt suit une architecture dite « en médaillon » : chaque donnée traverse des couches successives, du plus brut au plus élaboré. Chaque couche est un schéma PostgreSQL. Le détail est décrit dans [architecture-medallion.md](../../architecture/architecture-medallion.md) et [pattern-flux-reference.md](../../architecture/pattern-flux-reference.md).

**Bronze — schéma `source`.** Les données sont enregistrées telles qu'elles ont été reçues de chaque source, avant toute transformation, dans une table par flux (`source.ac__aidants`, `source.idposte__conum`, `source.carto__structures`…). Cette couche est en ajout seul : rien n'y est modifié ni effacé par les traitements, ce qui permet de rejouer un traitement passé et de vérifier ce qu'une source a réellement envoyé. Chaque capture est rattachée à une exécution du pipeline (`source.capture_run`). Créée par la migration V099.

**Argent — schéma `staging`.** Les données de chaque source y sont typées et nettoyées, dans une table par source et par objet (`staging.<source>__<objet>`), rechargée intégralement à chaque exécution. On y trouve aussi les caches d'enrichissement SIRENE et BAN (`staging.sirene__cache`, `staging.geocodage__cache`), accumulés au fil des exécutions pour limiter les appels aux API publiques, et la table de quarantaine `staging.rejets`, qui conserve chaque ligne écartée avec son motif.

**Or — schéma `main`.** C'est le cœur du modèle : les données **réconciliées entre sources** et rattachées aux référentiels. Une structure, un lieu, une personne n'y figurent qu'une fois, quel que soit le nombre de sources qui les mentionnent ; chaque source y conserve son identifiant propre. Le modèle est relationnel normalisé, avec des contraintes d'intégrité (clés étrangères, unicité). Les applications MIN et Coop y lisent et y écrivent directement.

**Exposition — schémas `api`, `llm`, `min`, `opendata`.** Ce sont des vues construites sur `main` pour un usage donné : `api` pour l'API REST destinée aux partenaires (PostgREST, accès par jeton), `llm` pour l'assistant Nao (vues sans données nominatives), `opendata` pour la publication sur data.gouv.fr. Le schéma `min` appartient à l'application MIN, qui y stocke ses propres objets (gouvernances, feuilles de route, utilisateurs) et des vues enrichies. Le schéma `dataviz`, qui alimentait les tableaux de bord Metabase, a perdu ses vues avec le décommissionnement de Metabase en décembre 2026 (V208, SEPT #2053) ; il ne garde que la file de revue des appariements de lieux (`dataviz.lieu_appariements_a_valider`).

D'autres schémas complètent l'ensemble : `admin` et `reference` (référentiels territoriaux et nomenclatures, voir l'[annexe](README.md#4-annexe-référentiels-et-données-territoriales)), `coop` (propriété de l'application Coop), `audit` (journaux des fusions de structures et de personnes), `auth` (jetons d'accès à l'API) et `import` (ancien sas d'import, en voie de remplacement par `source` et `staging`).

### Pourquoi cette documentation se limite à `main` et `api`

- **`main` est le contrat de données de l'entrepôt.** C'est là que vivent les objets métier réconciliés, que s'appliquent les règles de rapprochement et que lisent les applications partenaires. Les couches `source` et `staging` sont des étapes de travail internes, dont la structure suit celle de chaque source et peut changer à chaque évolution d'un flux.
- **`api` est le contrat public.** C'est ce que voient les partenaires externes ; tout changement y est une rupture potentielle pour un tiers.
- **Les autres schémas d'exposition sont dérivés de `main`**, ou appartiennent à une autre application (`min`, `coop`) qui en documente elle-même le contenu.

---

## 4. Gouvernance et évolution du schéma

### Un schéma versionné

Toute évolution du schéma passe par une **migration Flyway** versionnée dans [`database/migrations/`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/tree/main/database/migrations/), nommée `V<numéro>_<AAAAMMJJ>__<description>.sql`. Une migration n'est jamais réécrite une fois appliquée : on en écrit une nouvelle. La CI teste chaque migration sur une base vierge, puis l'applique automatiquement à l'environnement de développement et, **au merge sur la branche principale, à la production, sans validation manuelle supplémentaire**. Une migration qui supprime ou renomme un objet doit donc être coordonnée avec ses consommateurs avant d'être fusionnée.

Le sens d'une table ou d'une colonne est documenté au plus près de la donnée, par des commentaires SQL (`COMMENT ON`) portés par les migrations : PostgREST les publie dans la description OpenAPI de l'API. Les fiches de cette documentation s'appuient sur ces commentaires.

### Qui possède quoi

| Schéma | Propriétaire | Qui le fait évoluer |
|---|---|---|
| `source`, `staging`, `main`, `api`, `dataviz`, `llm`, `opendata`, `admin`, `reference`, `audit`, `auth` | Équipe data de l'entrepôt | Migrations Flyway de ce dépôt |
| `min` | Application Mon Inclusion Numérique | Migrations de l'application MIN, reportées en migrations Flyway pour la production |
| `mesure_impact` | Application Mon Inclusion Numérique (mesure d'impact : campagnes de questionnaire et réponses des personnes accompagnées) | Migrations de l'application MIN, reportées en migrations Flyway pour la production (depuis V199) |
| `coop` | Application Coop de la médiation numérique | Migrations de l'application Coop |

Certaines tables de `main` sont **écrites** par d'autres applications que les pipelines de l'entrepôt : MIN (corrections des lieux et des structures, labellisations, fusions) et Coop (lieux et médiateurs). Leur structure reste néanmoins maîtrisée par les migrations de ce dépôt.

Ce partage découle de [DS-ADR-001](../../adr/001-entrepot-plateforme-applications-au-dessus.md) *(statut « Proposé »)* : l'entrepôt est la plateforme, MIN et la Coop sont des applications au-dessus. Chacune possède son interface et son schéma propre (`min`, `coop`) et lit ou écrit les données partagées selon les règles de l'entrepôt, sans en être propriétaire ; une application ne va pas chercher chez une autre, par API, une donnée que l'entrepôt porte. La documentation suit la même propriété : données partagées, règles de cycle de vie et contrat entre l'entrepôt et chaque application dans ce dépôt ; écrans et schéma propre d'une application dans le dépôt de celle-ci.

### Consommateurs à prévenir avant toute migration destructive

La base est partagée. Avant de supprimer, renommer ou changer le type d'une table, d'une vue, d'une colonne ou d'un droit, l'équipe vérifie l'usage de l'objet chez chaque consommateur :

| Consommateur | Ce qu'il utilise | Point de vigilance |
|---|---|---|
| **MIN** | Schéma `min` ; lectures et écritures dans `main`, `audit`, `admin` | Son modèle de données lit **toutes** les colonnes d'une table : une colonne supprimée avant le déploiement de MIN provoque une panne. |
| **Coop** | Schéma `coop` ; écrit dans le registre des lieux (`main.lieu_inclusion`) ; lit `main.lieu_divergences_coop` | Modèles de la Coop qui pointent vers des objets de `main` ; droits des rôles techniques. |
| **Cartographie nationale** et **Data Inclusion** | `api.carto`, `api.carto_region`, `api.carto_departement`, fonction `api.get_carto_mediateur` | Colonnes et filtres exposés : c'est un contrat public. |
| **Nao** | Vues du schéma `llm` uniquement | Toute modification de `llm` impose une resynchronisation du contexte de l'assistant. |

La méthode et la liste à jour figurent dans le [`CLAUDE.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/CLAUDE.md) du dépôt, section « Consommateurs du schéma ».

### Où trouver les décisions et l'historique

- **Décisions d'architecture** : [`docs/adr/`](../../adr/README.md). Deux ADR sont publiés : [DS-ADR-001](../../adr/001-entrepot-plateforme-applications-au-dessus.md) (l'entrepôt est la plateforme, MIN et la Coop sont des applications au-dessus ; statut « Proposé ») et [DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md) (le registre des lieux fait foi ; statut « Accepté »). Les renvois entre dépôts préfixent le numéro (`DS-ADR-`, `MIN-ADR-`). L'extraction des autres décisions déjà prises (34 recensées) est prévue dans le chantier #2058 ; d'ici là, la référence d'un choix est la migration qui l'a mis en œuvre, dont l'en-tête explique le contexte (voir la [section 5](#5-les-grands-choix-de-conception)).
- **Historique des changements** : [`CHANGELOG.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/CHANGELOG.md) (version technique : migration, détail, chiffres) et [`CHANGELOG-metier.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/CHANGELOG-metier.md) (même contenu, reformulé pour les équipes métier et les partenaires).
- **Règles métier** : [`docs/reference/regles/`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/tree/main/docs/reference/regles/) (cycle de vie des lieux et des personnes, des structures, règles de survivance entre sources, règles idPoste, subventions).
- **Principes de gouvernance** : [gouvernance-catalogue.md](../../architecture/gouvernance-catalogue.md), [securite-acces.md](../../architecture/securite-acces.md), [api-data-produit.md](../../architecture/api-data-produit.md).

### Proposer une évolution

1. Ouvrir un ticket décrivant le besoin métier (quelle question, quel consommateur, quel champ).
2. L'équipe data évalue l'impact sur le modèle et sur les consommateurs, et rédige un ADR si la décision est structurante.
3. La migration est proposée en merge request, avec son `COMMENT ON`, la mise à jour de la fiche concernée de cette documentation et les deux entrées de changelog.
4. Pour une évolution destructive, les consommateurs concernés déploient leur adaptation **avant** la fusion de la migration.

Le processus de contribution est décrit dans [`CONTRIBUTING.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/CONTRIBUTING.md).

---

## 5. Les grands choix de conception

Chaque choix est présenté sous la forme « choix — raison — référence ». Deux choix sont actés par un ADR : la répartition des rôles entre l'entrepôt et les applications ([DS-ADR-001](../../adr/001-entrepot-plateforme-applications-au-dessus.md), statut « Proposé », qui fonde le choix 6) et le registre des lieux qui fait foi ([DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md), choix 3). Pour les autres, la référence est la migration qui l'a mis en œuvre ou le document de règles qui le décrit ; leur extraction en ADR est prévue dans le chantier #2058.

1. **Séparer l'entité légale du lieu physique.**
   *Choix* : une structure administrative (`main.structure_administrative`, identifiée par SIRET ou RIDET) et un lieu d'inclusion (`main.lieu_inclusion`, l'endroit où le public est accueilli) sont deux objets distincts, sans lien direct en base.
   *Raison* : une même structure peut porter plusieurs lieux, un lieu peut être animé par des acteurs de structures différentes, et un lieu n'a souvent pas de SIRET propre. L'ancienne table unique `main.structure` mélangeait les deux notions. Le lien lieu ↔ structure, alimenté par sept sources non qualifiées et non corroboré pour moitié, a été supprimé après validation métier : les données régaliennes (financements, conventions) vivent sur la structure et ses postes.
   *Référence* : V123 (suppression du lien), V148 (suppression de `main.structure`), [cycle-de-vie-structures-membres.md](../regles/cycle-de-vie-structures-membres.md).

2. **Une fiche canonique par SIRET, et la notion d'antenne.**
   *Choix* : le couple (SIRET, dénomination d'antenne) est unique. La fiche dont la dénomination d'antenne est vide représente l'établissement tel qu'il est connu de SIRENE ; une dénomination d'antenne renseignée distingue les délégations d'un même établissement. Les têtes de réseau nationales et les hubs régionaux sont signalés et exclus des fusions automatiques.
   *Raison* : de grands réseaux (associations nationales, opérateurs) déclarent plusieurs antennes sous le SIRET de leur siège ; les fusionner effacerait des réalités de terrain distinctes.
   *Référence* : index unique `structure_administrative_siret_antenne_ukey`, V119 (`est_grand_reseau`), V120 (`est_hub`).

3. **Un registre unique des lieux, avec un identifiant public et une clé par source.**
   *Choix* : `main.lieu_inclusion` est le registre de référence de tous les lieux, quelle que soit leur origine. Chaque lieu y conserve l'identifiant de la cartographie nationale (identifiant public exposé par l'API) et l'identifiant Coop, chacun unique. Un rapprochement quotidien propose les correspondances entre lieux Coop et lieux de la cartographie ; les décisions humaines (valider, rejeter) ne sont jamais écrasées par les traitements.
   *Raison* : supprimer les doublons entre sources sans perdre la trace de chaque origine. Depuis octobre 2026, le registre fait foi pour tous, y compris pour la Coop, qui y écrit ses lieux et le relit. Aucun traitement de l'entrepôt n'écrit le registre à la place d'une application : l'entrepôt constate les écarts sans les corriger.
   *Référence* : [DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md), V152 (`main.lieu_appariement`), V153 puis V162 et V163 (bascule vers le registre), V184 (le registre fait foi), [cycle-de-vie-lieux-personnes.md](../regles/cycle-de-vie-lieux-personnes.md).

4. **Une adresse normalisée et partagée.**
   *Choix* : les adresses sont géocodées par la Base Adresse Nationale et stockées une seule fois dans `main.adresse` (unicité sur l'identifiant BAN et sur la combinaison code postal, commune, voie, numéro, indice de répétition), puis référencées par les structures et les lieux.
   *Raison* : comparer des adresses écrites différemment par chaque source, rattacher chaque objet à une commune et à un département fiables, et éviter qu'une homonymie de commune n'envoie un lieu dans le mauvais département. Les résultats de géocodage sont mis en cache pour quatre mois.
   *Référence* : V137 (caches d'enrichissement), [enrichissement-sirene-ban.md](../sources/enrichissement-sirene-ban.md).

5. **Réconcilier les personnes entre sources sans perdre d'identifiant.**
   *Choix* : une personne est une seule ligne de `main.personne`, qui porte un identifiant par source (Coop, Conseiller numérique, Aidants Connect), chacun unique. Les doublons ne sont fusionnés automatiquement que sous conditions strictes : nom et prénom identiques après normalisation, emploi actif dans la même structure, sources strictement complémentaires, aucune ambiguïté. Chaque fusion est journalisée. Les doublons à l'intérieur d'une même source sont signalés, pas fusionnés : ils doivent être corrigés à la source.
   *Raison* : une même personne peut être à la fois conseillère numérique, médiatrice Coop et aidante Connect. Une fusion abusive mélangerait deux personnes réelles ; une fusion d'identifiants concurrents serait défaite à l'import suivant.
   *Référence* : DAG `personne-reconciliation-dag.py`, journal `audit.personne_merge_log`, V150 et V208 (doublons intra-source dans `staging.personne__doublons_intra_source`).

6. **Lire en direct les attributs dont la Coop est propriétaire, plutôt que les copier.**
   *Choix* : les lieux d'activité des médiateurs, leurs activités, leur choix de visibilité et leurs coordonnées professionnelles sont lus en temps réel dans le schéma `coop`, au travers de vues de `main`, au lieu d'être recopiés dans des tables.
   *Raison* : une copie se fige dès que le flux qui l'alimente s'arrête. Un médiateur qui retirait son numéro de téléphone dans la Coop restait exposé avec l'ancien numéro sur la cartographie nationale.
   *Référence* : [DS-ADR-001](../../adr/001-entrepot-plateforme-applications-au-dessus.md) (la Coop possède le schéma `coop`, l'entrepôt ne copie pas une donnée qu'une application porte), V144 puis V209 (activités lues dans `coop.activites`, sans vue intermédiaire), V151 (`main.personne_affectations_lieu`), V164 (coordonnées et visibilité lues en direct), V165 (`main.personne_visibilite_carto`).

7. **Arbitrer entre sources par la fraîcheur, et distinguer données et état.**
   *Choix* : chaque source a sa propre date de mise à jour sur les lieux et les personnes ; en cas de conflit, la donnée la plus récente l'emporte, et une valeur ne peut pas être écrasée par un vide. L'**état** d'un lieu (visible ou non sur la cartographie, supprimé ou non) n'appartient qu'aux outils où un humain gère le lieu (Coop, MIN) ; le fichier national ne pilote que l'état des lieux que personne n'a jamais gérés.
   *Raison* : aucune source n'est supérieure aux autres sur les données, mais masquer ou supprimer un lieu est une décision de gestion qu'un flux automatique ne doit pas annuler.
   *Référence* : V116 (date de mise à jour générée), V167 (filtre de suppression pour toutes les origines), [cycle-de-vie-lieux-personnes.md § 1.3](../regles/cycle-de-vie-lieux-personnes.md#13-le-principe-darbitrage-entre-sources), [regles-survivance.md](../regles/regles-survivance.md).

8. **Protéger les données personnelles par construction.**
   *Choix* : l'assistant Nao n'accède qu'à des vues dont toutes les colonnes nominatives ont été retirées. Sur la cartographie publique, un médiateur n'apparaît que s'il remplit l'ensemble des critères de visibilité (lieu actif, compte actif, choix d'être visible, situation d'emploi), règle formalisée dans une vue qui expose chaque critère et le motif d'exclusion ; le courriel publié est l'adresse professionnelle, jamais l'adresse personnelle.
   *Raison* : séparer ce qui relève de la personne (privé) de ce qui relève de l'organisation (public), et rendre la règle de visibilité vérifiable.
   *Référence* : V102 (schéma `llm`), V165 et V170 (visibilité et courriel), [visibilite-api-carto-20260914.md](../regles/visibilite-api-carto-20260914.md), [contact-personne.md](../regles/contact-personne.md).

9. **Ne rien supprimer physiquement, sauf en cas de fusion.**
   *Choix* : les structures, les lieux et les personnes sont désactivés par une date de suppression (`deleted_at`) plutôt qu'effacés. Lors d'une fusion, la fiche perdante d'une structure reste en base, marquée supprimée ; celle d'un lieu ou d'une personne est supprimée, et seul le journal d'audit relie perdante et gagnante.
   *Raison* : conserver la traçabilité et pouvoir répondre à « pourquoi ce lieu a-t-il disparu ? ». Une requête sans résultat ne prouve pas qu'un objet n'a jamais existé.
   *Référence* : V138 (suppression logique des lieux), journaux `audit.structure_merge_log` et `audit.personne_merge_log`.

10. **Ne jamais écarter une donnée en silence.**
    *Choix* : chaque réception est conservée brute, et toute ligne écartée par un contrôle de qualité est placée en quarantaine avec son motif.
    *Raison* : pouvoir expliquer à une source pourquoi une de ses fiches n'apparaît pas, et rejouer un traitement après correction.
    *Référence* : V099 (couche `source`), V128 (`staging.rejets`), [qualite-donnees.md](../../architecture/qualite-donnees.md).

---
## 6. Données personnelles et conditions d'accès

### Le principe : nominatif = privé, coordonnées d'organisation = public

L'entrepôt distingue deux natures de données :

- **les données relatives à une organisation ou à un lieu** (nom, adresse, téléphone et courriel d'accueil d'une structure ou d'un lieu, horaires, services, SIRET d'une structure) ne sont pas des données personnelles. Elles ont vocation à être publiques, puisque leur but est d'orienter le public vers une offre ;
- **les données relatives à une personne** (nom, prénom, courriel, téléphone d'un médiateur, d'un conseiller numérique, d'un aidant ou d'un contact de structure ; contrats, formations) sont des données à caractère personnel. Elles restent internes, sauf exception explicite et documentée.

L'unique exception publique concerne les **médiateurs affichés sur la cartographie nationale** : leur prénom, leur nom et leur adresse électronique professionnelle sont publiés dans `api.carto` seulement s'ils satisfont à l'ensemble des critères de visibilité, dont leur propre choix d'être visible exprimé dans la Coop. L'adresse électronique personnelle n'est jamais publiée, ni aucun téléphone de médiateur (V204). La règle est décrite dans [visibilite-api-carto-20260914.md](../regles/visibilite-api-carto-20260914.md) et dans la fiche [main.personne_visibilite_carto.md](main.personne_visibilite_carto.md).

### Ce qui est accessible, et à qui

| Périmètre | Contenu | Accès |
|---|---|---|
| **API partenaires** (`api.*`) | Lieux publiés, comptages territoriaux, indicateurs agrégés, médiateurs visibles. | API REST PostgREST, sur jeton nominatif par partenaire : chaque jeton correspond à un rôle qui ne voit que les vues qui lui sont accordées. Voir [postgrest.md](../api/postgrest.md). |
| **Open data** (`opendata.*`) | Lieux de médiation numérique. | Publication sur data.gouv.fr. |
| **Données consolidées** (`main.*`, `min.*`) | Ensemble du modèle, y compris les données personnelles. | Applications de l'écosystème (MIN, Coop) et équipe data, par des rôles techniques dédiés. |
| **Analyse assistée** (`llm.*`) | Modèle sans aucune colonne nominative. | Assistant Nao, en lecture seule, avec des requêtes bornées dans le temps. |
| **Couches de travail** (`source.*`, `staging.*`) | Données brutes et intermédiaires, telles que reçues des sources. | Équipe data et pipelines uniquement. |

Les exemples présentés dans les fiches de cette documentation sont fictifs ; aucune donnée personnelle réelle n'y figure.

### Demander un accès

Les demandes d'accès à l'API (création d'un jeton pour un nouveau partenaire, ouverture d'une vue) et les questions sur les données sont à adresser à l'équipe du projet. Les modalités et les référents sont indiqués dans [`CONTRIBUTING.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/CONTRIBUTING.md) ; la procédure technique de création d'un jeton est décrite dans le [`README.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/README.md#création-dun-token) du dépôt.

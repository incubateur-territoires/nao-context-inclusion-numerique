# mednum-cli : où vit l'intelligence, et comment la réutiliser

> **Statut** : analyse, document de travail · **Public** : tech · **Dates** : rédigé le 2026-10-15, complété le 2026-10-23
> **Tickets** : [#2108](https://github.com/anct-cnum/suite-gestionnaire-numerique/issues/2108) (Entrepôt), #1855 (préalable unique, **livré** le 2026-10-26)
> **Dépôts** : `mednum-cli` (satellite, commit `ccfe979` du 14/10/2026), `dataspace`, `lieux-de-mediation-numerique` (non lu, voir §10)
> **Mesures** : base dev/preprod, run silver `manual__2026-10-18T23:11` ; fichier national hors coop du 2026-10-23 01:15

> **Suites au 2026-10-26** — ce document est l'analyse d'origine ; il n'est pas réécrit à mesure. Ce qui en est sorti :
>
> - **#1855 / !1038, fusionné** : le rapprochement par mémoire d'appariement à l'ingestion (§ 7.3). Mesuré ensuite sur le fichier **avec** coop : 0 doublon évité — le gain est entièrement conditionné à la bascule.
> - **#2167** : la bascule hors coop et le rebasage de la garde volumétrique (§ 7.4). La garde comparait deux populations disjointes ; rebasée sur la population externe, le ratio passe de 0,675 à 1,17 et le seuil de 0,8 peut rester.
> - **#2166 et ADR-003 (!1039, fusionné)** : l'extinction qui vide l'identifiant (§ 7.5) n'était pas un défaut isolé mais la conséquence d'une conflation entre identité et visibilité. Décision prise le 26/10 : on découple.

## 1. Objet et décision de cadrage

Analyse du dépôt `mednum-cli` en vue de la cible suivante, telle que reformulée le 21/10/2026 :

1. la première étape du dag carto, et son appel à mednum-cli, se limitent à la **récupération des lieux des sources externes** ;
2. le **rapprochement** de ces lieux avec ceux déjà présents dans le gold (`main.lieu_inclusion`) se fait côté Entrepôt, **en appelant la bibliothèque et les mêmes algorithmes que mednum** ;
3. mednum-cli **garde la gestion de la disparition des lieux purs externes** — le mécanisme actuel de purge et de réapparition des identifiants, qui fait leur visibilité ou leur absence sur la carte.

La formulation initiale du 15/10 ajoutait que la sortie de mednum-cli est stockée dans le **bronze** (déjà fait, §2) et que la visibilité des lieux Coop/MIN est **persistée** et non recalculée (déjà fait, §8.5).

**Décisions du 15/10/2026, qui bornent ce chantier :**

- **La Coop reste dans mednum-cli pour l'instant.** Rien ne change de ce côté.
- **Le périmètre immédiat est MIN seul** : faire entrer les lieux MIN dans le rapprochement, pour fermer le trou cartographique.
- **Étape différée, non urgente** : sortir la Coop de mednum-cli, puis appliquer la déduplication au résultat de mednum **et** des lieux Coop **et** MIN. Les éléments chiffrés de cette étape sont consignés au §9 pour le jour où elle sera instruite.
- **Cesser de fonder la publication cartographique sur `structure_cartographie_nationale_id`** : la sortie de mednum va être étendue, et cet identifiant n'est pas stable. L'identité d'un lieu est celle du registre ; l'identifiant carto est rétrogradé au rang d'attribut de provenance. Démonstration et conséquences au **§8.4**.

**Ce que la mesure du 23/10 ajoute** — un fichier national **hors coop** est publié chaque nuit sur data.gouv ; confronté au référentiel, il déplace trois conclusions de ce document (§7) :

- **Le point 1 ne coûte rien.** Ce fichier a le même schéma que le silver, 32 colonnes sur 32. Le réaliser est un changement de paramètre, pas un développement. L'option « lire les fichiers par source » est abandonnée : elle obligerait à refaire la déduplication externe ↔ externe que ce fichier conserve.
- **Le point 3 est déjà la doctrine écrite**, mais il est en panne : l'extinction d'un lieu absent **vide son identifiant**, donc la réapparition que décrit la cible ne peut pas fonctionner. 1 032 lignes sont aujourd'hui dans cet état.
- **Le point 2 n'est pas nécessaire à la première étape.** Les identifiants portent encore la corrélation pour **95,4 %** des records du fichier hors coop, via `main.lieu_appariement`. La bibliothèque du standard devient indispensable à l'étape suivante — quand la Coop sortira de mednum-cli et que plus aucun identifiant ne reliera un record externe à un lieu Coop. Les voies de réutilisation du §6 restent donc valables, mais pour cette étape-là.

→ **Préalable unique et chiffré de la bascule : livrer #1855** (consommer `main.lieu_appariement` par segment avant l'INSERT). Sans lui, le premier run crée **1 754 doublons** ; avec lui, il reste 67 lieux réellement nouveaux, qui doivent naître, et 21 cas à regarder.

## 2. État réel du pipeline — la documentation de référence est périmée

`docs/reference/sources/cartographie-nationale.md` décrit une architecture abandonnée. L'état réel, vérifié dans le code :

- **Le carto-dag ne clone plus mednum-cli.** Il consomme par URL data.gouv le fichier national **déjà dédupliqué**. Le commentaire de `carto-dag-import.py:122-130` est explicite : *« Remplace toute la chaîne mednum-cli (clone git, npm install, transformers, merge, split, enrichissement, dédup par département) »*. Motif affiché : dédup nationale canonique, toutes sources incluses, plus de dépendance à Node.
- **L'orchestration vit dans GitHub Actions chez mednum-cli** : `nightly-publish.yml` (cron 22h48), `process-data.reusable.yml` (`transform` → `merge` → `deduplicate` → `publish`, plus trois jobs de cache).
- **Le découpage par département n'existe plus** ; la déduplication est nationale sur le fichier fusionné.
- **`import.carto` n'existe plus**, supprimée avec V136.
- **Le bronze est déjà alimenté** : `source.carto__structures` reçoit la capture brute pré-transformation (`etl/source_capture.py`, `carto-dag-import.py:136-154`).
- **Chaque source est publiée séparément sur data.gouv.** `process-data.reusable.yml` enchaîne, par source et en parallèle, `transformer.<source>` → `dedupliquer.<source>` (intra-source, seuil 90) → `publier.<source>`. Le fichier national est un produit **en aval** : `fusionner` concatène les sorties, `dedupliquer.merged-json` les déduplique entre elles. Conséquence d'exploitation : aujourd'hui, une source qui échoue fait échouer `merge` — pas de nouveau fichier national du tout, le dag relit celui de la veille. Cette protection tout-ou-rien n'existerait plus si le dag lisait les fichiers par source.
- **Un fichier national « hors coop » est publié chaque nuit**, à côté du fichier complet. Ressource `f07d10de-8ea0-4559-9ead-ef502a6e0ecd`, dans le même jeu de données que la ressource `b5e5a1e1-122e-4f87-b6cf-d1ce342671be` que le dag consomme aujourd'hui (`carto-dag-import.py:90`, `etl/load/load_to_postgresql.py:23`, `contracts/carto__structures.yml:13`). Nom servi : `<date>-la-cartographie-nationale-lieux-de-mediation-numeriques-national-hors-coop.json`. **C'est l'entrée de la cible, et elle existait déjà** (§7).

> Deux conséquences pour la cible :
> **Le point 2 est déjà réalisé** pour sa partie « stockage bronze ».
> **Le point 3 n'est pas un déplacement de code** — le dag n'exécute aujourd'hui *aucun* code mednum-cli. C'est une reprise à neuf.

**À prévoir** : réécrire `docs/reference/sources/cartographie-nationale.md`, qui induit en erreur quiconque instruit ce sujet.

## 3. La découverte structurante : l'intelligence n'est plus dans mednum-cli

L'algorithme de rapprochement **est sorti du dépôt** le 28/08/2026 (commit `6062caa`) vers le paquet npm **`@gouvfr-anct/lieux-de-mediation-numerique`** (aujourd'hui en 4.x). Motif donné dans le message de commit :

> « mednum-cli jugeait les doublons pour son compte, la Coop de la médiation numérique pour le sien. Deux règles, donc deux vérités […]. La règle vit désormais dans `@gouvfr-anct/lieux-de-mediation-numerique`, d'où tous les consommateurs du schéma la tirent. »

Le `find-duplicates.ts` de mednum-cli a été supprimé en entier dans ce commit.

**Réutiliser « l'intelligence de mednum-cli » signifie donc consommer ce paquet**, qui est déjà conçu comme la règle commune. L'Entrepôt en deviendrait le troisième consommateur, ce qui est l'intention affichée de l'extraction.

**Fait favorable** : la bibliothèque du standard est déjà une dépendance partagée de l'écosystème. `mednum-cli` exige `^4.3.0` ; `min` exige `^4.4.0` depuis #2103. L'ajouter côté Entrepôt n'introduit pas une dépendance nouvelle dans l'écosystème, seulement dans ce dépôt.

### 3.1 Ce que contient la règle

Lu sur le paquet publié 4.3.0 (voir §11 sur le niveau de preuve) :

| Brique | Contenu |
|---|---|
| **Vetos** (rejet catégorique) | `sans-identite` (nom « non diffusible / non communiqué / inconnu ») · `sans-emplacement` · `commune-differente` (code INSEE, **arrondissements repliés** sur 75056 / 69123 / 13055) · `typologies-incompatibles` (sauf équivalence RFS ↔ PIMMS) · `meme-source`, sauf fusion interne autorisée |
| **Score** | Moyenne **pondérée** des composantes mesurables : nom ×2, adresse ×1, distance ×1 → nom 50 %, emplacement 50 %. Une composante non mesurable est **absente**, pas ramenée à 100 |
| **Similarité textuelle** | Levenshtein normalisé (`fuzzball.ratio`) **borné par l'écart absolu** : empêche deux libellés longs bâtis sur un même gabarit de passer pour proches |
| **Normalisation** | minuscules, sans accents, ponctuation ; **préfixes équivalents** (`commune de` / `mairie de` / `hôtel de ville de` → `ville`, `communauté de communes` → `cc`…) ; abréviations (`st` → `saint`, `asso` → `association`) ; désinflexion |
| **Distance** | Haversine ; 100 si ≤ 50 m, sinon `5000/m` |
| **Seuils** | inter-sources **80** · intra-source **90** |
| **Typologie déduite du nom** | appliquée **avant** le veto typologique, pour les sources qui n'en fournissent pas |

### 3.2 Ce qui reste dans mednum-cli, et doit y rester

Transformation vers le schéma pivot (31 champs, grammaire JSON déclarative, une config par source), horaires → OSM, typologies déduites du nom, nettoyage d'adresses et table des communes fusionnées, **géocodage BAN** par lot avec cache et détection de lot dégradé, **pivot SIRET dérivé** (établissement actif à la clé d'adresse, concordance de dénomination ≥ 80, exclusion des entités hébergées), enrichissement territorial QPV/FRR, fusion des fichiers, publication data.gouv, unicité des identifiants.

La coupure est **nette dans le code** : `features/transformation` et `features/deduplication` ne se connaissent pas — règle d'architecture vérifiée par `dependency-cruiser`. Elles ne partagent que le type du schéma.

### 3.3 Le point de frontière à instruire

L'enrichissement (BAN, SIRET) **alimente directement la qualité du rapprochement** : un lieu sans coordonnées perd la composante distance, un lieu sans pivot perd une clé naturelle. Si la déduplication part côté Entrepôt et l'enrichissement reste côté mednum-cli, l'Entrepôt rapproche sur des données enrichies par un autre dépôt, à un autre rythme — index SIRET hebdomadaire, cache BAN nocturne. **À trancher avant de figer la frontière.**

### 3.4 L'API publique de la règle est une comparaison de paires

Relevé sur `lib/deduplication/index.d.ts` du paquet 4.3.0 :

```ts
preparer: (lieu: LieuAComparer) => LieuPrepare
comparer: (un: LieuPrepare, autre: LieuPrepare, { allowInternalMerge }?: OptionsComparaison) => Comparaison
```

`Comparaison` est soit `{ vetos: [...] }` — rejet motivé — soit `{ vetos: [], nom, adresse?, distance?, score }`.

Trois conséquences :

- **C'est exactement la forme dont l'Entrepôt a besoin** : comparer un record entrant à un candidat du référentiel, et obtenir un score ou un motif de rejet. Aucune adaptation, aucun détour par la fusion de records.
- **Les seuils ne sont pas dans la bibliothèque.** 80 inter-sources / 90 intra-source vivent dans `mednum-cli/src/features/deduplication/domain/duplication-threshold.ts`, au même endroit que le groupement, la fusion et la composition d'identifiant. Réutiliser la règle, c'est donc recopier deux constantes — exactement le genre d'écart qui a produit la dérive du §5. **À demander à l'équipe mednum : les exporter** ; à défaut, un test de concordance les garde.
- **Aucun *blocking*, et un groupement transitif.** `duplicationComparisons(lieux, allowInternalMerge, lieuxToDeduplicate)` accepte déjà la forme « un sous-ensemble contre un corpus », mais en produit cartésien complet : ~13 000 entrants × ~24 000 lignes du gold. Le *blocking* revient au dag. Et `group-duplicates.ts` chaîne les paires en groupes transitifs : rapprocher chaque entrant du référentiel un par un perd cette propriété, et deux entrants qui ne matchent rien dans le gold mais se matchent entre eux doivent encore être fusionnés avant l'INSERT.

## 4. mednum-cli est utilisable comme bibliothèque

- `src/index.ts` est un **point d'entrée bibliothèque explicite, sans effet de bord**, qui réexporte chaque capacité sous son namespace.
- `package.json` déclare `main`, `types`, `exports`, `bin`, `files` ; le build émet `src/index.ts` et `src/cli/index.ts` séparément, avec les `.d.ts`.
- Le paquet `@gouvfr-anct/mednum` **est publié sur npm** et l'est à chaque push sur `main`.
- Injection de dépendances par ports : **la déduplication n'a que trois ports** (`LOAD_LIEUX`, `SAVE_DEDUPLICATION`, `IS_INCLUDED`), et seule la couche CLI les fournit.

Un intégrateur Node peut donc appeler l'ability de déduplication sans toucher la CLI. **Mais** l'intelligence qui compte n'est plus là (§3) : c'est le paquet du standard qu'il faut consommer.

**Tests** : 76 fichiers `*.spec.ts` colocalisés, en français. La déduplication est bien couverte côté mednum-cli — mais **ces specs testent l'enveloppe, pas la règle**. Les tests de la règle elle-même sont dans l'autre dépôt.

## 5. Un port SQL existe déjà, et il a dérivé

`lieu-appariement-dag.py:232-341` est **déjà une réimplémentation SQL** du scoring de mednum-cli, annoncée comme telle (`:19-21` : « repris de mednum-cli find-duplicates »). Confrontée à la règle actuelle :

| Point | Règle officielle | Port SQL |
|---|---|---|
| Mesure textuelle | Levenshtein borné par l'écart absolu | `public.similarity()` — **trigrammes**, métrique différente |
| Normalisation | préfixes équivalents, abréviations, désinflexion | `lower(unaccent())` seulement |
| Pondération | nom ×2, adresse ×1, distance ×1 | moyenne **simple** 1/1/1 |
| Score distance | 100 si ≤ 50 m, sinon `5000/m` | `max(0, 100 − m/10)` — à 100 m : **90 contre 50** |
| Seuil | **80** | **83** |
| Arrondissements | repliés (75118 → 75056) | `code_insee` brut → **jamais rapprochés** |
| Vetos typologies, « sans identité » | présents | **absents** |

**Le code dont il est « repris » n'existe plus. Le port a survécu à son original.** C'est l'argument décisif contre un portage Python : on sait déjà comment ça finit.

## 6. Voies de réutilisation

> **Portée, depuis la mesure du 23/10** : aucune de ces voies n'est nécessaire à la **première étape** (§7). Les identifiants portent encore la corrélation pour 95,4 % des records, et `main.lieu_appariement` fait le reste. Ce qui suit vaut pour l'**étape suivante** — la sortie de la Coop de mednum-cli —, où plus aucun identifiant ne reliera un record externe à un lieu Coop, et pour les ~360 doublons jamais fusionnés (§9).

Le dag est en **Python**, la règle en **TypeScript**.

| # | Voie | Coût | Ce qu'elle impose |
|---|---|---|---|
| **V1** ⭐ | **Service Node dédié appelant la bibliothèque du standard** : le dag présélectionne les paires en SQL (*blocking* par commune, index spatial, filtre d'état) et lui demande score + vetos | **Faible** — un service de ~100 lignes, pas de portage | Node dans l'infra Airflow (image, CI, chaîne d'appro). **Rien** à mednum-cli. Le bump de version de la règle devient un événement à surveiller |
| V2 | Le dag consomme `@gouvfr-anct/mednum` (dédup complète) en sous-processus, nourri par un export du gold | Moyen — deux adaptateurs | Même contrainte Node, et on récupère **aussi** la fusion de records, dont l'Entrepôt n'a pas besoin : il veut rapprocher un record d'une ligne existante, pas fusionner des lignes. L'inadéquation est propre à cette voie, **pas à la bibliothèque du standard**, dont l'API est une comparaison de paires (§3.4) |
| V3 | Règles rejouées en SQL | Moyen à écrire, **élevé à entretenir** | **C'est déjà ce qui existe, et ça a déjà dérivé** (§5). Zéro dépendance Node, performance Postgres, mais deux vérités |
| V4 | Portage Python | Élevé | Sans les tests de référence de l'autre dépôt, ce n'est pas un portage mais une réécriture, à refaire à chaque évolution de la règle |
| V5 | Appel de la CLI complète en sous-processus | Faible | Retour à l'architecture abandonnée, avec ses motifs de retrait |

**Recommandation : V1.** Le dag fait ce que SQL fait bien — le *blocking* — et délègue ce que SQL fait mal et faux — la mesure normalisée et les vetos — à la règle officielle, appelée là où elle est écrite. Une seule vérité, et rien demandé à mednum-cli.

**Repli si Node est inacceptable dans Airflow : V3 assumée, mais avec un test de concordance** qui rejoue un échantillon de paires contre la bibliothèque et échoue quand les verdicts divergent. Sans ce test, V3 est ce qu'elle est aujourd'hui : une copie périmée.

## 7. Le fichier national hors coop — la bascule, mesurée

Tout ce qui suit a été mesuré le 23/10/2026 en confrontant le fichier publié le matin même au référentiel de la base dev/preprod (run silver du 18/10). Le fichier est rangé hors working tree, dans `~/Dev/data/dataspace/mednum-sans-coop/`.

### 7.1 Le fichier existe, et c'est un remplacement direct

```
20261023-la-cartographie-nationale-lieux-de-mediation-numeriques-national-hors-coop.json
9,3 Mo · 12 790 records · 14 459 segments (14 457 distincts) · 1 323 identifiants composites · 26 sources
```

Le chemin servi est daté à la minute (`20261023-011504`) : c'est un export nocturne, pas un fichier déposé une fois.

**Compatibilité avec le chargeur, vérifiée** : **32 colonnes sur 32** identiques à celles du silver (`DTYPE_CARTO`) — aucune manquante, aucune en trop ; aucun identifiant au-delà de 2 000 octets (le seuil de rejet de `etl/core/carto.py`) ; `date_maj` toujours présente ; 20 records sans `code_insee`, qui partiront en quarantaine comme aujourd'hui. **Changer `national_carto_url` suffit à le charger.**

**Deux résidus coop, tous deux sans conséquence** :

- **53 records** dont l'identifiant est de la forme `Numi_Coop-numérique_<uuid>` — Numi republie des identifiants coop — et qui arrivent avec `structure_coop_id` **pré-rempli par data.gouv**. Sans effet : `etl/core/carto.py:73` écrase cette colonne depuis l'identifiant avec un `^Coop-numérique_<uuid>$` strict, et la regex de `_match` exige `^` ou `__` devant le préfixe. Un identifiant `Numi_Coop-numérique_…` n'est donc jamais lu comme un identifiant coop.
- **2 records** Numi dont un segment terminal est bien `__Coop-numérique_<uuid>`, que `_match` extraira. L'un (`1d3cee97…`) retrouve sa ligne coop du gold, qui porte déjà exactement cet identifiant composite : rien ne change. L'autre lèvera l'avertissement `unknown_coop_id` déjà prévu par le code.

### 7.2 La population externe survit à la bascule

| lieux externes du gold portant un `carto_id` | n |
|---|---|
| total | **10 918** |
| présents dans le fichier **par identifiant entier** | **10 879** |
| absents, mais un segment de leur identifiant est dans le fichier | 18 |
| absents, aucun segment — disparus des sources | 21 |

**Pas de déréférencement de masse.** La raison est que mednum-cli fait **toujours** la déduplication externe ↔ externe dans ce fichier (1 323 identifiants composites) : on n'a pas à la refaire côté Entrepôt, et les identifiants composites du gold restent reconnus à l'identique.

C'est aussi ce qui disqualifie la lecture des fichiers par source : elle rendrait à l'Entrepôt la charge de cette déduplication, et ferait perdre la protection tout-ou-nuit du `merge` (§2).

### 7.3 La seule vraie casse : 1 754 doublons

Sur les 12 790 records, **1 841 ne résolvent pas par leur identifiant entier**. Leur ventilation ne laisse aucune ambiguïté :

| records non résolus par identifiant entier | n |
|---|---|
| **un segment correspond à une ligne COOP** du gold (`Coop-numérique_x__France-Services_825`) | **1 754** |
| un segment correspond à une ligne non coop | 21 |
| **rien ne résout — lieux réellement nouveaux** | **67** |
| **dont déjà connus de `main.lieu_appariement`** | **1 756 / 1 841 = 95,4 %** |

**Le mécanisme.** La ligne coop du gold garde son identifiant composite et reste publiée — elle est protégée de l'extinction par `GARDE_LIGNE_EXTERNE`. Le record externe, lui, arrive désormais sous son seul segment (`France-Services_825`), ne matche plus rien, et part à l'étape 3 : **INSERT**. Les deux apparaissent sur la carte, l'un portant les activités, l'autre une fiche nue.

**Ce n'est pas une hypothèse** : c'est le précédent `dora` du 28/08/2026 — 97 segments défusionnés, 80 doublons visibles en une nuit (§9) — à dix-huit fois l'échelle.

**Et la parade est déjà en base.** `main.lieu_appariement` résout 1 756 de ces 1 841 records, parce que sa clé est le **segment** et non l'identifiant composite. Il ne reste que les 67 vraiment nouveaux, qui doivent naître, et 21 cas à regarder.

→ **#1855 est le coût total de la bascule** : consommer `main.lieu_appariement` par segment avant l'INSERT. Avec lui, le fichier est utilisable tel quel.

### 7.4 Deuxième blocage, trivial : la garde volumétrique

`load_carto_national_file` refuse le run — avant le TRUNCATE — si le fichier contient moins de `seuil × nb_reference` lignes, avec `nb_reference = count(*) WHERE structure_cartographie_nationale_id IS NOT NULL` et un seuil par défaut de 0,8.

| | n |
|---|---|
| records du fichier hors coop | 12 790 |
| référence actuelle (toutes lignes référencées) | 18 935 |
| ratio | **0,675 < 0,8 → échec** |

La référence doit devenir **la population que le fichier est censé couvrir** — les lignes externes, 10 918 — et non toutes les lignes référencées, dont 12 813 coop que ce fichier ne porte plus par construction.

### 7.5 Le point 3 de la cible est en panne : l'extinction vide l'identifiant

`sql_desactiver_absents` (`etl/load/carto_integration_lieux.py:106-126`) fait, dans la même instruction :

```sql
SET visible_pour_cartographie_nationale = FALSE,
    structure_cartographie_nationale_id = NULL
```

Or la réactivation `SQL_REACTIVER_PRESENTS` joint sur `l.structure_cartographie_nationale_id = m.carto_id`. L'identifiant étant vidé à l'extinction, il n'y a plus rien sur quoi se raccrocher au retour du record. Mesuré :

| lignes externes vivantes | n |
|---|---|
| éteintes **avec** leur `carto_id` — seules que la réactivation pourrait rallumer | **0** |
| éteintes, **identifiant vidé** | **1 032** |

La réactivation ne se déclenche donc **jamais** sur une ligne externe, et chacune de ces 1 032 lignes est un doublon en attente du retour de son record. La purge fonctionne, la réapparition non.

Effet de bord à connaître : une ligne externe éteinte n'a plus ni `carto_id` ni `structure_coop_id` — elle est, par ses seuls identifiants, **indistinguable d'un lieu créé dans MIN**. Le seul discriminant restant est `updated_at_min`.

### 7.6 Ce que le harnais de test ne voit pas

`tests/carto/test_cycle_de_vie_lieux.py` monte un état, exécute le SQL réel de `integration_lieux` et annule la transaction. C'est le bon endroit pour garder la règle, mais il a un angle mort qui explique pourquoi la panne du §7.5 n'a jamais été vue :

- les **14 cas décrivent chacun une seule nuit**, et tous partent de `reference: true` ;
- `_identifiants` fabrique des `test-<uuid>` : **aucun cas ne porte d'identifiant composite** ;
- deux cas voisins sont justes séparément et impossibles ensemble — `externe_absent` attend `reference: false` après extinction, et `externe_masque_present` **part** de `visible: false` + `reference: true`, un état que le dag ne produit jamais et que 0 ligne porte en base.

**Les trois tests à écrire**, par ordre de valeur :

1. **un cas à deux nuits** sur le même lieu — absent, puis présent. Il échoue aujourd'hui, et c'est lui qui garde #1855 ;
2. **un cas à identifiant composite** décomposé en segments, qui est le scénario de bascule ;
3. **un diff de concordance** sur `api.carto` : rejouer l'intégration sur le fichier hors coop et vérifier qu'on retrouve les mêmes `lieu_id` publiés. 18 846 lignes de référence, comparables en une requête.

### 7.7 Ordre d'exécution

1. **#1855** — consommer `main.lieu_appariement` par segment avant l'INSERT. Préalable absolu à la bascule, et bénéfique dès aujourd'hui sur les 1 032 lignes éteintes.
2. **Le test à deux nuits**, écrit avant le correctif.
3. **Rebaser la garde volumétrique** sur la population externe.
4. **Basculer `national_carto_url`** sur la ressource hors coop, avec le diff de concordance comme contrôle.

Ni le rapprochement par la bibliothèque, ni la sortie de la Coop de mednum-cli ne figurent dans cette liste : ils relèvent de l'étape suivante (§6, §9).

## 8. Le trou MIN, et ce que le périmètre retenu résout

### 8.1 Le trou

`api.carto` exige `structure_cartographie_nationale_id IS NOT NULL`, et la colonne `id` de la vue **est** ce champ (`V175_20260925__api_carto_nom_usage.sql:88`). MIN crée un lieu sans aucun identifiant externe. Deux verrous en série :

- **Verrou A** — le `carto_id` ne vient que du fichier national ; mednum-cli compte 25 transformers, **aucun pour MIN**, et aucun flux sortant de MIN.
- **Verrou B** — la table `_match` de `etl/load/carto_integration_lieux.py` ne joint que sur `structure_coop_id` et `structure_cartographie_nationale_id`. **Aucun rapprochement par clé naturelle.** Si une source tierce publiait le même lieu, l'étape 3 créerait un **doublon** à côté de la ligne MIN.

Relevé sur la base dev/preprod (`main.lieu_inclusion`, lignes vivantes), les deux dates :

| | 15/10 | 23/10 |
|---|---|---|
| Lieux vivants | 24 367 | **24 816** |
| avec `carto_id` | 18 797 | **18 935** |
| — dont `carto_id` composite (`__`) | — | **2 761** |
| avec `coop_id` | 12 807 | 12 813 |
| touchés par MIN (`updated_at_min`) | 3 | **53** |
| portant `source = 'Mon Inclusion Numérique'` | 2 | **47** |
| **créations MIN réelles** (ni `carto_id` ni `coop_id`) | 2 | **3** |
| **MIN, marquées visibles, sans `carto_id` → invisibles sur la carte** | **1** | **0** |

> ⚠️ **`source` n'est plus un indicateur de provenance.** Sur les 47 lignes portant `source = 'Mon Inclusion Numérique'`, **44 ont un `carto_id`** de source externe — `France-Services_825__Paca_c01d…`, `dora_dora--03227cff…`, `Loire-Atlantique_a976e9c8…`. Ce sont des lieux de sources tierces dont une écriture MIN a écrasé la colonne `source`. Les créations MIN réelles sont **3**, toutes invisibles : le trou mesure donc 0 aujourd'hui, non parce qu'il est refermé, mais parce qu'il est vide. Toute mesure de la population MIN doit se faire sur `updated_at_min` et l'absence des deux identifiants, jamais sur `source`.

Le cas est documenté et testé comme attendu : `tests/carto/cas_cycle_de_vie_lieux.yml`, cas `min_cree_sans_reference` — « conservé, mais pas encore sur la carte ».

### 8.2 Un lieu MIN est rapprochable

MIN écrit nom, adresse (via `main.adresse` : code INSEE, code postal, voie, numéro, `geom`), SIRET, typologies, `source = 'Mon Inclusion Numérique'`. **Toutes les entrées de la fonction de comparaison du standard sont disponibles**, et la valeur de `source` garantit que le veto « même source » ne bloque jamais face à une source tierce. Le SIRET offre même une clé exacte que la règle n'exploite pas aujourd'hui — à considérer comme pré-filtre.

### 8.3 Ce que le périmètre « MIN seul » résout

Faire entrer les lieux MIN dans le rapprochement côté Entrepôt supprime le **verrou B** : un lieu MIN que publie aussi une source tierce est reconnu comme le même lieu, au lieu de produire un doublon.

Cela ne suffit pas à le rendre visible, et la réponse n'est **pas** de lui frapper un identifiant carto : voir ci-dessous.

### 8.4 L'identifiant carto ne peut pas porter l'identité d'un lieu

**Décision de cadrage : cesser de fonder la publication cartographique sur `structure_cartographie_nationale_id`.** Deux raisons, dont la seconde est dirimante.

**a. La sortie de mednum va être étendue.** Le périmètre des sources agrégées change ; un identifiant qui signifie « record du fichier national » ne peut pas rester la clé d'identité d'un référentiel dont le flux national n'est qu'un contributeur parmi d'autres.

**b. Cet identifiant n'est pas stable.** Il est muté par quatre mécanismes distincts, tous vérifiés dans le code :

| Mécanisme | Où | Effet |
|---|---|---|
| **Composition à la fusion** | `mednum-cli` `merge-lieux.ts:76-80` : `[id₁, id₂].sort().join('__')` | Deux records fusionnés produisent un identifiant nouveau ; les deux précédents cessent d'exister. L'ordre dépend du tri, donc du jeu fusionné |
| **Décomposition à la défusion** | le mécanisme inverse | Mesuré : 97 segments `dora` défusionnés le 28/08/2026 → **80 doublons visibles en une nuit** |
| **Empreinte de contenu** | `mednum-cli` `id.field.ts:31-48` : sans colonne d'identifiant déclarée, le fragment est `sha256(nom \| commune \| voie)` tronqué à 16 | **Renommer un lieu change son identifiant.** Le commentaire du code montre que l'instabilité est connue — l'empreinte est calculée sur l'adresse *de la source* et non sur celle de la BAN, parce que « neuf adresses publiées sur cinquante-trois ont changé en une après-midi ». La dérive par le contenu subsiste |
| **Mutation par l'Entrepôt lui-même** | `etl/load/carto_integration_lieux.py` — 6 instructions | Mis à `NULL` quand le record est absent (`:118`) ; mis à `NULL` sur une ligne puis **reposé sur une autre** au double match (`:229`, `:235`) ; réattribué au rattachement coop (`:247`) |

Un identifiant composé, décomposé, dérivé du contenu, annulé et déplacé d'une ligne à l'autre ne peut être ni la clé primaire d'une vue publique, ni le droit d'entrée sur la carte. C'est pourtant les deux rôles que lui donne `api.carto` aujourd'hui (`V175_20260925__api_carto_nom_usage.sql:88`, et sa colonne `id` **est** ce champ).

**C'est la cause commune** du trou MIN, des doublons de défusion, et du danger du retrait de la Coop (§9). Ces trois symptômes n'en sont qu'un.

#### Ce que ça implique

| Rôle | Aujourd'hui | Cible |
|---|---|---|
| **Identité** d'un lieu | `structure_cartographie_nationale_id` | **`main.lieu_inclusion.id`** — le registre fait foi, conformément à la doctrine déjà actée |
| **Corrélation** avec le flux national | la même colonne, mono-valuée | **`main.lieu_appariement`**, clé par **segment** — déjà conçue ainsi, précisément parce que les identifiants composites ne sont pas stables (`V152_20260819__creer_lieu_appariement.sql:9-13`) |
| **Droit d'entrée sur la carte** | `carto_id IS NOT NULL` | `visible_pour_cartographie_nationale` et `deleted_at IS NULL` — l'état, qui appartient aux outils de gestion |

`structure_cartographie_nationale_id` n'est pas à supprimer dans l'immédiat : il reste utile au flux pour se repérer. Il est à **rétrograder** au rang d'attribut de provenance, et à retirer de la vue publique.

Argument supplémentaire, structurel : dès que l'Entrepôt fera le rapprochement, **un lieu du gold pourra correspondre à plusieurs records entrants**. Une colonne scalaire ne peut pas le représenter. La corrélation doit vivre dans une table, et cette table existe.

#### Le coût, et pourquoi il est plus faible qu'il n'y paraît

`api.carto.id` est un contrat public : en changer la nature touche tous les consommateurs de la carte. Mais l'identifiant qu'ils ont mémorisé **n'est déjà pas durable** — il change à chaque fusion, défusion ou renommage en amont, silencieusement. On n'échange donc pas « un contrat stable » contre « une rupture », mais **une rupture récurrente et silencieuse contre une rupture unique et annoncée**.

Argument de cohérence : la vue opendata (`V145_20260730__opendata_via_lieu_inclusion.sql:70-72`) sert déjà les lieux sur `structure_cartographie_nationale_id IS NOT NULL **OR** visible_pour_cartographie_nationale`. **L'open data publie donc déjà les lieux MIN ; seule `api.carto` les exclut.** L'asymétrie est l'anomalie.

#### Reste à instruire

- Quel identifiant public exposer à la place, et sous quelle forme (identifiant du registre nu, ou préfixé pour rester lisible).
- Qui consomme `api.carto.id` et le mémorise, pour calibrer l'annonce et une éventuelle période de double exposition.
- Si l'ancien identifiant doit rester servi en colonne secondaire pendant la transition.

### 8.5 Le point 4 de la cible est déjà aux trois quarts fait

Existe déjà dans `etl/load/carto_integration_lieux.py` :

- `GARDE_LIGNE_EXTERNE` (`:29`) — seules les lignes ni Coop ni MIN voient leur état piloté par le flux ;
- `SQL_REACTIVER_PRESENTS` (`:82-90`) — externe présent au fichier → rallumé, jamais un supprimé ; **en pratique jamais déclenché**, l'extinction ayant vidé l'identifiant sur lequel il joint (§7.5) ;
- `sql_desactiver_absents` (`:106-126`) — externe absent → éteint **et déréférencé** ;
- les données suivent « le plus frais gagne » ;
- **spécification exécutable** : `tests/carto/cas_cycle_de_vie_lieux.yml`, 14 cas rejoués sur base contre le SQL réel — mais chacun sur une seule nuit, et aucun sur identifiant composite (§7.6).

« Pur externe géré dans une boucle » = réactivation + désactivation, qui est bien une boucle par run. « Coop/MIN persisté » = la garde. **Ce qui manque** : la désactivation compare aujourd'hui `structure_cartographie_nationale_id` à un identifiant unique ; si le rapprochement migre, elle devra comparer à l'**ensemble des records rapprochés du lieu**.

## 9. Étape différée — sortir la Coop de mednum-cli

Consigné ici pour le jour où cette étape sera instruite. **Ce n'est pas le périmètre actuel.**

> **Distinction à tenir, depuis le 23/10.** Deux choses étaient confondues sous « sortir la Coop de mednum-cli » :
> — **ce que l'Entrepôt ingère** : réglé, et mesuré au §7. Le fichier hors coop existe, l'Entrepôt peut l'ingérer sans rien demander à mednum-cli, et le coût est #1855 ;
> — **ce que mednum-cli publie** au national : toujours ouvert, et c'est une question d'open data, pas d'ingestion. Le fichier national complet doit rester dédupliqué pour ses consommateurs externes ; le retrait de la Coop leur ferait perdre ~30 % des lieux.
> Ce qui suit ne concerne plus que le second.

Le retrait technique est trivial : un script `transformer.coop-numerique`, une config de mapping, un `dedupliquer.*` et un `publier.*`, l'extraction du `coop_id`, un identifiant dans la liste d'exclusions, la source dans trois listes de workflow.

**Le problème est ailleurs.** Mesuré sur le silver, aux deux dates :

| | 15/10 | run du 18/10 |
|---|---|---|
| Records du fichier national | 18 765 | **18 766** |
| portant un segment `Coop-numérique_<uuid>` | 7 709 | **7 775** |
| — dont coop seul | 6 043 | 6 044 |
| — dont **composites coop + externe** | 1 666 | **1 731** |
| **segments externes libérés par le retrait** | 2 056 | **2 144** |
| records sans aucun segment coop | — | 10 991 |
| — dont **composites externe ↔ externe** | — | **1 011** |

Au premier run après retrait, sans autre changement : les 6 043 records coop purs disparaissent du fichier (les lignes gold sont protégées par `GARDE_LIGNE_EXTERNE` et gardent leur `carto_id`, mais plus aucun **nouveau** lieu Coop ne pourra jamais en obtenir) ; et les 1 666 composites se défont en 2 056 records autonomes portant un identifiant neuf, qui ne matchent plus rien et partent en INSERT → **jusqu'à 2 056 doublons neufs sur la carte en une nuit**.

**Ce n'est pas une hypothèse.** `analyse_defusions_dora_dora_20260828.md` : le 28/08/2026, mednum a défusionné 97 segments `dora` ; le carto-dag a créé 108 lieux externes et **80 doublons visibles sur la carte en une seule nuit**. Le retrait de la Coop, c'est le même mécanisme à vingt fois l'échelle.

**La parade existe déjà.** `main.lieu_appariement` (`V152_20260819__creer_lieu_appariement.sql:9-13`) a été créée exactement pour ça :

> « Cette mémoire **survit au retrait de la coop des sources mednum** (le record redevenu "France-Services_789" reste rattaché au lieu). »

La clé est le **segment** d'identifiant, pas l'identifiant composite. **Vérifié aux deux dates : sur les segments que le retrait libérerait, tous sont déjà connus — 2 056/2 056 le 15/10, 2 144/2 144 le 18/10. Couverture 100 %.** La table contient 11 097 lignes (10 562 `auto`, 534 `a_valider`, 1 `valide`).

**Mais sa couverture s'arrête à la Coop.** Sur les 14 434 segments externes du fichier national, 2 125 ne résolvent ni dans le gold ni dans la table — et **2 122 d'entre eux proviennent de composites externe ↔ externe**, contre **0** issu d'un composite coop. La table a été construite pour la sortie de la Coop, pas pour la décomposition générale des identifiants. Le rattrapage est à portée : les **1 011 / 1 011** records composites externe ↔ externe résolvent leur identifiant composite dans le gold, donc chacun de leurs segments se rattache par un seul INSERT. Ce rattrapage **n'est pas nécessaire à la bascule du §7** — le fichier hors coop conserve ces composites — mais il le deviendrait si l'entrée passait un jour aux fichiers par source.

**Mais rien ne la consomme** : seuls le DAG qui l'écrit, un script de pré-validation et la page de revue côté MIN. Le carto-dag ne la consulte pas avant de créer un lieu externe — **c'est le chaînon #1855, non livré.**

→ **Prérequis absolu au retrait de la Coop : livrer #1855.** Et il est bénéfique dès aujourd'hui, indépendamment : les 80 doublons du 28/08 ne seraient pas nés.

Risque résiduel que la mémoire ne couvre pas : les doublons coop ↔ externe **jamais fusionnés par mednum** (534 candidats `a_valider` au 23/10). Après retrait, mednum ne les fusionnera plus ; c'est au rapprochement côté Entrepôt de les attraper. Ce chiffre est le bon ordre de grandeur de ce que l'intelligence migrée doit rattraper.

## 10. Ce qui n'est pas tranché

0. **L'identifiant public de remplacement** : forme exacte, inventaire des consommateurs d'`api.carto.id`, période de double exposition éventuelle (§8.4).
1. **Le dépôt `lieux-de-mediation-numerique` n'a pas été lu.** Seul le paquet npm compilé l'a été. Rien n'est connu de sa couverture de tests, de son rythme de publication, de sa gouvernance. **C'est le dépôt le plus déterminant pour la cible et celui sur lequel on a le moins d'information.** → le cloner et lire son module de déduplication et ses specs.
2. **La frontière enrichissement / rapprochement** (§3.3).
3. **Le coût d'un rapprochement sur tout le gold** : ~13 000 records contre ~24 000 lignes. Tenable avec *blocking* par commune, mais la distribution par commune n'a pas été mesurée (Paris, Lyon, Marseille après repli des arrondissements : les blocs peuvent être gros).
4. **Le statut de `@gouvfr-anct/mednum` comme bibliothèque** : publié avec un point d'entrée et des exports, mais rien n'indique qu'un consommateur externe existe ni que la stabilité des exports soit un engagement. Si l'Entrepôt en dépend, il en devient le premier consommateur — un statut à acter avec l'équipe mednum, pas à supposer.
5. Pour l'étape différée seulement : **qui consomme le fichier national** hors carto-dag (le retrait de la Coop lui ferait perdre ~30 % de ses lieux) ; **la couverture d'appariement en production** le jour J ; le comportement du `publier` par source sur data.gouv.
6. **Le changement de régime quand MIN édite un lieu purement externe.** Une seule écriture pose `updated_at_min` et fait sortir ce lieu de la boucle de cycle de vie **pour toujours** : sa visibilité ne suit plus le fichier. C'est cohérent avec la doctrine — l'état appartient aux outils de gestion — mais une correction de détail suffit aujourd'hui à prendre possession du cycle de vie d'un lieu. À acter, ou à conditionner.
7. **Les seuils 80/90 : recopiés ou exportés ?** Ils ne sont pas dans la bibliothèque du standard (§3.4). Recopiés, ils dérivent comme le port SQL. Un export, ou un test de concordance, est à demander à l'équipe mednum.
8. **Les 67 records du fichier hors coop que rien ne résout**, et les 21 dont un segment pointe une ligne non coop (§7.3) : à regarder un par un avant la bascule, c'est un volume qui le permet.
9. **La couverture d'appariement en production**, et non sur dev/preprod : tous les chiffres du §7 viennent de la base dev. Le même relevé est à refaire en prod avant la bascule.

## 11. Méthode et niveau de preuve

| Affirmation | Statut |
|---|---|
| Le dag ne clone plus mednum-cli ; bronze déjà alimenté ; plus de découpage par département | **Vérifié** dans le code sur `main` |
| Filtre d'`api.carto`, jointures de `_match`, gardes d'état, vue opendata | **Vérifié** dans le code |
| Volumétries (18 765 / 7 709 / 1 666 / 2 056), couverture 2 056/2 056, gold (24 367 / 18 797 / 12 807), **1 lieu MIN invisible** | **Vérifié** par requête sur dev/preprod le 15/10/2026 |
| Contenu de la règle (vetos, score, seuils, normalisation) | **Lu sur le paquet npm compilé**, pas sur le dépôt source |
| Dérive du port SQL | **Vérifié** par comparaison code à code |
| Instabilité de l'identifiant carto : composition, empreinte de contenu, 6 mutations côté Entrepôt | **Vérifié** dans le code (`merge-lieux.ts:76-80`, `id.field.ts:31-48`, `carto_integration_lieux.py`) |
| Précédent dora du 28/08 (80 doublons) | Repris de `analyse_defusions_dora_dora_20260828.md`, non recalculé |
| Fichier hors coop : existence, 12 790 records, 32/32 colonnes, 0 id > 2 000 octets, 20 sans `code_insee` | **Vérifié** sur le fichier téléchargé le 23/10/2026 |
| 10 879/10 918 externes présents par identifiant entier ; 1 841 non résolus dont 1 754 coop, 21 non coop, 67 rien ; 1 756 connus de `lieu_appariement` | **Vérifié** par jointure du fichier sur la base dev/preprod le 23/10/2026 |
| Garde volumétrique à 0,675 ; réapparition jamais déclenchée (0 ligne) ; 1 032 externes éteints identifiant vidé | **Vérifié** par requête et lecture de `load_to_postgresql.py` / `carto_integration_lieux.py` |
| Inoffensivité des 53 ids `Numi_Coop-numérique_…` | **Vérifié** dans le code (`etl/core/carto.py:73`, regex de `_match`) et par relevé des 2 cas à segment terminal |
| `source` écrasé par les écritures MIN : 44 des 47 lignes « source MIN » portent un `carto_id` externe | **Vérifié** par requête le 23/10/2026 |
| API publique de la règle (`preparer`/`comparer`), seuils hors bibliothèque, groupement transitif, absence de *blocking* | **Vérifié** sur le paquet 4.3.0 compilé et le code de `mednum-cli` |
| Angle mort du harnais de test (14 cas d'une nuit, aucun identifiant composite, `externe_masque_present` inatteignable) | **Vérifié** par lecture de `tests/carto/` et requête (0 ligne dans l'état de départ du cas) |
| Inventaire des transformers, orchestration GitHub Actions, structure de la bibliothèque | Relevé dans `mednum-cli` au commit `ccfe979` (14/10/2026) |

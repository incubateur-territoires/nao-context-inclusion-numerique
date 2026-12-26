# Cycle de vie des lieux et des personnes — matrice de preuve

*Chaque assertion des documents [`cycle-de-vie-lieux-personnes.md`](cycle-de-vie-lieux-personnes.md)
et [`cycle-de-vie-lieux-personnes-support.md`](cycle-de-vie-lieux-personnes-support.md),
découpée en sous-assertions par strate, avec un pointeur vers sa preuve.*

> **Méthode.** Une assertion du doc narratif fait presque toujours jouer
> plusieurs strates (app coop, SQL dataspace, ETL, loaders MIN, front
> carte). Ici, chaque assertion reçoit un identifiant, est découpée en
> sous-assertions **par module qui l'influence**, et chaque sous-assertion
> pointe vers sa preuve avec un **statut honnête** — jamais « testé » si ce
> n'est pas testé. Les ❌ sont des trous de preuve assumés : chacun est un
> candidat de test à créer (liste récapitulative en fin de document).
>
> **Les dates portées ici ne sont pas de l'historique** : « mesuré le », « relu
> le », « vérifié le » datent la **preuve**, et une preuve sans date est une
> preuve périmée qui s'ignore. L'histoire des règles elles-mêmes est tenue à
> part dans [`cycle-de-vie-evolutions.md`](cycle-de-vie-evolutions.md).
>
> Inventaire initial : 17/09/2026. Dernier balayage contre le code : 30/10/2026
> (#2208). Les pointeurs 📄 sont datés par nature : vérifier le code avant de
> s'y fier des mois plus tard.

## Statuts de preuve

| Statut | Signification | Force |
|---|---|---|
| ✅ **TU-CI** | test unitaire dans `tests-unitaires/`, **bloquant en CI** (une MR qui le casse ne merge pas) | la plus forte : la preuve se défend toute seule |
| 🧪 **TI-manuel** | test d'intégration automatisé dans `tests/` (nécessite `DATABASE_URL`), **hors CI** — exécution manuelle | forte, mais peut se périmer sans bruit |
| 🔎 **sondé** | invariant prod rejouable (SQL lecture seule) — prouve l'*état observé*, pas le code | complémentaire des tests |
| 📄 **constaté** | vérifié par lecture de code à la date indiquée (pointeur fichier) | la plus faible — se périme |
| 🤝 **chez la coop** | la preuve vit dans le repo coop (leurs tests, leur CI) — on pointe, on ne possède pas | à faire acker par eux |
| ❌ **à créer** | aucune preuve automatisée — trou assumé | candidat de ticket |

⚠️ Constat structurel d'entrée : **la CI GitLab ne bloque que sur
`tests-unitaires/`**. Toute la spec exécutable carto (`tests/carto/`) est
🧪 TI-manuel — la brancher en CI est l'action la plus rentable de ce document
(→ A-01).

---

## T — Assertions transversales (arbitrage et suppression)

### T-01 « Un `updated_at` par source ; `updated_at` global = colonne générée, jamais écrite »

| Sous-assertion | Module | Preuve |
|---|---|---|
| `lieu_inclusion.updated_at` est `GENERATED ALWAYS` (GREATEST des 3) | migration (V153/V163) | 📄 catalogue pg (`\d main.lieu_inclusion`) — ❌ TI à créer : un UPDATE de `updated_at` doit échouer |
| aucun écrivain dataspace ne tente d'écrire `updated_at` | ETL | 📄 constaté 15/10/2026 : depuis la suppression du filet (#2102), aucun traitement dataspace n'écrit les lignes coop du registre ; la vérification quotidienne ne fait que lire (✅ TU-CI `tests-unitaires/coop/test_coherence_lieux_coop.py::test_la_verification_ne_fait_que_lire`) |
| idem côté coop (modèle Prisma en `dbgenerated`) | app coop | 🤝 PR coop #615 (schéma Prisma) |
| idem côté MIN (modèle Prisma) | MIN | 📄 schéma Prisma min (17/09/2026) |

### T-02 « En cas de conflit, le plus frais gagne — à dates honnêtes »

| Sous-assertion | Module | Preuve |
|---|---|---|
| l'enrichissement carto d'une ligne commune n'écrase que si plus frais | `etl/load/carto_integration_lieux.py` (`WHERE_PLUS_FRAIS` : `m.date_maj::timestamp > COALESCE(l.updated_at, '-infinity')`) | 🧪 TI-manuel `cas_cycle_de_vie_lieux.yml` (`externe_present_moins_frais`, `min_present_moins_frais`) — le SQL réel est exécuté sur base |
| la garde porte sur la **ligne**, pas sur le champ : quand elle passe, tout le bloc `SET_DONNEES_CARTO` est réécrit | idem | 📄 constaté 30/10/2026 (l. 60-96 ; seul `adresse_id` a un `COALESCE`) — ❌ aucun test ne fixe cette granularité |
| `date_maj` est de type `date` : une édition MIN ou coop du jour bloque l'import du jour | idem + contrat `contracts/carto__structures.yml` | 📄 constaté 30/10/2026 — conséquence documentée (piège n° 10), non testée |
| personnes : AC n'update que si `updated_at_ac` amont > local | `etl/load/aidants_connect.py` | 📄 UPDATE conditionnel — ❌ TU à créer (le SQL est inline, non extrait dans core/) |
| ⚠️ les dates coop antérieures au 07/07/2026 ne sont PAS honnêtes (bumps de masse) | donnée prod | 🔎 constat chiffré (12 086/12 708) — pas de sonde permanente ; limite documentée, pas corrigée |

### T-03 « Une valeur bat un vide ; un NULL externe n'écrase jamais »

| Sous-assertion | Module | Preuve |
|---|---|---|
| id-poste ne remplace jamais une valeur existante (COALESCE) | `schema-idPoste.py` | 📄 `process_personne_upsert_file` — ❌ TU à créer |
| contact lieu : combinaison clé par clé, l'archive comble les trous coop | V160 (backfill, ponctuel) | 🔎 divergences prod `contact.*` (stock hérité). Plus aucun batch ne recombine le contact depuis #2102 (15/10/2026, filet supprimé) : sa preuve ✅ TU-CI est retirée avec le code |
| contact personne : fusion JSONB `contact \|\| EXCLUDED.contact` | `schema-idPoste.py` | 📄 — ❌ TU à créer |
| ⚠️ **la règle ne vaut pas pour les données de lieu du flux quotidien** : un champ absent du record écrase la valeur connue dès que la ligne est plus fraîche (seul `adresse_id` est protégé par un `COALESCE`) | `etl/load/carto_integration_lieux.py` (`SET_DONNEES_CARTO`) | 📄 constaté 30/10/2026 — écart entre le principe énoncé et le code, documenté en piège n° 14 ; ❌ aucun test, et aucune décision prise |

### T-04 « L'effacement humain retire SA contribution ; jamais d'arbitrage silencieux (difftool) »

| Sous-assertion | Module | Preuve |
|---|---|---|
| le difftool est présenté avant modification d'un lieu divergent | app coop | 🤝 PR coop #615 (leurs tests UI) — nous n'avons AUCUNE preuve de notre côté |
| la vue divergences fournit le matériau exact du difftool | V161/V166/V176 | 🧪 TI-manuel partiel (contrôle de santé §1-2) — ❌ TI dédié à créer (cas synthétiques par champ) |

### T-05 « Le registre fait foi : plus aucun traitement n'écrit le registre à la place de la coop » (révisée le 15/10/2026, #2102)

Jusqu'au 15/10/2026 : « toute réconciliation gardée par date est aveugle → le
filet compare les valeurs » (miroir métier `SQL_RAFRAICHIR_METIER`). Le miroir
a été retiré, puis le filet entier et le DAG `coop-import` : le registre fait
foi (confirmé par l'équipe Coop) et MIN y corrige les lieux coop. La leçon sur
les gardes par date reste vraie (§ 1.3 du doc technique) mais n'a plus de
porteur. Le seul traitement dataspace restant sur ce périmètre est une
vérification en lecture seule (L-03).

| Sous-assertion | Module | Preuve |
|---|---|---|
| ~~`SQL_RAFRAICHIR_METIER` compare les 20 champs par valeur~~ | ex-filet | **obsolète** — requête retirée en #2102 |
| ~~le rattrapage est idempotent (`metier_rafraichi = 0`)~~ | ex-filet | **obsolète** — clé de bilan retirée en #2102 |
| ~~aucune requête du filet ne réécrit une ligne inscrite~~ | ex-filet | **obsolète** — le filet est supprimé (#2102) ; remplacé par la sous-assertion suivante |
| la vérification quotidienne n'exécute que des SELECT et ne valide aucune transaction | `etl/coherence_lieux_coop.py` | ✅ TU-CI `tests-unitaires/coop/test_coherence_lieux_coop.py::test_la_verification_ne_fait_que_lire` |
| sur base, la vérification n'inscrit, ne retire ni ne modifie aucune ligne du registre | `etl/coherence_lieux_coop.py` | 🧪 TI-manuel `tests/coop/test_coherence_lieux_coop.py` (les cas « absent », « orphelin » et L-11 comparent l'état après coup) — l'absence d'écriture dans `coop.*` n'est prouvée que par le TU (SELECT seuls) |
| le DAG ne contient plus aucune tâche d'écriture (vérification + `tests_main`) | `verification-coherence-lieux-coop-dag.py` | 📄 constaté 15/10/2026 — le job CI `test-dag` charge le DAG ; ❌ pas d'assertion sur la liste des tâches |

### T-06 / T-07 / T-08 « Rien n'est supprimé physiquement — sauf fusion »

| Sous-assertion | Module | Preuve |
|---|---|---|
| aucun DAG dataspace ne DELETE un lieu ou une personne (hors fusion) | tous les DAGs | 📄 revue exhaustive 17/09/2026 (grep DELETE) — invariant non testable simplement ; re-vérifier à chaque nouveau DAG |
| fusion personnes : DELETE de la perdante + journal d'audit | `personne-reconciliation-dag.py:308` | 📄 + 🔎 `audit.personne_merge_log` (toute disparition doit avoir sa ligne) — ❌ TU à créer sur la fonction de fusion |
| fusion lieux coop : DELETE physique du lieu source | coop `mergeLieuInclusion.ts` | 📄 (17/09/2026) — 🤝 leurs tests |
| fusion lieux coop : écho `deleted_at` au référentiel (`retirerDuRegistre`, coop 11/09/2026) | coop `fusionner-des-lieux.mutation.ts` | 🤝 leur test `fusionner-des-lieux.steps.ts` (« couvrir la répercussion de la fusion au registre ») |
| ~~suppression PHYSIQUE coop sans écho → l'inscription orpheline est retirée par le filet~~ | ex-filet (SEPT #1950) | **obsolète** depuis #2102 — plus rien ne retire un orphelin d'office |
| suppression PHYSIQUE coop sans écho → l'inscription orpheline est **signalée** (verdict NOK), jamais retirée ; une inscription déjà supprimée n'est pas orpheline | `etl/coherence_lieux_coop.py` (`SQL_INSCRIPTIONS_ORPHELINES`) | 🧪 TI-manuel `tests/coop/test_coherence_lieux_coop.py` (`test_une_inscription_orpheline_est_signalee_sans_etre_retiree`, `test_une_inscription_deja_supprimee_n_est_pas_orpheline`) + 🔎 contrôle §7 (0 attendu) |

---

### T-09 « Ce qui est exposé à l'outil LLM ne contient aucune donnée nominative »

Le rôle `nao_ro` ne lit que le schéma `llm` (V102/V103/V172, puis V173/V178/V179
qui en ont étendu le périmètre) : vues curées, aucun droit direct sur les tables
de base ni sur `audit` / `source`. Assertion transverse à tous les pivots, y
compris ceux hors périmètre de ce trio.

| Sous-assertion | Module | Preuve |
|---|---|---|
| aucune clé nominative dans les instantanés JSONB exposés | `llm.purger_pii` / `llm.cles_pii` (V172) | ✅ `tests/test_llm_sans_pii.py::test_aucune_cle_nominative_exposee` |
| aucune clé JSONB **inconnue** servie au LLM (la purge est une liste noire : toute clé nouvelle doit être qualifiée) | idem | ✅ `tests/test_llm_sans_pii.py::test_aucune_cle_inconnue` |
| aucune adresse mail en valeur, y compris dans du texte libre | idem | ✅ `tests/test_llm_sans_pii.py::test_aucun_courriel_en_valeur` — a effectivement attrapé des adresses dans `presentation_detail` (instantanés hérités de `structures-similarities-merge`), d'où leur mise en liste noire |
| `nao_ro` n'a aucun accès direct à `audit` ni `source` | V172 (vues `security_invoker = false`, aucun GRANT sur ces schémas) | 📄 vérifié le 22/09/2026 (`SET ROLE nao_ro` → `permission denied for schema audit`) — ❌ pas de test automatisé du périmètre de droits |
| une requête de `nao_ro` ne peut pas bloquer la base ni l'assistant | V180 (`statement_timeout` 2 min, `idle_in_transaction_session_timeout`, `lock_timeout` 10 s) | 📄 incident du 06/10/2026 (requête jamais revenue, assistant indisponible jusqu'au redémarrage) — ❌ pas de test |

---

## L — Les lieux

### L-01 « La double écriture coop : update / adoption / insert, dans la même transaction »

| Sous-assertion | Module | Preuve |
|---|---|---|
| les 3 chemins + la transaction unique | app coop | 🤝 PR coop #615 — revue croisée faite (sept. 2026), aucune preuve chez nous |
| l'adoption ne peut pas violer la contrainte unique `carto_id` | app coop + contrainte SQL | 📄 contrainte unique (catalogue) + 🤝 |
| ~~filet = filet, pas concurrent : il n'insère que les manquants~~ | ex-filet | **obsolète** depuis #2102 — la double écriture est le seul chemin ; plus aucun traitement n'inscrit un lieu coop d'office |
| un lieu coop vivant absent du registre est **signalé** (verdict NOK), pas inscrit ; un lieu coop supprimé absent du registre n'est pas signalé | `etl/coherence_lieux_coop.py` | 🧪 TI-manuel `tests/coop/test_coherence_lieux_coop.py` (`test_un_lieu_coop_vivant_absent_du_registre_est_signale_sans_etre_inscrit`, `test_un_lieu_coop_supprime_et_absent_du_registre_n_est_pas_signale`) |
| preuve de vie en prod (écritures signées `edited_by='coop'`, source posée) | prod | 🔎 contrôle de santé §5 |

### L-02 « Grants et périmètre d'écriture du rôle coop (documentaires, sonum propriétaire) »

| Sous-assertion | Module | Preuve |
|---|---|---|
| les grants V160 listent le périmètre officiel | V160 | 📄 migration — vérifiable par `\dp` |
| l'app coop se connecte en `sonum`, propriétaire | infra coop | 🤝 vérifié par la coop (10/09/2026) — invérifiable de notre côté, dette de gouvernance #1943 |

### L-03 « Vérification quotidienne en lecture seule : trois cas, verdict OK/NOK, rien n'est corrigé » (réécrite le 15/10/2026, #2102 ; troisième cas le 27/10/2026)

Remplace « Le filet : manquants → compteurs → orphelins, avec bilan ». Le filet
(`coop-import`, clés de bilan `inseres`, `compteurs_rafraichis`,
`orphelins_retires`, `reste_sans_registre`) est supprimé ; le DAG
`verification-coherence-lieux-coop` (08:00) constate et publie, sans écrire.

Le 27/10/2026, un **troisième cas** est ajouté : les deux premiers traitaient
`deleted_at` de façon asymétrique — les orphelines le filtraient
(`r.deleted_at IS NULL`), l'absence du registre non (`NOT EXISTS` sur le seul
`structure_coop_id`). Un lieu coop vivant dont l'inscription portait un
`deleted_at` passait donc pour cohérent, le cas 1 cherchant l'absence de ligne
quand la ligne était là. Il manquait pourtant à MIN et à la carte.

| Sous-assertion | Module | Preuve |
|---|---|---|
| verdict OK si aucun des trois cas, NOK sinon ; no-op si schéma coop ou registre absent | `etl/coherence_lieux_coop.py` | ✅ TU-CI `test_coherence_lieux_coop.py` (`test_verdict_ok_quand_rien_ne_diverge`, `test_verdict_nok_sur_un_lieu_absent_ou_une_inscription_orpheline`, `test_verdict_nok_sur_une_inscription_supprimee_d_un_lieu_coop_vivant`, `test_no_op_sans_schema_coop`) |
| cas 3 : une inscription supprimée sous un lieu coop vivant est signalée, et n'est pas relevée | idem (`SQL_INSCRIPTIONS_SUPPRIMEES`) | 🧪 TI-manuel `tests/coop/test_coherence_lieux_coop.py::test_une_inscription_supprimee_sous_un_lieu_coop_vivant_est_signalee` |
| cas 1 et cas 3 restent **disjoints** : causes et actions correctives différentes, aucun lieu compté deux fois (le cas 1 ne regarde toujours pas `deleted_at`, volontairement) | idem | ✅ TU-CI `test_une_inscription_supprimee_reste_distincte_d_un_lieu_absent_du_registre`, `test_le_cas_absent_du_registre_ne_regarde_toujours_pas_deleted_at` (garde anti-dérive sur le SQL) |
| une suppression **décidée dans MIN** n'est jamais signalée par le cas 3 (L-11, le registre fait foi) — marque retenue : `updated_at_min IS NULL`, MIN ne signant pas ses suppressions par `source` (L-10) | idem | ✅ TU-CI `test_le_cas_inscription_supprimee_ne_signale_pas_une_suppression_min` (garde anti-dérive) + 🧪 TI-manuel `::test_une_inscription_supprimee_par_min_sous_un_lieu_coop_vivant_n_est_pas_signalee` |
| une suppression propagée des deux côtés (lieu coop supprimé **et** inscription supprimée) est l'état nominal, jamais signalée | idem (`cl.suppression IS NULL`) | 🧪 TI-manuel `::test_une_inscription_supprimee_sous_un_lieu_coop_supprime_n_est_pas_signalee` |
| message Mattermost : comptes, détail des trois cas, listes tronquées à 20 identifiants | idem | ✅ TU-CI `test_message_ok`, `test_message_nok_detaille_les_trois_cas_et_tronque_les_listes`, `test_message_nok_sur_le_seul_troisieme_cas` |
| un NOK fait échouer la tâche Airflow (alerte en plus du message) | `verification-coherence-lieux-coop-dag.py` | 📄 constaté 15/10/2026 — ❌ pas de test du DAG |
| invariant « 0 lieu coop vivant sans inscription » | prod | 🔎 contrôle de santé §4 + verdict quotidien |
| population du cas 3 en production : **0** au 27/10/2026 (0 jamais touchée par MIN, 0 supprimée via MIN) — contrôle préventif, pas de NOK de stock au premier run ; cas 1 et cas 2 également à 0 sur 12 850 lieux Coop vivants | prod | 🔎 mesuré le 27/10/2026 |
| ~~`mediateurs_en_activite` = compte réel côté coop, recopié par le filet~~ | ex-filet | **obsolète** — remplacé par la sous-assertion suivante |
| le nombre de médiateurs d'un lieu coop est calculé à la lecture par `llm.lieu_inclusion` (seule vue restante depuis V208, #2053 ; V185 visait aussi `dataviz.lieux_inclusion_numerique` et `dataviz.structures`) sur `coop.mediateurs_en_activite` (ni supprimée ni terminée ; NULL hors coop) ; la colonne de la table n'est plus maintenue | V185 | 🔎 mesuré sur la base de dev le 15/10/2026 : 1 valeur différente sur 19 853 lignes de la vue dataviz, supprimée depuis (écart non instruit), temps de lecture inchangé (~200 ms) — ❌ TI à créer (cas : période terminée hier → compte décrémenté à la lecture) |

### L-04 « Listes vides : `{}` ≡ NULL des deux côtés des comparateurs »

| Sous-assertion | Module | Preuve |
|---|---|---|
| ~~comparateurs du filet normalisés (`NULLIF(..., '{}')`)~~ | ex-filet | **obsolète** — le filet est supprimé (#2102) ; seule la vue divergences porte encore la règle |
| vue divergences normalisée | V166/V176 | 🔎 contrôle §1 (plus aucune fausse divergence liste) — ❌ TI à créer (cas synthétique `[]` vs NULL → 0 divergence) |

### L-05 « Critères d'affichage carte d'un lieu : `visible = true` + non supprimé — l'identifiant mednum n'est pas un critère, et un `NULL` n'est pas publié » (V192, ADR-003, #2166)

| Sous-assertion | Module | Preuve |
|---|---|---|
| le WHERE d'`api.carto` : **2 conditions**, `visible` ET `deleted_at IS NULL`, toutes origines. L'identifiant mednum a cessé d'être un drapeau de visibilité déguisé | V192 (V167 avant) | 🧪 TI-manuel `tests/carto/cas_cycle_de_vie_lieux.yml` (cas lieu-seul : `min_supprime_mais_visible`, `coop_supprime_present`, `min_cree_sans_reference`, `coop_masque_present`) + `cas_visibilite.yml` via les personnes |
| un lieu supprimé disparaît de la carte, quelle que soit son origine | V167 | 🧪 idem + 🔎 contrôle §6 (suppressions propagées) |
| `id` est l'identifiant du REGISTRE (`main.lieu_inclusion.id`), `id_cartographie_nationale` porte l'identifiant mednum quand il existe | V192 | 🧪 TI `tests/carto/test_reapparition.py`, `tests/carto/test_cycle_de_vie_lieux.py` et `tests/carto/test_visibilite_api_carto.py` relisent tous la vue par l'identifiant du registre |
| un lieu VISIBLE sans identifiant mednum est sur la carte — lieu créé dans MIN (#1495) ou lieu coop neuf, publiables sans attendre l'aller-retour par mednum | V192 | 🧪 spec `cas_cycle_de_vie_lieux.yml` `min_cree_sans_reference` (sur la carte sans aucun identifiant) ; 🧪 spec `cas_visibilite.yml` `cn_lieu_sans_id_carto` |
| effet mesuré : 18 908 → **19 617** lignes, soit **+709**, tous des lieux coop visibles que mednum n'avait jamais référencés ; 0 identifiant vide, 19 617 identifiants distincts | base de dev à jour de V192 | 🔎 mesuré le 27/10/2026 |
| effet réel en **production**, V192 appliquée le 29/10/2026 : 18 595 → **19 306** lignes, soit **+711**, dont 711 sans identifiant mednum ; 0 identifiant vide, 19 306 identifiants distincts | production | 🔎 mesuré le 29/10/2026 |
| ⚠️ changement de contrat pour les consommateurs : `api.carto.id` passe de l'identifiant mednum à l'identifiant du registre. Le site de la carte garde sa copie, sans TTL, invalidée en une dizaine de minutes (L-08) | — | ❌ aucune garde technique — **les consommateurs sont à prévenir**, action humaine |
| le prédicat est `visible_pour_cartographie_nationale = true`, donc un `NULL` **n'est pas publié** : le drapeau est un `BOOLEAN` nullable sans défaut (`V069_20260521__schema_lieu_inclusion.sql:33`) et `NULL = true` vaut `NULL` | V192 (l. 124) | 📄 constaté 30/10/2026 (lecture de la vue) — ❌ **aucun cas de la spec ne modélise le `NULL`** : `cas_cycle_de_vie_lieux.yml` ne connaît que `visible: true\|false` ; TI à créer |
| aucun écrivain connu ne **pose** un `NULL` : le flux national naît allumé (`TRUE` positionnel, étape 3) et n'écrit ensuite que `TRUE`/`FALSE` (étapes 1b, 4) ; MIN écrit toujours un booléen (création, visibilité, suppression). Un `NULL` est un stock hérité, l'état d'un lieu jamais arbitré | `etl/load/carto_integration_lieux.py` ; MIN `PrismaLieuInclusionRepository.ts` | 📄 constaté 30/10/2026 des deux côtés — la double écriture coop n'est pas vérifiable d'ici (🤝) ; volumétrie du stock `NULL` non mesurée |
| **décision produit du 29/10/2026 (PO)** : publier par défaut sauf demande explicite de non-publication, sans basculer le stock non arbitré | — | décision, pas assertion technique : aucune garde, rien à tester |
| le drapeau visible d'un lieu coop = décision de gestion prise au registre (médiateur via la double écriture coop, ou gestionnaire MIN) (#2102) | double écriture coop + MIN | plus aucun traitement dataspace n'y touche (filet supprimé) : 🧪 TI-manuel L-11 (un lieu masqué ou supprimé par MIN n'est ni signalé ni touché) ; côté coop 🤝 — l'ancienne preuve « 🔎 contrôle §3, le filet réaligne `visible` » ne vaut plus |

### L-06 « Le fichier national ne pilote l'état que des lignes externes (ni coop, ni touchées par MIN) et ne rallume jamais un lieu supprimé »

Depuis #2166 / ADR-003, l'extinction **ne vide plus l'identifiant** : elle ne
touche que le drapeau. Elle le vidait parce que baisser le seul drapeau ne
retirait pas le lieu de l'opendata (V145 combinait les deux en `OR`) ; V187 puis
V192 ayant aligné les deux interfaces sur la seule visibilité, le contournement
n'a plus d'objet. Or la réactivation se joint sur cet identifiant : le vider
rendait la réapparition **impossible par construction**, et un record revenu
naissait en doublon.

| Sous-assertion | Module | Preuve |
|---|---|---|
| l'extinction d'une ligne externe ne touche que `visible` ; l'identifiant est conservé | `sql_desactiver_absents` | 🧪 TI `tests/carto/test_reapparition.py::test_un_lieu_externe_eteint_garde_son_identifiant` ; 🧪 spec `cas_cycle_de_vie_lieux.yml` `externe_absent` (`reference: true`) |
| un record qui revient rallume LE MÊME lieu, sans doublon | étape 1b | 🧪 TI `::test_un_record_qui_revient_rallume_son_lieu_sans_creer_de_doublon` (deux runs — ce que la spec yml ne peut pas exprimer, elle n'exécute qu'une intégration par cas) |
| au retour, le lieu reçoit aussi les données du record s'il est plus frais | étape 2 | 🧪 TI `::test_la_reapparition_rend_aussi_les_donnees_du_flux` |
| un lieu coop absent du fichier n'est jamais éteint | `GARDE_LIGNE_EXTERNE` | 🧪 TI `::test_un_lieu_coop_absent_du_fichier_n_est_jamais_eteint` — garde de non-régression, verte avant comme après |
| **dette** : 1 078 lignes externes éteintes ont déjà perdu leur identifiant, **0** l'ont conservé. Le découplage ne vaut que pour l'avenir ; seule `main.lieu_appariement` peut en récupérer une part, et les doublons déjà créés demandent un dédoublonnage | prod / dev | 🔎 mesuré le 27/10/2026 — ❌ non traité, reste à instruire |

Réécrite le 18/09/2026 (SEPT #1950) : le SQL de la tâche `integration_lieux` est
extrait dans `etl/load/carto_integration_lieux.py` et **exécuté tel quel** par
la spécification `tests/carto/cas_cycle_de_vie_lieux.yml` (**16 cas** au
30/10/2026, 14 à la rédaction : lieu géré par personne / par MIN / par la Coop ×
flux présent, absent, plus ou moins frais ; les cas `min_cree_sans_reference`,
`min_supprime_mais_visible` et `coop_non_reference_present` sont venus avec
V192). On teste le fonctionnement, pas la forme du SQL.

| Sous-assertion | Module | Preuve |
|---|---|---|
| déréférencement nocturne restreint aux lignes externes (`GARDE_LIGNE_EXTERNE`) | `etl/load/carto_integration_lieux.py` | 🧪 TI-manuel `cas_cycle_de_vie_lieux.yml` (`min_absent`, `coop_absent`, `min_cree_sans_reference` vs `externe_absent`) |
| réactivation restreinte de même, jamais sur un lieu supprimé | idem | 🧪 idem (`min_masque_present`, `min_supprime_present`, `coop_masque_present` vs `externe_masque_present`) |
| les données suivent la fraîcheur, pas l'outil : une ligne MIN reçoit encore le flux plus frais, une ligne coop jamais | idem | 🧪 idem (`min_masque_present` → nom du flux ; `min_present_moins_frais` → nom initial ; `coop_*` → nom initial) |
| le DAG exécute bien ce module | `carto-dag-import.py` | 📄 (18/09/2026, `sql_integration_lieux("{{ run_id }}")`) — le job CI `test-dag` charge le DAG ; ❌ pas d'assertion DAG ↔ module |

### L-07 « Opendata : la visibilité seule décide, l'identifiant mednum n'est pas un critère (V187) »

| Sous-assertion | Module | Preuve |
|---|---|---|
| le filtre est `visible_pour_cartographie_nationale` **ET** `deleted_at IS NULL` — l'identifiant n'y entre plus | V187 (l. 86 et 130) | 📄 + 🔎 comptage en transaction annulée le 26/10/2026 : 19 707 → **19 617** |
| le prédicat est le booléen nu, donc un `NULL` **n'est pas publié** — même population que la carte, qui écrit `= true` (L-05) | V187 | 📄 constaté 30/10/2026 — ❌ aucun test sur le `NULL` (A-03 serait le bon porteur) |
| un lieu masqué n'est pas publié | V187 | 🔎 **0** ligne publiée avec `visible IS NOT TRUE` (90 avant la migration) |
| un lieu visible sans identifiant mednum **est** publié, avec un identifiant valide | V187 | 🔎 **709** lignes sans `id_cartographie_nationale`, **0** `id` vide (709 `id` vides avant) |
| `id` est l'identifiant du registre, l'identifiant mednum reste publié à côté | V187 | 🔎 **18 908** lignes portent `id_cartographie_nationale` — rétrocompatibilité d'ADR-003 point 4 |
| les deux vues portent la même population | V187 | 🔎 `lieux_geojson` : **19 617** features (base de dev, 27/10/2026 ; non revérifié en production) |
| les 709 sont tous des lieux coop, aucun lieu externe disparu | — | 🔎 ventilation du 26/10 : 616 jamais nourris par carto, 93 l'ayant perdu, **0** externe, **0** MIN — un lieu externe disparu est bien à `visible = false`, la désactivation posant le drapeau et vidant l'identifiant dans le même UPDATE |
| le rollback rétablit l'état antérieur | U187 | 🔎 retour à 19 707 après `U187` dans la même transaction |

### L-13 « La garde volumétrique protège la population que le fichier décrit (V#2167) »

| Sous-assertion | Module | Preuve |
|---|---|---|
| la référence ne compte que les lignes **externes** | `SQL_NB_REFERENCE` | ✅ `tests/carto/test_garde_volumetrique.py` — un lieu coop, un lieu touché par MIN et un lieu non référencé ne comptent pas ; un lieu externe référencé compte |
| la garde et la désactivation des absents parlent de la **même** population | `GARDE_LIGNE_EXTERNE` | ✅ garde anti-dérive : le test vérifie que la condition est littéralement réutilisée dans `SQL_NB_REFERENCE` |
| sans ce rebasage, un fichier hors Coop sain serait refusé | — | 🔎 mesuré le 26/10/2026 : 12 790 / 19 014 = **0,673** < 0,8 ; rebasée, 12 790 / 10 952 = **1,168** |
| rebaser **sans** basculer le fichier affaiblirait la garde | — | 🔎 un fichier complet tronqué de moitié donnerait 9 383 / 10 952 = **0,857** (passe) contre 0,49 aujourd'hui (bloqué) — d'où la livraison conjointe |
| un lieu coop masqué et absent du fichier garde son état et son identifiant | `GARDE_LIGNE_EXTERNE` | ✅ cas `coop_masque_absent` de `cas_cycle_de_vie_lieux.yml` |

### L-08 « Délai carte : une dizaine de minutes — la copie du front n'a pas de TTL, elle est invalidée dès qu'un lieu bouge » (réécrite le 30/10/2026, #2027 / #2208)

Remplace « Délai carte ~5 h (cache du front, hard refresh par carto-dag) ».
L'ancienne rédaction décrivait l'état antérieur à **#2027** : la copie du site
de la carte n'était invalidée que par les resets déclenchés par les imports
quotidiens, d'où un délai de plusieurs heures. Le DAG planifié
`carto-cache-reset-lieux-modifies` est sur `main` ; il détecte les éditions MIN
et coop et déclenche l'invalidation. ⚠️ Le ticket **#2027 est encore ouvert**
côté GitHub au 30/10/2026 alors que le code est livré — à clore par son auteur.

| Sous-assertion | Module | Preuve |
|---|---|---|
| un tick toutes les 10 min, production uniquement, `max_active_runs=1` | `carto-cache-reset-lieux-modifies-dag.py` (`schedule="*/10 * * * *"`, `check_prod_for_carto_cache_reset`) | 📄 constaté 30/10/2026 — le job CI `test-dag` charge le DAG ; ❌ pas d'assertion sur le planning |
| le déclencheur est une édition MIN **ou** coop : `updated_at_min > watermark OR updated_at_coop > watermark` (les masquages et suppressions MIN posent `updated_at_min`, donc ils sont couverts) | `etl/core/carto_cache.py` (`SQL_LIEU_MODIFIE_DEPUIS`) | 📄 constaté 30/10/2026 — ❌ la requête n'est pas exécutée en test (validée par `EXPLAIN ANALYZE` sur dev) |
| watermark = instant du dernier reset **réussi**, partagé entre tous les déclencheurs (Variable Airflow `CARTO_CACHE_RESET_DERNIER_SUCCES`, posée avant le POST pour ne jamais rater une écriture postérieure) | `carto-cache-reset-dag.py`, `etl/core/carto_cache.py` | ✅ TU-CI `tests-unitaires/carto/test_core_carto_cache.py` (aller-retour UTC, fuseau de Paris, instant naïf refusé) |
| watermark absent ou illisible → reset inconditionnel (ne rate aucune édition) | `lire_watermark` + `detecter_lieux_modifies` | ✅ TU-CI `test_watermark_absent_illisible_ou_sans_fuseau` ; branchement du cas `None` : 📄 |
| pas deux resets à moins de `INTERVALLE_MINIMUM` (5 min) ; l'édition est rattrapée au tick suivant | `trop_tot_pour_reset` | ✅ TU-CI `test_trop_tot_juste_apres_un_reset`, `test_plus_trop_tot_au_tick_suivant`, `test_trop_tot_compare_en_utc_quel_que_soit_le_fuseau_de_maintenant` |
| pas de déclenchement si un run `carto-cache-reset` est déjà en file ou en cours | `detecter_lieux_modifies` (`get_dr_count`) | 📄 constaté 30/10/2026 — ❌ pas de test (dépend du métastore Airflow) |
| la copie du front **n'a pas de TTL** : sans reset elle ne se rafraîchit pas | site de la carte | 📄 affirmé par l'en-tête de V192 (l. 41-44) et par le CHANGELOG de #2027 — **non prouvable de notre côté**, système externe |
| borne haute réelle : 10 min de période + jusqu'à un tick de report quand un reset vient d'avoir lieu | — | 📄 raisonnement sur les constantes (période 10 min > `INTERVALLE_MINIMUM` 5 min, choisi pour qu'une édition continue donne un reset par tick) — ❌ non mesuré en production |

### L-09 « Fraîcheur mednum : pas d'expiration globale, mergeOldLieux 6 mois »

| Sous-assertion | Module | Preuve |
|---|---|---|
| comportement de la mednum (fichier national) | système externe (mednum-cli) | 📄 exploration par agent (sept. 2026), docstring `carto-dag-import.py` — invérifiable en continu |

---

### L-10 « MIN écrit les lieux (données + état) au registre seul ; lieux coop en lecture seule dans MIN jusqu'à #2101 »

| Sous-assertion | Module | Preuve |
|---|---|---|
| `edited_by='min'`, `updated_at_min` à chaque écriture, jamais `updated_at` (généré) | MIN `PrismaLieuInclusionRepository.ts` | 🤝 MIN — test base réelle `PrismaLieuInclusionRepository.test.ts` (PR MIN #1953, CI GitHub bloquante) |
| `source='Mon Inclusion Numérique'` sur les écritures de données seulement (jamais suppression ni visibilité) | MIN | 🤝 MIN — idem (3 cas : donnée signée, visibilité et suppression sans `source`) |
| **une suppression dans MIN force `visible_pour_cartographie_nationale = false`** en même temps qu'elle pose `deleted_at` : un lieu supprimé n'est plus publié sans dépendre du seul filtre `deleted_at` des interfaces | MIN `PrismaLieuInclusionRepository.ts:90-101` | 🤝 MIN — `PrismaLieuInclusionRepository.test.ts` (« une suppression ne touche pas à la source et masque le lieu », base réelle, CI GitHub bloquante) ; 📄 relu le 30/10/2026 |
| **sans identifiant BAN, un lieu créé dans MIN n'est pas publiable**, quel que soit le choix saisi au formulaire (géocodage échoué → repli sur les composants SIRENE sans géométrie, visibilité forcée à `false`, utilisateur informé). Règle reprise de la Coop d'après le commentaire du code | MIN `CreerUnLieuInclusion.ts:45-47` et `:58` | 🤝 MIN — `CreerUnLieuInclusion.test.ts` (« force la visibilité à false et le signale »), `creerUnLieuInclusionAction.test.ts` ; 📄 relu le 30/10/2026 |
| ⚠️ cette règle BAN n'est posée qu'**à la création** : `ModifierLieuInclusionInformationsGenerales` ne touche pas la visibilité et `ModifierLieuInclusionVisibiliteCartographie` ne vérifie pas l'adresse — un lieu sans adresse géocodée peut donc être rendu visible ensuite | MIN | 📄 constaté 30/10/2026 — ❌ aucun test ne couvre ce chemin ; écart remonté, aucune décision prise |
| lieux coop refusés côté serveur (8 actions via `verifierDroitsLieu`) et masqués côté UI, message vers la Coop | MIN | 🤝 MIN — `verifierDroitsLieu.test.ts`, tests d'actions, `LieuInclusionDetails.test.tsx`, `ListeLieuxInclusion.test.tsx` (PR #1953). **Règle levée côté dataspace le 15/10/2026 (#2102)** ; la levée côté MIN (#2101) devra remplacer ces tests |
| une écriture MIN (`updated_at_min`) sort la ligne du cycle de vie carto | dataspace | 🧪 L-06 |
| droits de modification par rôle : administrateur, gestionnaire région, gestionnaire département, structure co-porteuse (pas simple membre), gestionnaire structure | MIN `LieuInclusion.ts`, `verifierDroitsLieu.ts` | 🤝 MIN — `LieuInclusion.test.ts`, `verifierDroitsLieu.test.ts` (PR #2088, #2093) |
| la page d'un lieu calcule les droits comme les actions (`departementsCoportesParLeDemandeur`) | MIN `lieu/[id]/page.tsx` | 📄 constaté 12/10/2026 — fonction partagée testée, page non testée |
| flag bêta-testeur limité aux informations générales, à la suppression et à la visibilité | MIN actions `modifierLieuInclusion*` | 📄 constaté 12/10/2026 (`reserveAuxBetaTesteurs` par action) |
| « lieu de ma structure » : une seule définition pour le listing et la modification (tous les employeurs, lieux coop quittés compris, rien pour un autre contrat) | MIN `lieuxDansScope.ts`, `PrismaLieuxDeLaStructureLoader.ts` | 🤝 MIN — `lieuxDansScope.test.ts` (PR #2093) |
| listing des lieux d'un co-porteur = départements co-portés ∪ lieux de sa structure ; simple membre = lieux de sa structure | MIN `ResoudreContexte.ts` (`scopeLieux`), `lieuxDansScope.ts` | 🤝 MIN — `ResoudreContexte.test.ts`, `lieuxDansScope.test.ts` (PR #2093) |

### L-11 « Une correction MIN sur un lieu coop tient ; le registre fait foi » (15/10/2026, #2102)

Avant la suppression du filet, la preuve était « la correction survit au
filet » (TI supprimé avec lui). Le filet n'existant plus, il reste à prouver
que le seul traitement dataspace restant ne la touche pas et ne la prend pas
pour une anomalie.

| Sous-assertion | Module | Preuve |
|---|---|---|
| l'inscription d'un lieu coop vivant signée MIN (`edited_by='min'`, `updated_at_min`, `source`), ou supprimée par MIN (`deleted_at`), n'est ni signalée par la vérification ni modifiée | `etl/coherence_lieux_coop.py` sur base | 🧪 TI-manuel `tests/coop/test_coherence_lieux_coop.py::test_un_lieu_coop_corrige_ou_supprime_par_min_n_est_ni_signale_ni_touche` |
| depuis le troisième cas (27/10/2026, L-03), cette garantie repose sur `updated_at_min IS NULL` : c'est la **seule** marque d'une suppression MIN, celle-ci n'étant pas signée par `source` (L-10). Une suppression MIN qui n'aurait pas posé `updated_at_min` serait signalée à tort | idem (`SQL_INSCRIPTIONS_SUPPRIMEES`) | ✅ TU-CI `test_le_cas_inscription_supprimee_ne_signale_pas_une_suppression_min` (garde anti-dérive) ; côté MIN 🤝 — `updated_at_min` sur les suppressions reste une preuve attendue de #2101 |
| plus aucun batch dataspace n'écrit les lignes coop du registre | DAGs | 📄 constaté 15/10/2026 (DAG `coop-import` et filet supprimés) + T-05 |
| MIN n'écrit jamais `coop.*` ni `updated_at_coop` en modifiant un lieu coop | MIN (chantier #2101) | ❌ côté MIN — preuve attendue avec #2101 (MIN n'a que SELECT sur `coop.*` : 📄 grants) |
| l'application coop lit le registre et prévient le médiateur de l'écart (modale d'écart) | app coop | 🤝 confirmation de l'équipe Coop du 15/10/2026 — aucune preuve chez nous |
| une mise à jour du lieu par un médiateur peut relever une suppression MIN (jugé légitime) | app coop | 🤝 idem — comportement coop, non testé chez nous |
| `main.lieu_divergences_coop` = indicateur d'écarts légitimes, plus une anomalie à 24 h | V161/V166/V176/V184 + doc | 📄 règle documentaire (doc technique § 2.2) et `COMMENT ON VIEW` (V184) |

### L-12 « La mémoire d'appariement est consultée à l'ingestion : un record apparié ne crée pas de doublon » (23/10/2026, #1855)

`main.lieu_appariement` (V152) existait depuis le 19/08/2026 sans qu'aucun
traitement ne la lise. La règle est désormais portée par `integration_lieux`
(étapes 0c et 1c).

| Sous-assertion | Module | Preuve |
|---|---|---|
| un record dont un segment est apparié (`auto` ou `valide`) ne crée jamais de lieu neuf | `etl/load/carto_integration_lieux.py` étape 3 | 🧪 TI `tests/carto/test_appariement_ingestion.py::test_segment_apparie_sur_lieu_deja_reference_masque_le_record`, `::test_composite_defait_ne_cree_pas_de_doublon` |
| le lieu apparié reçoit l'identifiant du record s'il n'en porte pas déjà un, et garde le sien sinon | idem, étapes 0c et 1c | 🧪 TI `::test_segment_apparie_rattache_le_lieu_sans_id`, `::test_paire_appariee_eteint_la_fiche_externe_sans_prendre_l_id_du_lieu` |
| une fiche externe qui porte l'identifiant le rend au lieu apparié, puis s'éteint | idem, étape 0c + désactivation des absents | 🧪 TI `::test_paire_appariee_transfere_l_identite_et_eteint_la_fiche_externe` |
| une fiche reprise par un gestionnaire (MIN, coop) rend l'identifiant mais n'est pas éteinte (§ 1.3) | `GARDE_LIGNE_EXTERNE` | 🧪 TI `::test_transfert_ne_touche_pas_une_fiche_geree_dans_min` |
| `a_valider` et `rejete` ne rattachent rien — une décision humaine négative n'est jamais contournée | idem, jointure `statut IN ('auto','valide')` | 🧪 TI `::test_appariement_rejete_ne_rattache_rien`, `::test_appariement_a_valider_ne_rattache_rien` |
| deux passages du flux laissent le même état (idempotence) | idem | 🧪 TI `::test_rattachement_idempotent` |
| effet mesuré sur la base de dev avec le fichier hors coop : 1 818 → 64 lieux créés, 1 754 doublons évités ; 269 identités transférées dont 266 doubles affichages | base dev, transaction annulée | 🔎 mesuré le 23/10/2026 (rejeu de `sql_integration_lieux` sur le fichier national hors coop) |
| volumes remontés dans le bilan du DAG `lieu-appariement` (paires appliquées / lieu portant une autre identité) | `lieu-appariement-dag.py` `_bilan_appariement` | 📄 journal du DAG — ❌ pas de test du DAG |
| un record dont deux segments désignent deux lieux différents : la mémoire externe passe après une décision ou une preuve coop, puis un seul lieu est retenu, toujours le même (`ORDER BY lieu_id`) | idem, jointure latérale | 🧪 TI `tests/carto/test_segments_externes.py::test_decision_coop_prime_sur_la_memoire_externe` |
| chaque fiche non coop retient les segments de son identifiant (méthode `segment_externe`, V195, #2218), fiche éteinte ou supprimée comprise | `SQL_MEMORISER_SEGMENTS_EXTERNES`, tâche `memoriser_segments_externes` de `lieu-appariement-dag.py` | 🧪 TI `tests/carto/test_segments_externes.py::test_premiere_nuit_sans_changement_ne_touche_a_rien` |
| une fiche non coop dont l'identifiant a quitté le flux adopte l'identifiant recomposé : sans cela, le masque de l'étape 3 la laisserait s'éteindre comme absente ; une fiche éteinte se rallume, et un identifiant encore au flux n'est pas remplacé | `etl/load/carto_integration_lieux.py` étape 1d | 🧪 TI `::test_recomposition_externe_sans_doublon_et_fiche_publiee`, `::test_record_revenu_sous_un_nouvel_identifiant_rallume_sa_fiche`, `::test_identifiant_encore_au_flux_nest_pas_remplace` |
| un segment porté par plusieurs fiches, ou déjà rattaché à un autre lieu, n'entre pas en mémoire : l'étape 0c en ferait une fusion que personne n'a décidée | `SQL_MEMORISER_SEGMENTS_EXTERNES` | 🧪 TI `::test_segment_partage_par_deux_fiches_nest_pas_memorise`, `::test_segment_deja_rattache_a_un_lieu_coop_nest_pas_memorise` |
| une défusion amont est masquée comme une recomposition : deux records séparés issus d'une même fiche n'en font qu'une, le second n'est pas publié | idem, masque de l'étape 3 | ⚠️ comportement assumé, surveillé par le bilan du DAG — ❌ pas de TI |

### L-14 « Un lieu supprimé n'est jamais recréé par le flux national » (27/10/2026, #2174)

Supprimer un lieu dans un outil de gestion — **la Coop ou MIN** — est une
décision humaine. Trois voies rapprochent un record d'un lieu connu ; `carto_id`
et `coop_id` bloquaient déjà la recréation, la mémoire d'appariement non — et la
tombale reposait sur l'identifiant composite, que la déduplication amont
recompose (#1855). **Trois lieux supprimés le 25/09/2026 ont été recréés par le
run du 26/09** (7491 → 229901, 2011 → 229904, 9276 → 229919), découverts en
contrôlant la bascule #2167 en production.

⚠️ **Correction du 27/10/2026** : la première rédaction de cette assertion
attribuait ces suppressions à MIN. C'est **la Coop** qui les a faites. Preuve :
`deleted_at` au registre égale `coop.lieu_inclusion.suppression` à la
milliseconde (16:31:38.540, 16:40:34.238, 16:41:32.941) — signature de la double
écriture en une seule transaction — et `updated_at_min` est nul sur les trois.
Conséquence sur la lecture de la règle : c'est la clause **coop** de
`GARDE_LIGNE_EXTERNE` qui protégeait leur identifiant de l'extinction, non
`updated_at_min`.

| Sous-assertion | Module | Preuve |
|---|---|---|
| un record dont un segment (`auto` ou `valide`) désigne un lieu supprimé ne crée jamais de lieu, même si son identifiant composite s'est recomposé | `etl/load/carto_integration_lieux.py` jointure `tombe` + masque étape 3 | 🧪 TI `tests/carto/test_pierre_tombale.py::test_record_apparie_a_un_lieu_supprime_ne_cree_pas_de_lieu` |
| la règle vaut pour une suppression **Coop** (`structure_coop_id` posé, `updated_at_min` nul, les deux côtés supprimés dans la même transaction) — c'est la forme exacte de l'incident du 26/09 | idem ; le masque ne regarde que `deleted_at` et le segment, donc il couvre les deux formes | 🧪 TI `::test_le_cas_de_production_un_lieu_coop_supprime_par_la_coop_ne_renait_pas` — ajouté le 27/10/2026, les sept premiers cas ne modélisaient qu'une suppression MIN et la forme réellement survenue n'était gardée par rien |
| un record porté par un lieu supprimé ne crée pas de lieu (voie `carto_id`, comportement délibéré documenté à l'étape 1c) | idem, `m.id_by_carto IS NULL` | 🧪 TI `::test_record_porte_par_un_lieu_supprime_ne_cree_pas_de_lieu` |
| `rejete` et `a_valider` n'enterrent rien — la tombale exige une certitude, et c'est l'échappatoire si un segment est réattribué en amont | idem, `statut IN ('auto','valide')` | 🧪 TI `::test_appariement_rejete_sur_lieu_supprime_laisse_naitre_le_record`, `::test_appariement_a_valider_sur_lieu_supprime_laisse_naitre_le_record` |
| une paire `valide` ou `auto` vers un lieu supprimé retire la fiche externe qui porte le record : elle perd son identifiant, l'étape 4 l'éteint (#2233) ; un segment composite suffit | idem, étape 0d | 🧪 TI `::test_paire_validee_vers_un_lieu_supprime_retire_la_fiche_externe`, `::test_paire_validee_vers_un_lieu_supprime_par_segment_d_un_id_composite` |
| `a_valider` et `rejete` vers un lieu supprimé laissent la fiche publiée ; une fiche reprise dans MIN ou la Coop n'est pas touchée ; un lieu vivant apparié au même record l'emporte | idem, `apparie_a_un_lieu_supprime` + `id_by_appariement IS NULL` + `GARDE_LIGNE_EXTERNE` | 🧪 TI `::test_paire_non_certaine_vers_un_lieu_supprime_laisse_la_fiche`, `::test_paire_validee_vers_un_lieu_supprime_ne_touche_pas_une_fiche_geree`, `::test_un_lieu_vivant_apparie_l_emporte_sur_le_lieu_supprime` |
| un lieu supprimé est gelé : le flux ne réécrit plus ses données | idem, étape 2 `l.deleted_at IS NULL` | 🧪 TI `::test_lieu_supprime_ne_recoit_pas_les_donnees_du_flux` ; 🧪 spec `cas_cycle_de_vie_lieux.yml` `min_supprime_present`, `min_supprime_mais_visible` |
| la désactivation des absents ne déréférence pas un lieu supprimé — lui retirer son identifiant détruirait la clef de sa tombale | idem, étape 4 `l.deleted_at IS NULL` | 🧪 TI `::test_lieu_externe_supprime_garde_son_identifiant_quand_le_record_disparait` ; 🧪 spec `externe_supprime_absent` |
| un lieu supprimé présent au fichier n'est pas rallumé | `SQL_REACTIVER_PRESENTS` | 🧪 TI `::test_lieu_supprime_present_au_flux_n_est_pas_rallume` |
| les étapes 0b/0c retirent l'identifiant au porteur **même supprimé** : la contrainte UNIQUE n'étant pas déférable, il faut libérer la clef avant de la poser — c'est pourquoi la tombale s'adosse au segment | idem, étapes 0b et 0c | 📄 commentaire dans le code — ❌ TI à créer (le segment couvre les cas observés) |
| une fiche non coop supprimée qui porte encore son identifiant est enterrée par la mémoire des segments externes (#2218) | `SQL_MEMORISER_SEGMENTS_EXTERNES` + jointure `tombe` | 🧪 TI `tests/carto/test_segments_externes.py::test_fiche_externe_supprimee_ne_renait_pas_apres_recomposition` |
| une suppression ne pose pas de ligne d'appariement : un lieu supprimé sans identifiant ni mémoire de segment reste recréable | ❌ non implémenté | ❌ dette ouverte, réduite par #2218 aux lieux qui n'ont plus d'identifiant au registre |
| dette mesurée au 27/10/2026 : 16 lieux supprimés portant un `structure_cartographie_nationale_id`, 106 un `structure_coop_id` | prod | 🔎 mesuré le 27/10/2026 |

### L-15 « Un identifiant mednum ne porte plus de segment Coop » (29-30/10/2026, #2180)

Mednum ne publiant plus les lieux de la Coop depuis #2167, les identifiants
`Coop-numérique_<uuid>__Externe_Y` du registre ne correspondaient plus à aucun
record : la voie `carto_id` était morte pour eux et seule la mémoire
d'appariement (L-12) les rattachait. V193 normalise ce qui peut l'être, **V194
vide le reste** — les identifiants faits uniquement de segments Coop, qui
désignent des lieux que mednum ne publie pas du tout.

⚠️ **Revue du 30/10/2026 (#2208)** : la rédaction initiale de cette assertion
datait d'avant le déploiement de V192. Deux de ses réserves ne tiennent plus —
le lot 2 n'est plus bloqué techniquement, et la dépendance d'ordre de
déploiement est acquise par la numérotation. Les sous-assertions ci-dessous sont
corrigées en conséquence. **Le lot 2 a été fait le même jour par V194**, l'ordre
d'instruction de #2180 ayant été resserré.

| Sous-assertion | Module | Preuve |
|---|---|---|
| aucun identifiant composite normalisable ne porte plus de segment Coop | V193 | 🧪 TI `tests/carto/test_normalisation_segments_coop.py::test_plus_aucun_composite_dont_la_cible_est_libre` |
| aucune fiche supprimée ne retient la clef nue d'un lieu vivant — libérée avant d'être posée, la contrainte UNIQUE n'étant pas déférable | V193 étape 1 | 🧪 TI `::test_aucun_lieu_supprime_ne_retient_la_cible_d_un_autre` |
| la normalisation n'écrit jamais la chaîne vide | V193 | 🧪 TI `::test_aucun_identifiant_vide` |
| **aucun** identifiant ne porte plus de segment Coop, lot 1 et lot 2 réunis, supprimés compris | V193 + V194 | 🧪 TI `tests/carto/test_vidage_identifiants_purement_coop.py::test_plus_aucun_identifiant_ne_porte_de_segment_coop` |
| le vidage est intégralement tracé, et aucun lieu tracé ne porte plus d'identifiant — vider **détruit** la valeur, la trace est la seule source du retour arrière | V194, `audit.vidage_id_purement_coop` | 🧪 TI `::test_tout_vidage_est_trace_et_rien_n_a_survecu` |
| seuls des identifiants **entièrement** Coop ont été vidés : un identifiant portant un segment externe est une correspondance vivante, le vider couperait la voie `carto_id` | V194, périmètre `= ''` | 🧪 TI `::test_la_trace_ne_contient_que_des_identifiants_entierement_coop` |
| aucun identifiant vidé n'était encore émis par le fichier national — sinon le record deviendrait non rapprochable et l'étape 3 créerait un doublon | V194, garde 1 `RAISE EXCEPTION` | 🧪 TI `::test_aucun_identifiant_vide_n_etait_present_au_fichier_national` ; 🔎 0 cas sur le run du 27/10 |
| un lieu vidé reste rattaché à la Coop : sans cela il n'aurait plus **aucune** clef d'identité, ni mednum ni Coop | V194, garde 2 `RAISE EXCEPTION` | 🧪 TI `::test_les_lieux_vides_restent_rattaches_a_la_coop` ; 🔎 6 239/6 239 en dev le 30/10 |
| le retour arrière du vidage est exact | `audit.vidage_id_purement_coop` + U194 | 🔎 vérifié sur dev le 30/10/2026 : 6 239 identifiants restaurés, 0 valeur divergente, les tests repassent au rouge |
| le vidage est idempotent : un second passage ne touche rien | V194 | 🔎 vérifié sur dev le 30/10/2026 (3ᵉ passage : « 0 identifiants vidés ») |
| le coût résiduel du lot 2 est **assumé** : les liens hérités `/…/lieux/Coop-numérique_<uuid>` de ces ~6 242 lieux cessent de résoudre, la PR carto #228 les faisant vivre par l'identifiant que V194 efface. Perte de compatibilité ascendante, pas rupture de l'adresse officielle — `api.carto.id` vaut `li.id::text` depuis V192 et ne bouge pas ; les pages lieux ne sont pas au sitemap | V192 (`id`), PR carto #228, `audit.vidage_id_purement_coop` | 📄 arbitré le 30/10/2026 (#2180) — la trace garde la correspondance si l'on veut un jour servir ces alias |
| un porteur dont la clef nue est tenue par un lieu **vivant** est laissé en place : ce couple est un doublon à arbitrer, pas une décision de migration | V193 étape 2, `NOT EXISTS` | 📄 0 cas en prod le 27/10 et en dev le 29/10 — ❌ TI à créer |
| deux porteurs qui se normaliseraient sur la même clef arrêtent la migration (fail-fast) | V193, `RAISE EXCEPTION` | 📄 0 cas mesuré — ❌ TI à créer |
| le retour arrière est exact | `audit.normalisation_id_segment_coop` + U193 | 🔎 vérifié sur dev le 29/10/2026 : U193 restaure 1 750 composites et rend les 3 clefs, les tests repassent au rouge |
| l'opération est idempotente : un second passage ne touche rien | V193 | 🔎 vérifié sur dev le 29/10/2026 |
| ⚠️ dépendance de déploiement, désormais **acquise** : V193 devait partir après V192, sans quoi elle changeait l'URL canonique de ~1 747 fiches sans alias possible. La numérotation suffit à la garantir — la CI appelle `flyway migrate` sans `-outOfOrder`, donc V192 précède V193 par construction, et les deux sont sur `main` | V192 puis V193 (`database/migrations/`), `.gitlab-ci.yml` | 📄 constaté 30/10/2026 (#2208) — le cas « V193 avant V192 » n'est plus atteignable |
| ce qui reste vrai du même point : `api.carto.id` étant devenu l'identifiant du registre, l'URL canonique ne bouge pas, mais les URL héritées de ces 1 747 lieux perdent leur alias — V193 efface les composites que la PR carto #228 indexe. `audit.normalisation_id_segment_coop` conserve la correspondance | `api.carto` (V192) + PR carto #228 | 📄 constaté 30/10/2026 — ❌ aucune garde de notre côté, le front n'est pas à nous |

---

### L-17 « Label de lieu « Conseillers numériques » : dérivé à la publication, dès qu'un conseiller en poste est affiché (V197) »

| Sous-assertion | Module | Preuve |
|---|---|---|
| un lieu publié porte le label s'il affiche au moins un médiateur `expose` ET `est_cn` | V197, `api.carto` | 🧪 `cn_emploi_idposte` (`label_lieu_cn: true`) — 2026-11-03, `test_visibilite_api_carto.py`, V197 appliquée sur la base dev : 36 passed / 2 skipped / 1 xfailed |
| un ex-CN affiché ne labellise pas le lieu ; un CN en poste masqué non plus | V197 | 🧪 `cn_emploi_coop`, `cn_en_poste_masque_lieu_non_labellise` (`label_lieu_cn: false`) |
| le label s'ajoute aux dispositifs déclarés, aucun n'est retiré | V197 | 🔎 mesuré sur dev le 03/11/2026 (transaction annulée) : 0 dispositif perdu, 0 autre colonne modifiée, 0 → 5 095 lieux labellisés |
| l'open data publie le même label que la carte | V197, `opendata.lieux_mednum`, `opendata.lieux_geojson` | 🔎 mesuré sur dev le 03/11/2026 : 5 095 de part et d'autre — ❌ pas de test automatisé |
| une seule définition : carte et open data lisent `main.lieu_dispositifs.dispositifs_publics`, `est_cn` et `min.personne_enrichie` lisent `main.conseiller_numerique_en_poste` (V198, DS-ADR-004) | V198 | 🔎 mesuré sur dev le 03/11/2026 (transaction annulée) : 0 écart sur `personne_visibilite_carto`, `min.personne_enrichie`, `api.carto`, `opendata.lieux_mednum`, `opendata.lieux_geojson` ; spec carto rejouée V198 appliquée |
| version interne (MIN) : label si un conseiller en poste exerce sur le lieu, masqué ou non | V198, `dispositifs_internes` | 🔎 mesuré : 5 402 lieux publiés — ❌ pas de test ; MIN ne la lit qu'après sa PR de bascule 🤝 |
| le registre ne porte jamais la valeur dérivée | DS-ADR-004 | 📄 décision |

## P — Les personnes

### P-01 « Un identifiant unique par source, clés du rapprochement »

| Sous-assertion | Module | Preuve |
|---|---|---|
| contraintes UNIQUE sur les 4 identifiants | V004 | 📄 catalogue — ❌ TI trivial à créer (double insert → erreur) |
| AC apparie par `aidant_connect_id`, id-poste par `cn_pg_id` | DAGs | 📄 — TU partiels : `tests-unitaires/ac/`, `tests-unitaires/idposte/` couvrent le *transform*, pas l'upsert |
| la coop rattache par email (3 chemins) | coop `ensurePersonneMain.ts` | 🤝 — aucune preuve chez nous |

### P-02 « Visibilité carte d'une personne : expose = lieu_actif ∧ compte_coop_actif ∧ visible_coop ∧ emploi_autorise ∧ ¬rupture_sans_choix ; adresse publiée = COALESCE(coop.users.email, mail_pro) »

**C'est l'assertion la mieux prouvée du système** : spécification exécutable
`tests/carto/cas_visibilite.yml` (35 cas) + `tests/carto/test_visibilite_api_carto.py`
(insertion en transaction, interrogation d'`api.carto`, rollback).
Dernière exécution : 2026-09-22, 37 passed / 2 skipped / 2 xfailed (tout `tests/carto/`).
Cas V186 : 2026-10-21, `test_visibilite_api_carto.py` seul, 33 passed / 2 skipped /
1 xfailed — base dev **avant** la colonne coop, ajoutée avec V186 dans la
transaction de chaque test puis annulée ; chacune des quatre bornes de la règle
(jour même, rupture du jour, heure de Paris, `date_debut`) vérifiée par mutation.

| Sous-assertion | Cas de la spec | Statut |
|---|---|---|
| CN en poste (coop ou idposte) → visible | `cn_emploi_coop`, `cn_emploi_idposte` | 🧪 TI-manuel |
| libellé « Conseiller Numerique » = affectation idposte active (`est_cn`, V196) ; ex-CN → « Médiateur numérique » ou « Aidant Connect » seul | `cn_emploi_idposte`, `cn_emploi_idposte_et_coop`, `cn_idposte_et_ac`, `cn_emploi_coop`, `cn_et_ac`, `cn_rupture_choix_apres` | 🧪 — 2026-11-03, `test_visibilite_api_carto.py` seul, V196 appliquée sur la base dev : 35 passed / 2 skipped / 1 xfailed |
| CN ou ex-CN (`a_ete_cn`) sans emploi actif → exclu (`cn_sans_emploi_actif`) | `cn_sans_emploi_actif` | 🧪 |
| lieu terminé / supprimé → exclu | `cn_lieu_termine`, `cn_lieu_supprime`, `mediateur_lieu_supprime` | 🧪 |
| masqué (is_visible=false) → exclu | `cn_masque`, `mediateur_masque` | 🧪 |
| **recherche par nom** (`api.get_carto_mediateur`) = même règle, choix Coop lu en direct et copie figée `main.personne.is_visible` ignorée (V206, GitLab #240) ; seul écart : lieu sans identifiant cartographie non renvoyé | tous les cas, rejoués par `test_recherche_par_nom` avec la copie figée posée à l'inverse du choix Coop | 🧪 — 2026-12-14, `test_visibilite_api_carto.py` seul, V206 appliquée sur la base dev : 73 passed / 4 skipped / 2 xfailed ; avant V206, 22 cas de recherche en échec |
| compte coop supprimé → exclu | `cn_compte_supprime` | 🧪 |
| lieu masqué carto → personne invisible | `cn_lieu_masque_carto` | 🧪 |
| lieu **sans identifiant mednum** → la personne reste **visible** depuis V192 (ADR-003) ; l'ancienne rédaction de cette ligne, qui l'excluait, était périmée | `cn_lieu_sans_id_carto` (`attendu: true`) | 🧪 — corrigé le 30/10/2026 après relecture de la spec |
| aidant AC admis d'office ; AC inactif → médiateur simple | `ac_actif`, `ac_inactif_devient_mediateur` | 🧪 |
| **sans compte Coop → jamais visible** (P-07 du doc) | `ac_sans_compte_coop` | 🧪 |
| médiateur déclaratif admis sans contrôle d'emploi | `mediateur_simple`, `mediateur_emploi_inactif_reste_visible` | 🧪 |
| **`deleted_at` n'exclut PAS** — marqueur par source, jamais effacé (V171) | `personne_deleted_at_reste_visible`, `cn_deleted_at_avec_emploi_actif` | 🧪 |
| `mail_perso` n'alimente jamais l'adresse publiée (V170) | `adresse_mail_perso_non_publiee` | 🧪 |
| repli sur `mail_pro` conservé | `adresse_mail_pro_publiee` | 🧪 |
| **rupture sans choix de visibilité → exclu** (`rupture_sans_choix_visibilite`, V186) — ancien manque `manque_cn_contrat_rompu` devenu règle | `cn_contrat_rompu_sans_choix`, `cn_rupture_aujourdhui`, `cn_rupture_et_contrat_futur`, `cn_rupture_choix_veille`, `cn_rupture_choix_avant_nouvelle_rupture`, `mediateur_contrat_rompu` | 🧪 |
| choix posé depuis la dernière rupture (minuit Paris inclus), rupture future, nouveau contrat en cours → visible | `cn_rupture_choix_apres`, `cn_rupture_choix_jour_meme`, `cn_rupture_future`, `cn_rupture_puis_nouveau_contrat` | 🧪 |
| s'être masqué prime sur la rupture (ordre des motifs) | `cn_masque_et_rompu` | 🧪 |
| même règle côté Coop (écran bloquant, pose de `visibilite_choisie_le`) | coop `rupture-en-attente.ts`, PR #683 | 🤝 — relu le 2026-10-21, aucune preuve chez nous |
| **manques connus documentés en xfail** : structure AC supprimée, médiateur dormant | `manque_ac_structure_supprimee`, `manque_mediateur_dormant` | 🧪 xfail — la spec encode le manque, pas seulement la règle |

⚠️ Non couvert : **distinguer une personne réellement partie**. `deleted_at` ne
sert pas (V171, cf. § 3.5 du doc technique) ; il faudrait l'absence d'emploi
actif toutes sources confondues, et un arbitrage métier. ❌ — encodé en `manque`
(`manque_personne_reellement_partie`, skip).

⚠️ Non couvert : le cas où **la même adresse est enregistrée des deux côtés**
(compte Coop *et* `mail_perso` du dossier CN). Elle reste alors publiée, le
filtre portant sur le champ d'origine et non sur la valeur. ❌ — aucun test, et
aucune règle décidée ; population mesurable via
`scripts/rapport_exposition_carto.sql` (R4/R5).

→ Seule faiblesse : **tout ça est hors CI** (A-01).

### P-03 « Trois notions d'activité non alignées ; seul le contrat pilote l'affectation idposte »

| Sous-assertion | Module | Preuve |
|---|---|---|
| `est_active` idposte recalculée depuis `date_rupture`, pour **toutes** les affectations idposte (pas seulement les couples du fichier) | `schema-idPoste.py` (`recalculer_affectations_idposte`), SQL dans `etl/load/idposte.py` | 🧪 `tests/test_idposte_recalcul_affectations.py` (changement de structure, sortie de l'export, autres sources intactes, seules les lignes qui changent sont écrites) |
| run bloqué avant tout TRUNCATE si l'export est nettement plus petit que la base cible | `schema-idPoste.py` (`garde_volume`) + `etl/core/idposte.py` | ✅ `tests-unitaires/idposte/test_garde_volume.py` (règle de seuil) ; branchement DAG 📄 |
| une source n'éteint pas l'affectation d'une autre | modèle (upsert par `(personne, sa, source)`) | 📄 clé composite — le manque résultant (CN rompu visible) est prouvé en xfail (`manque_cn_contrat_rompu`) |
| affectations lieu = vue temps réel coop | V151 | 📄 + indirectement 🧪 (toute la spec carto passe par elle) |

### P-04 « MIN : entrée par `est_actuellement_*_en_poste`, `deleted_at` ignoré »

| Sous-assertion | Module | Preuve |
|---|---|---|
| définition des flags | V092 | 📄 — ❌ TI à créer (personne + affectations → flags attendus) |
| loaders MIN : conditions d'entrée, filtre « anciens » | `PrismaListeAidantsMediateursLoader.ts` | 📄 (des tests vitest existent sur les presenters/use-cases doublons ; **pas sur ce loader**) — ❌ à créer côté MIN |
| `deleted_at` ignoré (sauf loader doublons) | MIN | 📄 constat 16/09/2026 — c'est un **bug documenté** (piège n° 3) : le test viendra avec la correction |

### P-05 « Fusion automatique sous gardes strictes, journalisée »

| Sous-assertion | Module | Preuve |
|---|---|---|
| les 4 gardes (nom normalisé, même SA, pas de chevauchement, non ambigu) | `personne-reconciliation-dag.py` | 📄 — ❌ TU à créer (la logique est en SQL inline) |
| journalisation systématique | idem | 🔎 `audit.personne_merge_log` (winner/loser/moved_identifiers) |
| aucune fusion des supprimées | CTE de base | 📄 |

---

## C — Les coordonnées

### C-01 « La carte lit l'email EN DIRECT sur le compte coop, repli idposte ; aucun téléphone de personne publié (V204) »

| Sous-assertion | Module | Preuve |
|---|---|---|
| chaîne COALESCE email (coop.users → mail_pro), `mail_perso` exclu | V170 | 🧪 `adresse_mail_perso_non_publiee`, `adresse_mail_pro_publiee` |
| adresse identique côté Coop et `mail_perso` → publiée quand même | V170 | ❌ aucun test, aucune règle décidée (cf. P-02) |
| aucun téléphone de personne dans `api.carto.mediateurs`, même renseigné côté Coop et dossier CoNum | V204 | 🧪 `telephone_personne_non_publie` |
| chaîne COALESCE téléphone (coop.users → idposte) dans `personne_visibilite_carto` | V164/V165 | 📄 SQL de la vue — interne depuis V204, plus publiée |
| normalisation E.164 | `main.normaliser_telephone` (V164) | ❌ TU/TI à créer (fonction pure SQL — testable trivialement) ; enjeu réduit depuis V204 (le numéro n'est plus publié) |
| personne masquée → aucune coordonnée exposée | V165 | 🧪 via `cn_masque`/`mediateur_masque` (la ligne entière disparaît) |

### C-02 « `contact->'coop'` et `is_visible` de main.personne : copies gelées »

| Sous-assertion | Module | Preuve |
|---|---|---|
| plus aucun écrivain sur ces colonnes | V164 (docstring) + DAGs | 📄 — 🔎 sonde possible à créer : `max` des fraîcheurs de ces clés doit rester figé (→ A-03) |
| MIN lit encore la copie gelée (`dataviz.personne` supprimée par V208, #2053) | MIN | 📄 — bug documenté (piège n° 9), test avec la correction |

### C-03 « Opendata ne publie aucune coordonnée personnelle »

| Sous-assertion | Module | Preuve |
|---|---|---|
| les vues opendata n'exposent que le contact du lieu | migrations opendata | 📄 — ❌ **TI à créer, le plus important de la famille C** : aucune colonne des vues `opendata.*` ne doit joindre `main.personne.contact` ni `coop.users` (test de non-régression RGPD) |

---

## Récapitulatif des trous (❌) — candidats de tests

Par rentabilité décroissante :

- **A-01 — Brancher `tests/carto/` et `tests/coop/` en CI** (les specs de
  visibilité, 35 cas, et de cycle de vie, 16 cas, plus la vérification de
  cohérence des lieux coop, sont nos
  meilleures preuves et ne protègent rien tant qu'elles sont manuelles ; le job
  `test_migration` a déjà une PostGIS neuve — y ajouter migrations + schéma
  coop minimal + specs).
- ~~A-02~~ — **réalisé le 18/09/2026** (SEPT #1950) : balayage des orphelins
  dans le filet, contrôle de santé §7. Depuis #2102 (15/10/2026), les
  orphelins sont signalés par la vérification quotidienne, plus retirés
  (`tests/coop/test_coherence_lieux_coop.py`).
- **A-03 — TI de non-régression RGPD opendata** (C-03) + sonde « copies gelées » (C-02).
- **A-06 — Reconnaître une personne réellement partie** (P-02) : besoin réel,
  signal manquant. `deleted_at` a été essayé (V170) et retiré le jour même
  (V171) : c'est un marqueur par source, non effacé, porté par 154 personnes
  toutes en poste. Piste : absence d'emploi actif toutes sources confondues —
  arbitrage métier d'abord.
- **A-05 — Adresse personnelle enregistrée des deux côtés** (P-02, C-01) : le
  filtre V170 porte sur le champ d'origine, pas sur la valeur. Une adresse
  saisie à la fois sur le compte Coop et comme `mail_perso` reste publiée.
  Population mesurable (`scripts/rapport_exposition_carto.sql`, R4/R5) ; aucune
  règle décidée à ce jour — c'est un arbitrage métier avant d'être un test.
- **A-04 — TU des SQL inline** aujourd'hui invérifiables : garde de fraîcheur AC
  (T-02), COALESCE id-poste (T-03), gardes de fusion (P-05). L-06 a été
  traitée autrement le 18/09/2026 : SQL extrait en module et **exécuté tel
  quel sur base** par une spécification (`tests/carto/cas_cycle_de_vie_lieux.yml`)
  — tester le fonctionnement plutôt que la forme ; méthode à préférer pour
  les suivants.
- **A-05 — TI colonne générée** (T-01), unicité des identifiants (P-01),
  `normaliser_telephone` (C-01), équivalence `[]`/NULL en divergences (L-04),
  flags V092 (P-04), compteur de médiateurs calculé par les vues (V185,
  L-03). (L'idempotence du miroir métier, T-05, est sans objet depuis son
  retrait en #2102.)
- **A-07 — Côté MIN (#2101)** : prouver qu'une modification d'un lieu coop
  n'écrit ni `coop.*` ni `updated_at_coop` (L-11), et remplacer les tests de
  lecture seule des lieux coop (L-10).
- **Côté coop (🤝, à faire acker)** : preuves de la double écriture (L-01), du
  difftool (T-04), du rattachement par email (P-01).

---

*Document généré le 17/09/2026 (inventaire initial), révisé le 15/10/2026
(#2102 : T-01, T-03, T-05, T-08, L-01, L-03, L-04, L-05, L-10, nouvelle L-11 —
filet supprimé, vérification en lecture seule, compteur V185), puis le
30/10/2026 (#2208, audit contre le code : L-08 réécrite sur #2027, valeur du
`NULL` de visibilité en L-05 et L-07, deux règles MIN ajoutées à L-10, portée
réelle de « une valeur bat un vide » en T-02/T-03, ligne périmée corrigée en
P-02, décompte de la spec de cycle de vie, réserves de L-15 revues après le
déploiement de V192).
Statuts 📄 datés du jour.
À re-balayer à chaque évolution des docs narratifs (règle du préambule : les
documents vivent ensemble).*

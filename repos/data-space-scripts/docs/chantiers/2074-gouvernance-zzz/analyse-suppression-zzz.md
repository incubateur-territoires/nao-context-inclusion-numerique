# Suppression de la gouvernance de test « zzz » — analyse d'impact

> **Statut** : brouillon · **Public** : tech · **Mis à jour** : 2026-10-07 · **Tickets** : SEPT #2074

## Contexte

MIN embarque depuis 2025 une gouvernance fictive de code département `zzz` (département « Département MIN », région `zz` « Région MIN ») qui servait de bac à sable en production. Une préproduction existe désormais : la fixture n'a plus de raison d'être en base de production, et les filtres `≠ 'zzz'` disséminés dans MIN, dans le dataspace et dans les tests Nao deviennent du code mort à retirer.

Toutes les mesures ci-dessous viennent de la base locale (copie de prod, silver du 2026-09-16). **Les comptes sont à revérifier en prod** par le dry-run du script fourni (`scripts/2074_dry_run_suppression_zzz.sql`) avant le merge.

## a) Inventaire des lignes rattachées à « zzz »

Recherche faite par deux voies :

1. graphe des clés étrangères depuis `min.region` / `min.departement` (requête récursive sur `pg_constraint`, 6 niveaux) ;
2. balayage de **toutes** les colonnes texte nommées `*departement*`, `*gouvernance*`, `*region*`, `*code*` des schémas `main`, `min`, `audit`, `admin`, `reference`, `llm`, `dataviz`, `api`, `staging`, `coop`, `import`, `source` (169 colonnes) à la recherche des valeurs `zzz` / `zz`.

| Table | Lignes zzz | Lien |
|---|---:|---|
| `min.region` | 1 (`zz`) | parent de `min.departement` |
| `min.departement` | 1 (`zzz`) | |
| `min.departement_enveloppe` | 1 (enveloppe 4, plafond 42 424 €) | `departement_code` |
| `min.gouvernance` | 1 | `departement_code` |
| `min.comite` | 4 | `gouvernance_departement_code` |
| `min.membre` | 12 (10 au statut `supprimer`, 1 `candidat`, 1 `confirme` coporteur) | `gouvernance_departement_code` |
| `min.feuille_de_route` | 7 | `gouvernance_departement_code` |
| `min.feuille_de_route_document` | 2 | `feuille_de_route_id` |
| `min.action` | 19 | `feuille_de_route_id` |
| `min.demande_de_subvention` | 10 (2 acceptées, 7 déposées, 1 refusée ; enveloppes 1, 2, 4) | `action_id` |
| `min.porteur_action` | 0 | `action_id`, `membre_id` |
| `min.co_financement` | 0 | `id_action`, `id_membre` |
| `min.beneficiaire_subvention` | 0 | `demande_de_subvention_id`, `membre_id` |
| `min.membre_transfert_log` | 0 | (pas de clé étrangère) |
| `min.utilisateur` | 8 (`departement_code = 'zzz'`), dont 2 aussi `region_code = 'zz'` | voir b) |
| `main.conum_labellisation` | 0 | `utilisateur_id` |
| `source.min__evenements` | 0 | aucun événement ne porte sur un membre ou un utilisateur zzz, ni n'a un utilisateur zzz pour auteur, ni ne contient le littéral |
| `audit.*` | 0 | `structure_merge_log`, `personne_merge_log`, `backfill_geocodage_ac` : aucun littéral |
| `main.adresse.departement` | 0 | le filtre `a.departement != 'zzz'` de MIN ne retire déjà rien |
| `llm.gouvernance` / `llm.membre` / `llm.utilisateur` | 1 / 12 / 8 | vues sur `min.*`, suivent automatiquement |
| `dataviz.*`, `staging.*`, `admin.*`, `reference.*`, `coop.*`, `import.*` | 0 | |

**Pas de fuite transversale** : aucun membre zzz n'est porteur, co-financeur ou bénéficiaire d'une action d'une autre gouvernance ; aucun utilisateur zzz n'a créé ou édité un objet hors zzz (actions, demandes, comités, feuilles de route, documents, notes de gouvernance). Les contenus zzz ont été créés par trois comptes d'équipe **non** rattachés à zzz (ids 26, 5486, 5492) : ces comptes ne sont pas touchés.

**Structures des membres** : les 12 membres pointent vers 9 `main.structure_administrative` réelles (toutes avec SIRET). Une seule (id 11084) est aussi membre d'une autre gouvernance ; trois portent des utilisateurs gestionnaires de structure. **Les structures ne sont pas supprimées** : seule la ligne `min.membre` disparaît.

**Fichiers** : les 2 documents de feuille de route pointent vers un `chemin` de stockage objet (S3). Leur suppression en base n'efface pas le fichier ; nettoyage du bucket à faire côté MIN si souhaité (hors migration).

## b) Les 8 utilisateurs rattachés

Aucun n'a de dépendant (ni création, ni édition, ni labellisation, ni événement de journal) : les trois options sont techniquement possibles sans casser de clé.

| id | Rôle | Super-admin | Supprimé | Création | Dernière connexion | Région | Structure / groupement | Domaine de courriel |
|---|---|---|---|---|---|---|---|---|
| 5479 | administrateur_dispositif | non | non | 2025-03-26 | jamais | `zz` | groupement 10000000 « Groupement MIN » (fixture) | domaine d'exemple réservé |
| 5483 | gestionnaire_region | non | **oui** | 2025-03-26 | jamais | `zz` | groupement 10000000 | domaine de l'équipe |
| 5503 | gestionnaire_departement | non | **oui** | 2025-06-02 | 2025-06-02 | — | — | domaine de l'équipe |
| 5512 | administrateur_dispositif | **oui** | **oui** | 2025-06-02 | 2025-06-04 | — | — | domaine ANCT |
| 5513 | administrateur_dispositif | **oui** | non | 2025-06-04 | 2025-06-04 | — | — | messagerie personnelle grand public |
| 5514 | gestionnaire_departement | non | non | 2025-06-11 | jamais | — | — | domaine fictif |
| 5516 | gestionnaire_departement | non | non | 2025-06-11 | jamais | — | — | domaine fictif |
| 5526 | gestionnaire_departement | non | non | 2025-06-17 | jamais | — | — | domaine fictif |

Aucun doublon de compte (même courriel ou même identifiant SSO) ailleurs dans `min.utilisateur`.

### Options et critères (décision PO, par id)

| Option | Effet en base | Critère |
|---|---|---|
| **Bascule en gestionnaire de structure** sur une structure de test | `role = gestionnaire_structure`, `structure_id` = structure cible ; `departement_code`, `region_code`, `groupement_id` à NULL ; `is_supprime` et `is_super_admin` inchangés | compte de l'équipe encore utile en prod, sans droit territorial |
| **Suppression logique** | `is_supprime = true`, `departement_code`, `region_code` à NULL | compte fictif ou jamais utilisé ; garde une trace |
| **Réattribution** à une autre gouvernance | `departement_code` (et `region_code` si gestionnaire de région) mis sur un territoire réel | le compte correspond à une personne réelle qui a besoin d'un accès sur ce territoire |
| **Bascule en préprod** | compte (re)créé en préprod par l'équipe MIN, puis désactivé ici | compte de recette qui n'a plus besoin de la prod |
| (suppression physique) | `DELETE` | possible car aucun dépendant ; non proposée |

### Décision PO (2026-10-07)

| id | Connexion | Décision | Remarque |
|---|---|---|---|
| 5503 | 1 (2025-06-02) | bascule `gestionnaire_structure` sur **8092** | déjà supprimé : reste supprimé |
| 5512 | 1 (2025-06-04) | bascule sur 8092 | super-admin **conservé**, déjà supprimé : reste supprimé |
| 5513 | 1 (2025-06-04) | bascule sur 8092 | super-admin **conservé**, actif |
| 5479 | jamais | **suppression physique** | domaine d'exemple |
| 5483 | jamais | suppression physique | déjà supprimé |
| 5514, 5516, 5526 | jamais | suppression physique | domaines fictifs |

Les 5 comptes supprimés n'ont aucun dépendant (ni création, ni édition, ni labellisation, ni transfert de membre, ni événement de journal), vérifié en local et revérifié par le script avant suppression.

**Mise en œuvre** : par le bloc `decisions_2074` de V181, en même temps que le reste de la suppression (pas de script séparé : choix du 2026-10-07, un seul chemin). Les clés RESTRICT font échouer la migration si un compte à supprimer a acquis un dépendant d'ici le merge ; le dry-run prod affiche l'état des comptes avant et après.

Les deux comptes super-admin gardent un accès complet : la bascule les retire du territoire fictif sans restreindre leurs droits (choix du PO).

### Structures de test candidates

Aucune structure de `main.structure_administrative` n'est libellée comme structure de test (recherche sur « test », « démo », « fictif », « exemple », « sandbox », « recette », « zzz »…) : toutes viennent de SIRENE ou d'une saisie MIN. Les candidates sont donc des structures **sans aucune activité réelle** dans le dataspace, la plupart déjà utilisées comme membres de la gouvernance zzz. Indicateurs mesurés : liens sources (Coop, conseillers numériques, Aidants Connect), contrats, postes, emplois, labellisations, contacts, membres hors zzz, comptes. Un gestionnaire de structure voit et peut modifier la fiche de sa structure : le critère principal est qu'aucun acteur réel ne la gère.

| Rang | id | Nature | Indicateurs | Pour | Contre |
|---|---|---|---|---|---|
| 1 | **8092** | association active, activité sans rapport avec l'inclusion numérique | aucune source, aucun contrat, poste, emploi, labellisation ni membre hors zzz ; 1 contact (créé lors de la reprise des contacts de membres du 2026-03-04) ; **déjà 1 compte d'équipe actif rattaché (domaine ANCT)** | sert déjà de structure de test de fait ; aucun acteur réel | SIRET réel : un compte de test peut modifier la fiche d'une vraie association |
| 2 | **138** | établissement ANCT (opérateur du programme), ligne en doublon : même SIRET que 4 autres lignes ANCT, adresse incohérente | aucune source, aucun lien, aucun contact, aucun compte | cohérent pour des comptes d'équipe ANCT ; totalement vide | doublon susceptible d'être fusionné par la déduplication des structures (les comptes suivraient la ligne gagnante, qui porte des emplois réels) |
| 3 | **10523** | association **cessée** (SIRENE) | aucune source ni lien ; 1 contact (même reprise du 2026-03-04) | aucun acteur réel ne peut la revendiquer | une structure cessée peut être masquée ou limitée dans certains écrans MIN : tests moins représentatifs |

Écartées : 11081, 11084, 11071, 10904 (associations actives d'inclusion numérique, acteurs réels potentiels), 3581 (commune), 8697 (entrepreneur individuel : la dénomination est un nom de personne), les autres lignes ANCT 139 à 142 (portent des emplois et des comptes Coop). Créer une structure fictive sans SIRET isolerait mieux les comptes, mais réintroduirait une donnée de test en prod, ce que le ticket cherche justement à éliminer.

**Défaut dans V181 : 8092**, à confirmer. Le dry-run prod affiche les indicateurs des trois candidates pour vérifier qu'ils n'ont pas bougé.

### Question restante

Le groupement 10000000 « Groupement MIN » ne servait qu'aux comptes 5479 et 5483, supprimés : il n'a plus aucun compte. À supprimer dans un second temps ? Hors du périmètre de V181.

Un éventuel compte créé en prod sur zzz d'ici le merge et absent du bloc `decisions_2074` reçoit la suppression logique (avec un `NOTICE`), au lieu d'être mis silencieusement à `departement_code = NULL` par la clé `ON DELETE SET NULL`. Une structure cible absente ou supprimée fait échouer la migration.

## c) Chaînes de clés étrangères et ordre de suppression

Toutes les clés vers les tables zzz sont `RESTRICT`, sauf les `SET NULL` de `utilisateur.departement_code`, `utilisateur.region_code`, `feuille_de_route.porteur_id`, `feuille_de_route.editeur_utilisateur_id` et `gouvernance.editeur_*`. **Aucun `CASCADE`** : chaque table doit être vidée explicitement, enfants d'abord.

```
min.region('zz')
 └─ min.departement('zzz')                          RESTRICT
     ├─ min.departement_enveloppe                    RESTRICT
     ├─ min.utilisateur.departement_code             SET NULL   ← traité explicitement (b)
     └─ min.gouvernance('zzz')                       RESTRICT
         ├─ min.comite                               RESTRICT
         ├─ min.membre                               RESTRICT
         │   ├─ min.porteur_action / co_financement / beneficiaire_subvention   RESTRICT
         │   └─ min.feuille_de_route.porteur_id      SET NULL
         └─ min.feuille_de_route                     RESTRICT
             ├─ min.feuille_de_route_document        RESTRICT
             └─ min.action                           RESTRICT
                 ├─ min.porteur_action / co_financement                          RESTRICT
                 └─ min.demande_de_subvention        RESTRICT
                     └─ min.beneficiaire_subvention  RESTRICT
```

Ordre retenu (V181) :

1. utilisateurs zzz (bloc `decisions`) ;
2. `beneficiaire_subvention` (par demande zzz **ou** membre zzz) ;
3. `demande_de_subvention` ;
4. `co_financement`, `porteur_action` (par action zzz **ou** membre zzz) ;
5. `action` ;
6. `feuille_de_route_document` ;
7. `feuille_de_route` ;
8. `comite` ;
9. `membre` ;
10. `gouvernance` ;
11. `departement_enveloppe` ;
12. `departement` `zzz` ;
13. `region` `zz` (seulement si plus aucun département n'y est rattaché).

Garde-fous : un contrôle final lève une exception si une ligne zzz subsiste ; les `RESTRICT` font échouer la migration plutôt que de supprimer en cascade une ligne inattendue.

**Vues dépendantes** (`pg_depend`) : `llm.gouvernance`, `llm.membre`, `llm.utilisateur`, `llm.membre_transfert_log`, `api.feuille_de_route`. Aucune n'est recréée (pas de changement de schéma) ; aucune vue ne contient le littéral `zzz`, aucune fonction non plus.

## d) Références au littéral « zzz » dans le code

### Dataspace

| Fichier | Nature | Devenir |
|---|---|---|
| `scripts/baseline_metriques_lieux.sql:75-103` | réplique SQL des compteurs vitrine MIN (`a.departement != 'zzz'`) | aligné sur MIN : `a.departement IS NOT NULL` (même résultat, voir ci-dessous) |
| `tests-unitaires/contrat/test_contrat.py:172-177` | valeur arbitraire d'un champ inconnu | sans rapport, inchangé |

Aucune occurrence dans `etl/`, `database/migrations/`, `tests/`, ni dans une vue ou une fonction en base.

### MIN (`origin/main` au 2026-10-07)

| Fichier | Nature | Devenir |
|---|---|---|
| `src/gateways/PrismaGouvernanceTableauDeBordLoader.ts:10` | filtre France `{ not: 'zzz' }` | retirer (colonne NOT NULL : équivalent strict) |
| `src/gateways/PrismaGouvernancesInfosLoader.ts:98` | idem sur `departement.code` | retirer |
| `src/gateways/PrismaRejoindreUneGouvernanceLoader.ts:48` | idem | retirer |
| `src/gateways/tableauDeBord/PrismaAutresStructuresImpliquéesLoader.ts:28` | idem | retirer |
| `src/gateways/tableauDeBord/PrismaBeneficiairesLoader.ts:13` | idem | retirer |
| `src/gateways/tableauDeBord/PrismaCollectivitesImpliquéesLoader.ts:25` | idem | retirer |
| `src/gateways/tableauDeBord/PrismaFeuillesDeRouteDeposeesLoader.ts:13,24` | idem | retirer |
| `src/gateways/tableauDeBord/PrismaFinancementsAdminLoader.ts:16,25` | idem | retirer |
| `src/gateways/tableauDeBord/PrismaFinancementsLoader.ts:13` | idem | retirer |
| `src/gateways/tableauDeBord/PrismaGouvernanceAdminLoader.ts:16,20,49,56` | idem | retirer |
| `src/gateways/tableauDeBord/PrismaGouvernancesTerritorialesLoader.ts:12,23` | idem | retirer |
| `src/gateways/PrismaLieuxInclusionNumeriqueLoader.ts:52` | SQL brut `a.departement != 'zzz'` sous `LEFT JOIN main.adresse` | **remplacer par `a.departement IS NOT NULL`**, pas supprimer : en SQL `!= 'zzz'` écarte aussi les NULL. Aujourd'hui 1 lieu cartographié sans adresse serait sinon ajouté au compteur national |
| `src/gateways/PrismaListeStructuresLoader.ts:123-129` | SQL brut `(a.departement IS NULL OR a.departement != 'zzz')` | retirer la condition (elle est déjà NULL-safe) |
| `src/gateways/PrismaGouvernanceLoader.test.ts:149` | « code département inexistant » arbitraire | inchangé (le test reste vrai, `zzz` n'existe plus du tout) |
| `src/components/shared/Select/Select.test.tsx:123`, `SelectAsync.test.tsx:58`, `presenters/shared/typologie.test.ts:9` | saisie arbitraire | sans rapport, inchangé |

Pas de seed ni de fixture `zzz` versionnés dans MIN (les données zzz ont été saisies à la main en prod), pas de migration Prisma qui les crée. Aucune colonne ni aucun modèle Prisma ne change : **pas de migration Prisma miroir** (seulement des lignes supprimées).

Sur les 11 filtres Prisma `{ not: 'zzz' }`, la colonne filtrée est toujours NOT NULL (`gouvernance.departement_code`, `membre.gouvernance_departement_code`, `feuille_de_route.gouvernance_departement_code`, `departement.code`) : le retrait est un équivalent strict une fois les lignes supprimées.

## e) Consommateurs

| Consommateur | Ce qui change |
|---|---|
| **MIN** | Écrans déjà filtrés : rien ne bouge. Écrans **non** filtrés aujourd'hui (listes de régions et de départements, sélecteurs, administration des utilisateurs, plafonds par département de l'enveloppe 4) : « Région MIN » / « Département MIN » et la consommation de test disparaissent. Les 5 comptes jamais connectés sont supprimés ; les 3 autres deviennent gestionnaires de la structure de test 8092 |
| **Nao** | Pas de changement de schéma → **pas de `nao sync`**. Les 14 tests `tests/tdb_*.yml` filtrent `<> 'zzz'` : ils restent verts (filtre devenu sans effet), et le « 105 fixe » de `agent/semantics/tableau-de-bord-min.md` devient le vrai total (106 → 105 gouvernances). **PR de nettoyage à faire par l'équipe Nao** : retirer la mention zzz de `RULES.md` (4 occurrences), `agent/semantics/tableau-de-bord-min.md` (24), `tests/README.md` (3) et des 14 prompts et requêtes `tests/tdb_*.yml`, sinon l'agent continue d'ajouter un filtre inutile et de citer une gouvernance qui n'existe plus |
| **Cartographie** (`api.carto*`) | aucun (lieux, pas de gouvernance) |
| **`api.feuille_de_route`** (rôle `postgrest_anct_incub`) | `total` (France) baisse de 7 : la vue ne filtrait zzz que dans la ventilation par département (jointure sur `admin.coll_terr`), pas dans le total. Corrige un sur-comptage |
| **Coop** | aucun (les « Zzz » des scénarios coop sont un jeu de données de leurs tests, sans lien) |
| **Opendata, dataviz** | aucune lecture de `min.*` |

## f) Séquencement, test, risques

### Séquencement

1. **Comptes** : décision PO du 2026-10-07 (b), reportée dans le bloc `decisions_2074` de V181.
2. **Dry-run prod par l'utilisateur** : `scripts/2074_dry_run_suppression_zzz.sql` (inventaire + exécution complète de V181 dans une transaction terminée par `ROLLBACK`) pour confirmer les comptes de a) et b).
3. **PR MIN** (retrait des filtres) **mergée et déployée avant** la MR dataspace. Pas obligatoire techniquement (les filtres morts ne cassent rien après suppression), mais l'ordre inverse est aussi sans risque ; l'ordre MIN → dataspace est retenu pour respecter la règle du dépôt, et pour qu'aucune version de MIN ne filtre un code qui n'existe plus.
4. **MR dataspace V181** mergée → appliquée automatiquement en dev puis en prod (`apply_migration_prod`).
5. **PR Nao** de nettoyage (équipe Nao), quand elle veut, après 4.
6. Optionnel : nettoyage des 2 fichiers de documents dans le stockage objet MIN.

### Réversibilité

La suppression des données est **irréversible par migration** : on ne les archive pas dans une table (elles contiennent des libellés de membres dont un entrepreneur individuel, donc potentiellement nominatifs). `U181` recrée seulement le squelette (région, département, gouvernance vide, plafond d'enveloppe) ; le contenu se restaure depuis la sauvegarde de la base (`docs/guides/ci-cd-orchestrator.md`, restauration). La bascule des 3 comptes est réversible (état d'origine dans `U181`) ; la suppression physique des 5 autres ne l'est pas (comptes sans aucun dépendant, recréables par invitation).

### Plan de test

- `tests/test_gouvernance_zzz_supprimee.py` (intégration, lecture seule) : plus aucune ligne `zzz`/`zz` dans `min.*` et `llm.*`, pas de membre ni d'utilisateur orphelin, comptes zzz désactivés.
- Dry-run local : V181 dans une transaction `ROLLBACK` sur la copie de prod (comptes avant/après), puis application réelle locale par Flyway et passage des tests.
- CI : `test_migration` (base vierge : la migration doit être idempotente quand zzz n'existe pas).
- MIN : `pnpm test`, `pnpm lint`, `pnpm check` (les tests de loaders tournent sur base de test sans zzz).

### Critères de réussite

- 0 ligne `zzz` / `zz` dans tous les schémas (requête du test).
- Tableaux de bord MIN national et `/gouvernances` : mêmes chiffres avant et après (ils excluaient déjà zzz).
- `api.feuille_de_route.total` = ancien total − 7 (valeur locale).
- Les 8 comptes traités selon la décision PO.

### Risques

| Risque | Parade |
|---|---|
| Une donnée zzz créée en prod après cette analyse (membre, action, compte) | suppression générique par code, pas par id ; compte inconnu → suppression logique + `NOTICE` ; contrôle final qui fait échouer la migration si une ligne subsiste |
| Une gouvernance réelle a lié un membre zzz entre-temps (porteur, co-financement, bénéficiaire) | ces liens sont supprimés avec le membre (ils n'auraient pas de sens) ; le dry-run prod les compte |
| Comptes basculés sur une structure réelle (SIRET existant) | candidates sans aucune activité ni gestionnaire réel ; indicateurs revérifiés par le dry-run ; bascule réversible (rôle et territoire d’origine connus) |
| Super-admin conservé après bascule | choix du PO, assumé : accès complet maintenu pour 5512 (supprimé) et 5513 |
| Base vierge (CI, dev reset) sans zzz | migration idempotente : tous les `DELETE` ciblent un code absent |
| Fichiers S3 orphelins | 2 fichiers, nettoyage manuel côté MIN |

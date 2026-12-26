# ADR-005 : Le groupement est un objet de l'entrepôt, son périmètre est calculé

**Date** : 2026-12-01
**Statut** : Proposé
**Décideurs** : responsable data de l'entrepôt
**Périmètre** : transverse — dataspace (modèle, import, vues), MIN (lecture, rattachements manuels), Nao
**Tickets / MR** : SEPT #1280, #2371, #2372, #2373 ; V202

## Contexte

MIN s'ouvre aux gestionnaires de groupement. Il existe deux sortes de groupements, au périmètre de nature différente :

- les **hubs** (17) ont une vision territoriale : une région, ou un ou deux départements ;
- les **grands réseaux** (14) rassemblent des structures administratives réparties dans tout le pays (La Poste, Croix-Rouge, Emmaüs Connect…).

Jusqu'ici, `min.groupement` ne portait qu'un identifiant et un nom : ni type, ni périmètre. Les drapeaux `est_grand_reseau` et `est_hub` de `main.structure_administrative` ne disent pas *quel* groupement, et ne sont lus par aucun code.

Faits mesurés sur la base locale (2026-12-01) :

- le fichier des réseaux compte 533 lignes ; 530 ont un SIRET connu de l'entrepôt ;
- 526 structures sont citées par leur identifiant ; 240 autres partagent leur SIRET. Un même établissement a souvent plusieurs fiches. Exemple : l'établissement parisien d'Emmaüs Connect en a 16, dont 11 citées ; l'une des 5 autres compte 28 personnes en emploi ;
- 117 comptes de MIN portent un groupement, dont 95 gestionnaires de groupement actifs.

## Décision

**Le groupement vit dans `main.groupement`. Son périmètre se déduit de rattachements explicites, par des vues de référence uniques. Aucun périmètre n'est stocké ([DS-ADR-004](004-valeur-derivee-calculee-jamais-stockee.md)).**

- **Type** : `hub` ou `grand_reseau`.
- **Hub** : `main.groupement_territoire` porte une région ou des départements. Ses structures sont celles dont l'adresse est sur le territoire.
- **Grand réseau** : `main.groupement_structure` liste ses structures, une structure appartenant à un réseau au plus.
- **Règle de rattachement** : une structure de même SIRET qu'une ligne du fichier est rattachée d'office, toutes antennes comprises. Toute autre structure est rattachée après validation humaine.
- **Détachement** : il est daté et la ligne est conservée. Un import ne rattache donc pas de nouveau une structure détachée, et ne déplace jamais une structure d'un réseau à un autre.
- **Comptes** : `min.utilisateur.groupement_id` référence `main.groupement`, avec les identifiants de `min.groupement`.
- **Gouvernances** : non décidé. Ni les gouvernances visibles par un groupement, ni la structure qui le représente (porteuse du hub, tête du réseau, membres du consortium) ne sont fixées ; aucune vue ne les calcule. La règle retenue complétera cet ADR.

## Alternatives envisagées

- **Garder `min.groupement`** : le périmètre croise des données de l'entrepôt (structures, adresses, territoires) ; plusieurs applications peuvent en avoir besoin.
- **Rattacher au SIREN** : 310 structures de plus. Écarté, car la règle n'est pas absolue ; ces structures sont proposées à la validation.
- **S'en tenir aux fiches citées** : 240 fiches des mêmes établissements manqueraient, avec les personnes et les postes qu'elles portent.
- **Garder les drapeaux `est_grand_reseau` et `est_hub`** : ils ne désignent pas un groupement et sont calculés sur d'autres critères.
- **Déduire le périmètre de la structure du gestionnaire** : aucun gestionnaire de groupement actif n'a de structure.

## Conséquences

- Les consommateurs lisent `main.groupement_departement` et `main.groupement_perimetre_structure`, sans recopier les règles.
- MIN doit lire `main.groupement`, et reporter les rattachements lors d'une fusion de structures : d'ici là, une structure absorbée sort du périmètre de son réseau.
- `min.groupement` est conservée jusqu'à la bascule de MIN et de Nao, puis supprimée. Aucun groupement n'est créé pendant cette période.
- Les drapeaux seront supprimés une fois retirés des modèles Prisma de MIN et de la Coop.
- Une fiche au mauvais SIRET est rattachée à tort : elle se corrige à la source, ou par un détachement.
- **Signal de réexamen** : une structure doit appartenir à deux réseaux, ou un groupement mêler territoire et structures.

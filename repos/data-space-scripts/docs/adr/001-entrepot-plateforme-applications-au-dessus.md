# ADR-001 : L'entrepôt est la plateforme, MIN et la Coop sont des applications au-dessus

**Date** : 2026-10-19
**Statut** : Proposé
**Décideurs** : équipe dataspace (à confirmer avec l'équipe MIN)
**Périmètre** : transverse (dataspace, min, coop)
**Tickets / MR** : #2058, #1793, #2119

## Contexte

La règle commune des deux index d'ADR (dataspace et MIN) dit qu'une décision transverse vit « dans le dépôt propriétaire de l'objet ». Elle ne dit pas qui possède quoi. Résultat : [MIN-ADR-006](https://github.com/anct-cnum/suite-gestionnaire-numerique/blob/main/docs/adr/006-lieux-coop-modifies-au-registre.md) (« MIN modifie les lieux Coop au registre seul ») porte surtout une décision de registre (`main.lieu_inclusion` fait foi, le filet du dataspace ne réaligne plus), alors que l'arbitrage A3 de l'[inventaire documentaire](../chantiers/2058-organisation-documentaire/inventaire-20261005.md) range les documents transverses dans le dataspace.

Faits constatés le 2026-10-19 sur `origin/main` :

- **MIN** n'a pas de base à lui. Son `prisma/schema.prisma` ne déclare qu'une source, la base du dataspace, et quatre schémas : `main` (26 modèles), `min` (20), `admin` (11), `reference` (2). Hors de la base, il ne garde que les documents de feuille de route (S3) et appelle l'API INSEE. Les statistiques Coop sont lues dans l'entrepôt depuis #1793 ; il reste un repli vers l'API HTTP Coop (`COOP_STATS_SOURCE=api`), sans usage.
- **La Coop** possède le schéma `coop` dans le même cluster, écrit le registre des lieux (`main.lieu_inclusion`, via `main.trouver_ou_creer_adresse_lieu`) et lit `main.lieu_divergences_coop`. Elle ne passe plus par MIN, ni MIN par elle.
- Les autres consommateurs (cartographie nationale, Data Inclusion, Nao) lisent les schémas d'exposition `api` et `llm`.

## Décision

1. **L'entrepôt est la plateforme.** La base du dataspace, ses pipelines et ses règles sont le référentiel des données partagées : schémas `source`, `staging`, `main`, `admin`, `reference`, et les schémas d'exposition `api`, `dataviz`, `llm`.
2. **MIN et la Coop sont des applications au-dessus de l'entrepôt.** Chacune possède son interface et son propre schéma (`min`, `coop`). Elles lisent et écrivent les données partagées selon les règles de l'entrepôt, sans en être propriétaires.
3. **Une application ne va pas chercher chez une autre application une donnée que l'entrepôt porte.** Pas d'appel d'API entre MIN et la Coop pour une donnée présente en base.
4. **La documentation suit la propriété** :
   - données partagées, règles de cycle de vie, qui fait foi, contrat entre l'entrepôt et chaque application → dépôt dataspace ;
   - écrans, outillage, schéma propre et stockage propre d'une application → dépôt de l'application, avec un lien vers la règle côté dataspace.

## Alternatives envisagées

- **MIN produit autonome, alimenté par l'entrepôt** (base propre, synchronisation) : dupliquerait les 26 modèles `main` qu'il utilise déjà en direct et ajouterait un décalage de synchronisation. Ne correspond pas au fonctionnement réel.
- **Propriété décidée au cas par cas** (règle actuelle « dépôt propriétaire de l'objet », sans plus) : laisse l'ambiguïté qui a placé une décision de registre dans un ADR de MIN.
- **Applications reliées par API** (MIN lit la Coop par HTTP) : deux schémas d'une même base reliés par le réseau, avec un jeton à gérer. Abandonné pour les statistiques par #1793.

## Conséquences

- La part « registre » de MIN-ADR-006 relève du dataspace : elle est reprise par [ADR-002](002-registre-lieux-fait-foi.md). Le renvoi de MIN-ADR-006 vers ADR-002 reste à ajouter côté MIN.
- La règle « Périmètre transverse » de l'[index des ADR](README.md) est précisée selon le point 4 ; même précision à porter dans l'index de MIN.
- Le repli vers l'API Coop des statistiques est retiré de MIN (#2119, PR MIN #2120). Les variables `COOP_TOKEN` et `COOP_STATS_SOURCE` sont à supprimer sur Scalingo.
- Le contrat entre l'entrepôt et chaque application (objets lus, écrits, droits) est à documenter côté dataspace, une page par application. Aujourd'hui, seule la table « Consommateurs du schéma » de `CLAUDE.md` en tient lieu.
- Une application n'écrit pas dans le schéma propre d'une autre (MIN n'écrit pas `coop.*`, conforme à MIN-ADR-006), et ne crée pas de copie locale d'une donnée partagée.
- Une migration qui modifie un objet partagé reste soumise à la vérification des consommateurs (`CLAUDE.md`, *Consommateurs du schéma*).
- **Signal de réexamen** : une application doit fonctionner sans l'entrepôt (autre base, déploiement autonome), ou l'entrepôt devient une source parmi d'autres pour elle.

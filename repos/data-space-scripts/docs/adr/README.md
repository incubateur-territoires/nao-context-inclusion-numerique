# Décisions d'architecture (ADR)

Une décision actée = un fichier `NNN-titre-kebab.md`, numéroté en continu à partir de 001. Même format que les ADR de MIN (`docs/adr/` du dépôt `suite-gestionnaire-numerique`). Modèle : [000-modele.md](000-modele.md).

## Règles

- **Une décision par ADR**, rédigée au moment où elle est prise, ou extraite d'un document de travail à la clôture du chantier.
- **Un ADR accepté ne se réécrit pas.** Si la décision change, on écrit un nouvel ADR qui le remplace et on passe l'ancien en « Remplacé par ADR-XXX ».
- **Statuts** : `Proposé` (en discussion) → `Accepté` (en vigueur) → `Remplacé par ADR-XXX` ou `Abandonné`.
- **Périmètre transverse** (dataspace + MIN, coop…) : l'ADR vit dans le dépôt propriétaire de l'objet concerné, l'autre dépôt y renvoie par un lien ([ADR-001](001-entrepot-plateforme-applications-au-dessus.md)) :
  - données partagées et leurs règles (`main`, `admin`, `reference`, `source`, `staging`, schémas d'exposition), qui fait foi, contrat entre l'entrepôt et une application → **dataspace** ;
  - écrans, outillage, schéma propre (`min`, `coop`) et stockage propre d'une application → **dépôt de l'application**.

  Une décision qui touche les deux s'écrit en deux ADR liés : la règle de données ici, la mise en œuvre applicative dans le dépôt de l'application.
- **Renvoi entre dépôts** : préfixer le numéro par le dépôt (`MIN-ADR-006`, `DS-ADR-002`), les deux dépôts numérotant chacun à partir de 001.
- Un ADR décrit le **pourquoi**. Le **comment** à jour vit dans la doc de référence (`docs/`), qui cite l'ADR.
- Pas de données personnelles : rôles plutôt que noms d'interlocuteurs extérieurs, comptes plutôt que listes.

## Index

| N° | Décision | Statut | Date |
|---|---|---|---|
| [001](001-entrepot-plateforme-applications-au-dessus.md) | L'entrepôt est la plateforme, MIN et la Coop sont des applications au-dessus | Proposé | 2026-10-19 |
| [002](002-registre-lieux-fait-foi.md) | Le registre des lieux fait foi, aucun traitement n'écrit à la place d'une application (part applicative : MIN-ADR-006) | Accepté | 2026-10-15 |
| [003](003-visibilite-carto-independante-de-l-identifiant-mednum.md) | La visibilité cartographique d'un lieu ne dépend plus de son identifiant mednum | Accepté | 2026-10-26 |
| [004](004-valeur-derivee-calculee-jamais-stockee.md) | Une valeur dérivée se calcule dans une vue de référence, elle n'est jamais stockée au registre | Accepté | 2026-11-03 |
| [005](005-groupement-objet-de-l-entrepot.md) | Le groupement est un objet de l'entrepôt, son périmètre est calculé | Proposé | 2026-12-01 |

Les 34 décisions recensées dans l'inventaire de #2058 seront extraites à l'étape 5.

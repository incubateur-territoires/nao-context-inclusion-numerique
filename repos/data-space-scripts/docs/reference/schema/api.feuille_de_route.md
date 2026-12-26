# `api.feuille_de_route` — Nombre de feuilles de route de l'inclusion numérique par département

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
`api.feuille_de_route` renvoie **une seule ligne** : le nombre total de feuilles de route de l'inclusion numérique déclarées en France et leur répartition par département. Une feuille de route est le document de pilotage établi par une gouvernance départementale de l'inclusion numérique dans l'application Mon Inclusion Numérique (MIN). La vue sert au suivi national du déploiement des gouvernances par l'incubateur des territoires de l'ANCT. Elle est calculée à la lecture à partir des données saisies dans MIN (schéma `min`, dont l'application MIN est propriétaire), sans DAG intermédiaire.

## Accès
- URL de base : `https://api.inclusion-numerique.anct.gouv.fr` (API PostgREST de l'entrepôt, cf. `docs/architecture/flux-globaux.md`) ; endpoint `GET /feuille_de_route`.
- Rôle de lecture : `postgrest_anct_incub` (incubateur des territoires de l'ANCT) uniquement.
- Authentification : jeton JWT nominatif dans l'en-tête `Authorization: Bearer <JWT>`, vérifié à chaque requête (actif, non révoqué, non expiré). Les jetons sont délivrés par l'équipe Data Space.

La vue ne renvoyant qu'une ligne, les filtres PostgREST portent surtout sur la sélection de colonnes ; le détail par département se filtre côté client. L'en-tête `Accept: application/vnd.pgrst.object+json` permet de recevoir un objet plutôt qu'un tableau d'une ligne.

```bash
# Total national seul, sous forme d'objet
curl "https://api.inclusion-numerique.anct.gouv.fr/feuille_de_route?select=total" \
  -H "Authorization: Bearer <JWT>" \
  -H "Accept: application/vnd.pgrst.object+json"

# Total et répartition par département
curl "https://api.inclusion-numerique.anct.gouv.fr/feuille_de_route?select=total,departements" \
  -H "Authorization: Bearer <JWT>"
```

## Identité et clés
- Clé de lecture : aucune — la vue renvoie toujours exactement une ligne.
- Tables sources : `min.feuille_de_route` (feuilles de route saisies dans MIN, rattachées à la gouvernance d'un département), `admin.coll_terr` (libellés des départements).
- Filtres appliqués : aucun sur le total ; la répartition ne retient que les feuilles de route dont le code de département est reconnu par le référentiel des collectivités territoriales.
- Volumétrie indicative : 1 ligne, portant ~143 feuilles de route, dont 141 réparties sur 99 départements reconnus (base dev au 2026-10-22, comptage fait sur la table source).

## Cycle de vie
La vue ne stocke rien : les chiffres sont recalculés à chaque appel à partir des feuilles de route présentes dans MIN. Une feuille de route compte dès sa création dans MIN et cesse de compter si elle y est supprimée ; la table source ne connaît pas de suppression logique ni de statut (brouillon, validée…) : toute feuille de route existante est comptée.

## Choix de conception
- **Agrégat plutôt que détail** (V028) : le consommateur a besoin d'un indicateur de déploiement, pas du contenu des feuilles de route ; la vue n'expose ni nom, ni porteur, ni document.
- **Une ligne, un tableau JSON** : le total et la répartition sont livrés ensemble pour être affichés en un seul appel.
- **Total et répartition calculés indépendamment** : le total compte toutes les feuilles de route, la répartition seulement celles d'un département reconnu ; la somme des `nb_feuilles` peut donc être inférieure à `total` (2 feuilles de route d'écart en base dev).
- **Lecture directe du schéma MIN** : pas de copie dans l'entrepôt, le chiffre suit les saisies MIN en temps réel. La table lue appartient au schéma propre de l'application MIN ([DS-ADR-001](../../adr/001-entrepot-plateforme-applications-au-dessus.md)). Cela suppose que le propriétaire technique de la vue ait le droit de lire la table MIN : ce droit manque en base dev, où la vue renvoie une erreur de permission *(état en production à vérifier)*.

## Liste des champs
Aucune colonne d'une vue n'est techniquement obligatoire ; « oui » signifie que la valeur est toujours renseignée du fait de la construction de la vue.

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`total`](#nombre-total-de-feuilles-de-route-total) | entier | oui | Nombre total de feuilles de route en France |
| [`departements`](#répartition-par-département-departements) | JSON | oui | Répartition par département |

### **Nombre total de feuilles de route** — `total`
- Type : entier · Remplissage : toujours renseigné (`0` s'il n'y a aucune feuille de route)
- Alimenté par : calcul (comptage des feuilles de route distinctes de `min.feuille_de_route`, saisies dans MIN)

Nombre de feuilles de route existant dans MIN, tous départements confondus, y compris celles dont le département n'est pas reconnu.

*Exemple : `143`*

### **Répartition par département** — `departements`
- Type : JSON (tableau d'objets) · Remplissage : toujours renseigné (tableau vide `[]` s'il n'y a aucune feuille de route rattachée à un département reconnu)
- Alimenté par : calcul à partir de `min.feuille_de_route` et du référentiel des collectivités territoriales (`admin.coll_terr`) · Lien : Code officiel géographique (INSEE)

Tableau d'un objet par département ayant au moins une feuille de route, trié par nombre de feuilles de route décroissant puis par code de département. Chaque objet comporte :

| Clé | Contenu |
|---|---|
| `code_departement` | code INSEE du département (2 ou 3 caractères, `2A` / `2B` pour la Corse) |
| `nom_departement` | libellé officiel du département |
| `nb_feuilles` | nombre de feuilles de route de la gouvernance du département |

Les départements sans feuille de route n'apparaissent pas.

*Exemple : `[{"code_departement": "69", "nom_departement": "Rhône", "nb_feuilles": 3}, {"code_departement": "2A", "nom_departement": "Corse-du-Sud", "nb_feuilles": 1}]`*

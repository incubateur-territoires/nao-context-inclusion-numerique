# `main.groupement_structure` — Structures d'un grand réseau

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-12-01 · **Tickets** : SEPT #2373 · V202

## Rôle

Une ligne par structure administrative rattachée, ou autrefois rattachée, à un grand réseau. Le périmètre effectif se lit dans [`main.groupement_perimetre_structure`](main.groupement_perimetre_structure.md), qui écarte les structures détachées et supprimées.

## Identité et clés

- Clé primaire : `structure_administrative_id` (une structure appartient à un réseau au plus)
- Clés étrangères : `structure_administrative_id` → [`main.structure_administrative`](main.structure_administrative.md) ; `groupement_id` → [`main.groupement`](main.groupement.md)
- Volumétrie : 766 lignes attendues au premier import (base locale, 2026-12-01)

## Cycle de vie

- **Création** : par `scripts/importer_groupements.py` (`origine = 'import'`), ou par MIN (`origine = 'manuel'`, écran à développer). L'import rattache toute structure active de même SIRET qu'une ligne du fichier, toutes antennes comprises, ainsi que les candidates validées une par une.
- **Détachement** : `detache_le` est renseigné et la ligne est conservée. L'import ne touche jamais à une ligne existante : il signale les écarts.
- **Fusion de structures** : tant que MIN ne reporte pas le rattachement, une structure absorbée sort du périmètre.

## Liste des champs

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| `structure_administrative_id` | entier | oui | Structure rattachée |
| `groupement_id` | entier | oui | Grand réseau |
| `origine` | texte | oui | `import` ou `manuel` |
| `detache_le` | horodatage | non | Date de détachement ; vide si rattachée |
| `created_at` | horodatage | automatique | Date de création |
| `updated_at` | horodatage | automatique | Date de dernière modification |

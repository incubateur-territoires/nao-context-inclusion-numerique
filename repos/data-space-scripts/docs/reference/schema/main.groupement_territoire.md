# `main.groupement_territoire` — Territoire d'un hub

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-12-01 · **Tickets** : SEPT #2373 · V202

## Rôle

Une ligne par région ou par département attribué à un hub. La liste des départements couverts se lit dans [`main.groupement_departement`](main.groupement_departement.md).

## Identité et clés

- Clé primaire : `id`
- Clé unique : (`groupement_id`, `region_code`, `departement_code`), valeurs vides considérées comme égales
- Clés étrangères : `groupement_id` → [`main.groupement`](main.groupement.md) ; `region_code` → `admin.region.code` ; `departement_code` → `admin.departement.code`
- Contrainte : `region_code` ou `departement_code`, jamais les deux
- Volumétrie : 20 lignes attendues pour 17 hubs

## Cycle de vie

Chargée par `scripts/importer_groupements.py`, qui ajoute sans rien retirer. Deux hubs peuvent couvrir le même département (Guadeloupe, Mayotte).

## Liste des champs

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| `id` | entier | oui | Identifiant |
| `groupement_id` | entier | oui | Hub |
| `region_code` | texte (2) | l'un ou l'autre | Code INSEE de la région |
| `departement_code` | texte (3) | l'un ou l'autre | Code du département |
| `created_at` | horodatage | automatique | Date de création |

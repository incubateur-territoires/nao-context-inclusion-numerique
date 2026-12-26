# `main.groupement` — Groupement (hub ou grand réseau)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-12-01 · **Tickets** : SEPT #1280, #2373 · V202

## Rôle

Une ligne par groupement. Un **hub** couvre un territoire ([`main.groupement_territoire`](main.groupement_territoire.md)). Un **grand réseau** rassemble des structures ([`main.groupement_structure`](main.groupement_structure.md)). Décision : [DS-ADR-005](../../adr/005-groupement-objet-de-l-entrepot.md).

Le périmètre se lit dans deux vues : [`main.groupement_departement`](main.groupement_departement.md) et [`main.groupement_perimetre_structure`](main.groupement_perimetre_structure.md).

## Identité et clés

- Clé primaire : `id`, repris de `min.groupement` (1 à 31)
- Clé unique : `nom`
- Clé étrangère : `structure_porteuse_id` → `main.structure_administrative.id`
- Référencée par : `min.utilisateur.groupement_id`
- Volumétrie : 31 lignes (17 hubs, 14 grands réseaux)

## Cycle de vie

- **Création** : par V202. `min.groupement` est conservée, sans être synchronisée, le temps que MIN et Nao basculent : aucun groupement ne doit être créé d'ici là.
- **Mise à jour et suppression** : par migration. MIN n'a que le droit de lecture.

## Liste des champs

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| `id` | entier | oui | Identifiant, identique à celui de `min.groupement` |
| `nom` | texte | oui | Nom du groupement |
| `type` | texte | oui | `hub` ou `grand_reseau` |
| `structure_porteuse_id` | entier | non | Structure porteuse du hub ou tête du réseau ; n'étend pas le périmètre de structures |
| `created_at` | horodatage | automatique | Date de création |
| `updated_at` | horodatage | automatique | Date de dernière modification |

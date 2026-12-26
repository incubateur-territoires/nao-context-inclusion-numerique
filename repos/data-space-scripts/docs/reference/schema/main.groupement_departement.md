# `main.groupement_departement` — Départements d'un hub (vue)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-12-01 · **Tickets** : SEPT #2373 · V202

## Rôle

Une ligne par hub et par département couvert : tous les départements de sa région, ou ceux qui lui sont attribués dans [`main.groupement_territoire`](main.groupement_territoire.md). Un grand réseau n'a aucune ligne. Vue de référence ([DS-ADR-005](../../adr/005-groupement-objet-de-l-entrepot.md)), calculée à chaque lecture.

## Identité et clés

- Clé logique : (`groupement_id`, `departement_code`)
- Volumétrie : 103 lignes (base locale, 2026-12-01)

## Liste des champs

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| `groupement_id` | entier | toujours rempli | Hub |
| `departement_code` | texte | toujours rempli | Code du département |

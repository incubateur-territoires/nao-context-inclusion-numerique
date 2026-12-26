# `main.groupement_perimetre_structure` — Structures visibles par un groupement (vue)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-12-01 · **Tickets** : SEPT #2372, #2373 · V202

## Rôle

Une ligne par groupement et par structure active de son périmètre : les structures rattachées et non détachées pour un grand réseau ([`main.groupement_structure`](main.groupement_structure.md)), celles dont l'adresse est sur le territoire pour un hub ([`main.groupement_departement`](main.groupement_departement.md)). Vue de référence ([DS-ADR-005](../../adr/005-groupement-objet-de-l-entrepot.md)).

Une structure sans adresse n'est dans le périmètre d'aucun hub.

## Identité et clés

- Clé logique : (`groupement_id`, `structure_administrative_id`)
- Une structure peut relever de plusieurs hubs, et d'un grand réseau en plus

## Liste des champs

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| `groupement_id` | entier | toujours rempli | Groupement |
| `structure_administrative_id` | entier | toujours rempli | Structure du périmètre |

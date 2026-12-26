# `main.conseiller_numerique_en_poste` — Personnes conseillères numériques en poste (vue)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-11-03 · **Tickets** : V198

## Rôle

Liste des personnes **actuellement** conseillères numériques. C'est l'**unique définition** de cette notion dans l'entrepôt ([DS-ADR-004](../../adr/004-valeur-derivee-calculee-jamais-stockee.md)) : une personne y figure si elle a une affectation [`main.personne_affectations_emploi`](main.personne_affectations_emploi.md) de source `idposte` **active**. L'activité de l'affectation est pilotée par la seule date de rupture du contrat, la date de fin prévue est ignorée.

Consommateurs : [`main.personne_visibilite_carto`](main.personne_visibilite_carto.md) (`est_cn`, libellé « Conseiller Numerique »), `min.personne_enrichie` (`est_actuellement_conseiller_numerique`) et [`main.lieu_dispositifs`](main.lieu_dispositifs.md) (label de lieu). La même règle est appliquée par la Coop ; il lui est recommandé de lire cette vue.

À ne pas confondre avec l'identifiant CoNum (`main.personne.conseiller_numerique_id`, `cn_pg_id`), jamais effacé, qui signifie « a été ou est conseiller » (`a_ete_cn` dans `main.personne_visibilite_carto`).

## Identité et clés

- Clé primaire : aucune (vue). `personne_id` est unique par construction
- Clés étrangères (logiques) : `personne_id` → `main.personne.id`
- Volumétrie indicative : ~2 300 personnes (base dev au 2026-11-03)

## Cycle de vie

Une personne entre dans la vue à la réception d'un contrat actif par le fichier Conseiller numérique, et en sort à la réception de la rupture. Ce fichier est reçu environ toutes les deux semaines (DAG idposte).

## Liste des champs

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| `personne_id` | entier | toujours rempli | Personne conseillère numérique en poste |

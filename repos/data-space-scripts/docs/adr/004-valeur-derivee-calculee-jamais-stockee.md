# ADR-004 : Une valeur dérivée se calcule dans une vue de référence, elle n'est jamais stockée au registre

**Date** : 2026-11-03
**Statut** : Accepté
**Décideurs** : responsable data de l'entrepôt
**Périmètre** : transverse — dataspace (vues de référence), MIN (lecture), Coop (lecture recommandée)
**Tickets / MR** : V196, V197, V198

## Contexte

Le label de lieu « Conseillers numériques » a disparu de **tous** les lieux fin octobre 2026 : logo absent des fiches de la cartographie, filtre vide, compteur de MIN à 0. Ce label n'est pas une saisie : il **découle** du fait qu'un conseiller numérique en poste exerce sur le lieu. La Coop le calculait à son export, et il ne nous parvenait que par le fichier national. Il a été perdu en deux temps, sans qu'aucune règle ne change :

- V162 (09/09/2026) : `api.carto` ne lit plus que le registre `main.lieu_inclusion`, qui ne porte pas la valeur calculée ;
- !1042 (27/10/2026) : l'ingestion lit le fichier national **hors Coop** ; le dernier fichier complet (26/10) comptait 7 237 lieux Coop labellisés.

L'enquête a montré une seconde dette, de même nature : la règle « une personne est conseillère numérique en poste » était écrite **trois fois** (vue `min.personne_enrichie`, vue `main.personne_visibilite_carto`, code de la Coop), et le label de lieu **deux fois** (export Coop, V197). L'une de ces copies, `est_cn`, avait d'ailleurs divergé : elle signifiait « a été ou est conseiller » et publiait 121 anciens conseillers comme conseillers (corrigé par V196).

Le registre, lui, ne porte que des valeurs **déclarées** : la Coop s'interdit d'écrire `dispositif_programmes_nationaux` (« ce que la coop ne sait pas dire, elle ne l'écrase pas »), et [DS-ADR-002](002-registre-lieux-fait-foi.md) réserve l'écriture aux applications.

## Décision

**Une valeur qui se déduit d'autres données de l'entrepôt est calculée par une vue de référence unique du schéma `main`, et lue par tous les consommateurs. Elle n'est jamais recopiée dans une table, et en particulier pas dans `main.lieu_inclusion`.**

Première application (V198) :

- `main.conseiller_numerique_en_poste` : **la** définition de « personne conseillère numérique en poste » (affectation `idposte` active). Lue par `main.personne_visibilite_carto` et `min.personne_enrichie`.
- `main.lieu_dispositifs` : les dispositifs d'un lieu, **déclarés + dérivés**. Le label « Conseillers numériques » y est ajouté selon deux drapeaux, qui portent le même fait, filtré ou non par le choix de visibilité des personnes :
  - `dispositifs_publics` : au moins un conseiller en poste **affiché** sur la carte. Lu par `api.carto` et l'open data, car un conseiller masqué ne doit pas être révélé par le label de son lieu ;
  - `dispositifs_internes` : au moins un conseiller en poste en activité sur le lieu, masqué ou non. Lu par MIN, outil interne.

## Alternatives envisagées

- **Stocker le label dans le registre**, écrit par un traitement planifié : il faudrait un écrivain qui n'est pas une application, ce qui contredit DS-ADR-002. La valeur serait périmée entre deux passages, alors que les affectations Coop changent en temps réel. Il faudrait aussi une exception dans `main.lieu_divergences_coop`, qui compare cette colonne à la Coop. Enfin, on ne distinguerait plus ce qu'un acteur a déclaré de ce que nous avons déduit.
- **Calculer dans chaque vue publiée** (V197) : corrige la carte, mais laisse MIN aveugle et duplique la règle à chaque nouveau consommateur.
- **Laisser chaque application calculer** (situation antérieure) : c'est ce qui a produit trois définitions et une divergence silencieuse.

## Conséquences

- Pour qu'un nouveau consommateur obtienne une valeur dérivée, il lit la vue de référence. On ne recopie pas la règle.
- MIN doit lire `main.lieu_dispositifs.dispositifs_internes` au lieu de `main.lieu_inclusion.dispositif_programmes_nationaux` partout où il veut le label (compteurs, fiche lieu, tableau de bord), et retirer son propre recalcul.
- Coût mesuré : une vue de référence se recalcule à chaque lecture. `api.carto` passe d'environ 2,0 à 2,5 s pour la vue complète, parce que la vue des médiateurs est évaluée deux fois. La lecture d'un lieu dans `main.lieu_dispositifs` prend environ 50 ms, celle d'un département environ 0,4 s (base dev, 03/11/2026).
- Il est recommandé à la Coop de lire `main.conseiller_numerique_en_poste` plutôt que sa propre requête : sans cela, une définition reste dupliquée hors de l'entrepôt.
- **Signal de réexamen** : si le coût de lecture devient bloquant pour un consommateur, on matérialise la vue de référence (vue matérialisée rafraîchie, ou table de cache). Ce n'est pas une colonne du registre, et la vue reste l'unique définition.

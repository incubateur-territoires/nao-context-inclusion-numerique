# Aidants Connect — vue métier

> Version non-technique de [`aidants-connect.md`](aidants-connect.md).
> Pour les détails d'implémentation, voir la documentation technique.

## En quelques mots

**Aidants Connect** est le dispositif national qui habilite des aidants à accompagner les usagers dans leurs démarches administratives en ligne. L'entrepôt en reprend chaque jour les **structures habilitées**, les **aidants**, le lien entre les deux, et le nombre d'accompagnements réalisés chaque mois.

Aidants Connect ne crée jamais de lieu d'inclusion : une structure Aidants Connect est un **employeur**, pas un lieu affiché sur la carte. Un aidant n'apparaît sur la carte que s'il a aussi un compte Coop (voir le [guide support](../regles/cycle-de-vie-lieux-personnes-support.md)).

## Quelles données ramenées ?

- **Structures habilitées** : identifiant, SIRET, adresse, statut d'activité, nombre de mandats.
- **Aidants** : nom, prénom, profession, formation, rôle de référent, nombre d'accompagnements.
- **Liens aidant ↔ structure** : actifs ou inactifs.
- **Accompagnements mensuels** : nombre d'accompagnements par aidant et par mois, consolidé au fil des imports.

## D'où viennent les données ?

L'API d'Aidants Connect (aidantsconnect.beta.gouv.fr) est interrogée chaque jour à 5 h, via la chaîne de validation automatisée. Les structures et les aidants sont téléchargés en entier ; seuls les aidants modifiés depuis le dernier import sont ensuite mis à jour dans l'entrepôt.

Les structures sont complétées avec la base SIRENE (données administratives) et la Base Adresse Nationale (adresse exacte).

## Règles métier importantes

### Un aidant désactivé garde sa fiche

Quand un aidant est désactivé dans Aidants Connect, seul son lien avec la structure devient inactif : la fiche de la personne n'est pas marquée comme supprimée. Elle peut en effet exercer aussi par ailleurs, dans la Coop ou comme conseiller numérique.

Une structure désactivée, elle, est marquée comme supprimée dans l'entrepôt.

### Une structure n'est créée que si elle sert

Une structure encore inconnue de l'entrepôt n'y entre pas si elle n'a ni mandat ni aidant rattaché. Cela évite d'accumuler des fiches vides. Une structure sans nom n'est jamais reprise.

### Le code postal localise la structure

Le code commune fourni par l'API n'est pas fiable : il contient des valeurs par défaut et des incohérences avec la ville. L'adresse est donc recherchée dans la Base Adresse Nationale à l'aide du **code postal**, remis au format à 5 chiffres, ce qui évite de confondre deux communes homonymes.

### Le label France Services n'est pas repris sur la structure

L'information est présente dans l'API, mais elle décrit un lieu et n'est plus enregistrée sur la structure employeuse. Le label d'un lieu vient du fichier national de la cartographie.

## Questions ouvertes côté métier

- **Périmètre de l'API** (Q10) : renvoie-t-elle toutes les structures, désactivées comprises, ou seulement les structures actives ?
- **Code commune peu fiable** (Q12) : est-ce à corriger côté Aidants Connect ?
- **Date de désactivation d'une structure** (Q13) : faut-il garder la date fournie par l'API, ou la date à laquelle l'entrepôt a reçu l'information ?

Contexte complet : [`questions-metier-en-cours.md`](../../chantiers/questions-metier/questions-metier-en-cours.md).

## Pour aller plus loin

- **Documentation technique** : [`aidants-connect.md`](aidants-connect.md)
- **Historique fonctionnel** : [`CHANGELOG-metier.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/CHANGELOG-metier.md)

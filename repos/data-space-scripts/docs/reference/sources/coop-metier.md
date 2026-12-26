# Coop — Vue métier

> Version non-technique de [`coop.md`](coop.md). Pour les détails d'implémentation, voir la documentation technique.

## En quelques mots

La Coop de la médiation numérique est l'outil de travail quotidien des médiateurs : ils y décrivent leurs lieux d'activité et leur profil, et y enregistrent leurs accompagnements.

**Depuis le 15 octobre 2026, l'entrepôt n'importe plus rien de la Coop.** Il n'y a plus de chargement quotidien ni d'appel à l'API de la Coop. Les deux outils partagent la même base de données : la Coop écrit elle-même ses lieux et ses médiateurs dans l'entrepôt, et l'entrepôt lit directement les données propres à la Coop. Une modification faite dans la Coop est donc visible immédiatement dans l'entrepôt, sans attendre la nuit.

## Quelles données, et comment arrivent-elles ?

| Donnée | Comment l'entrepôt l'obtient |
|---|---|
| **Lieux** | La Coop inscrit chaque modification dans le registre des lieux de l'entrepôt, en même temps que dans ses propres données. |
| **Personnes et emplois** | La Coop crée la fiche de la personne dans l'entrepôt quand elle en a besoin, et tient à jour ses emplois. Si la personne est déjà connue d'une autre source, elle est retrouvée par son email. |
| **Présence des médiateurs dans les lieux** | Lue directement dans la Coop. |
| **Coordonnées et visibilité des médiateurs** | Lues directement dans la Coop pour la carte. |
| **Activités (accompagnements)** | Lues directement dans la Coop. |
| **Nombre de médiateurs d'un lieu** | Calculé à la consultation, donc toujours à jour. |

## Règles métier importantes

### Le registre des lieux fait foi

La fiche de lieu de l'entrepôt est la référence : la Coop la lit, et plus aucun traitement ne la réaligne automatiquement sur les données de la Coop. Une correction faite dans MIN sur un lieu de la Coop est donc conservée ; le médiateur est prévenu de l'écart à sa prochaine ouverture du lieu.

### Confidentialité des médiateurs

Le choix de visibilité d'un médiateur est lu directement dans la Coop : s'il a choisi d'être masqué, il n'apparaît pas sur la carte. Les conditions complètes d'affichage d'un lieu ou d'une personne sont dans le [guide support](../regles/cycle-de-vie-lieux-personnes-support.md).

### Une seule fiche par personne

Une personne peut être connue à la fois de la Coop, du dispositif Conseiller numérique et d'Aidants Connect. L'entrepôt n'en garde qu'une fiche, qui porte l'identifiant de chaque système. En cas de doute, il ne fusionne pas.

### Les rôles et coordonnées recopiés peuvent être périmés

Depuis août 2026, les informations de la Coop recopiées sur la fiche personne (rôle de médiateur ou de coordinateur, coordonnées, visibilité) ne sont plus tenues à jour. La carte n'est pas concernée, car elle lit la Coop en direct. En revanche, MIN et les statistiques lisent encore ces copies pour certains affichages, et peuvent montrer une information dépassée.

## Contrôle quotidien

Chaque matin à 8 h, une vérification en lecture seule s'assure que les lieux de la Coop et le registre concordent. Elle recherche trois situations qui ne devraient jamais arriver :

1. un lieu actif de la Coop absent du registre ;
2. une fiche du registre qui renvoie à un lieu disparu de la Coop ;
3. une fiche supprimée du registre alors que le lieu reste actif dans la Coop, sans qu'aucune décision de MIN l'explique.

Elle ne corrige rien : elle publie son verdict sur le canal de l'équipe data, qui instruit les écarts avec l'équipe Coop. Une suppression ou une correction décidée dans MIN n'est pas signalée. Les trois compteurs étaient à zéro le 27 octobre 2026, sur 12 850 lieux actifs de la Coop.

## Pour aller plus loin

- **Règles détaillées** : [guide support](../regles/cycle-de-vie-lieux-personnes-support.md) (sans jargon) et [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) (technique).
- **Documentation technique** : [`coop.md`](coop.md), qui conserve la mémoire de l'ancien import.
- **Historique fonctionnel** : [`CHANGELOG-metier.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/CHANGELOG-metier.md).

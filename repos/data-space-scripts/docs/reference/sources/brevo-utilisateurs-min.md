# Brevo — utilisateurs de MIN (flux sortant)

Le DAG `brevo-utilisateurs-min` met à jour chaque nuit à 1h (heure de Paris) la liste Brevo
des utilisateurs de MIN (#63 en prod), à partir de l'export MIN. Il remplace l'import
manuel. L'entrepôt ne stocke rien.

| | |
|---|---|
| Source | Route MIN `/api/export/brevo-utilisateurs-min`, protégée par secret. Mêmes calculs que l'export `utilisateurs-gouvernances-csv`, sans téléphone, SIRET ni territoires |
| Logique | `etl/core/brevo_min.py` (testée dans `tests-unitaires/brevo_min/`) |
| Client Brevo | `etl/extract/connectors/brevo.py` |

## Fonctionnement

Une seule tâche, pour que les contacts ne passent jamais par XCom. Les logs ne contiennent
que des compteurs.

1. Récupère l'export et vérifie ses colonnes : un export de forme différente arrête le run.
2. Transforme chaque compte en attributs Brevo (tableau ci-dessous).
3. Compare à la liste Brevo : contacts à importer, à retirer, en double.
4. S'arrête sans rien écrire si plus de `seuil_retrait_pct` (5 % par défaut) de la liste
   devrait être retirée.
5. Importe par lots de 1 000 en attendant la fin de chaque traitement Brevo, puis retire
   de la liste les contacts sans compte MIN. Avec le paramètre `simulation`, rien n'est écrit.

## Attributs

Les valeurs sont reprises telles que l'export les renvoie, sauf `~` (valeur absente), qui
devient vide pour toutes les colonnes autres que le prénom et le nom.

| Attribut Brevo | Colonne de l'export | Transformation |
|---|---|---|
| `EMAIL` | Adresse électronique | Espaces retirés |
| `FIRSTNAME` | Prénom | Aucune (`~` et vide compris) |
| `LASTNAME` | Nom | Aucune (`~` et vide compris) |
| `MIN_ROLE_USER` | Rôle | Slug : `Gestionnaire région` → `gestionnaire_region` |
| `ROLEFNE` | Rôle, Rôle gouvernance, Statut de la structure | Voir ci-dessous |
| `STRUCTURE` | Structure | — |
| `MIN_DEPARTEMENT` | Département | — |
| `MIN_REGION` | Région | — (un département sans région arrête le run) |
| `MIN_STATUT` | Statut | — (`Activé`, `En attente`) |
| `MIN_DERNIERECONNEXION` | Dernière connexion | `JJ/MM/AAAA` → `AAAA-MM-JJ` |

| Rôle | Gouvernance | `ROLEFNE` |
|---|---|---|
| Gestionnaire département | — | Préfecture département |
| Gestionnaire région | — | Préfecture de région |
| Gestionnaire structure | coporteur | Coporteur |
| Gestionnaire structure | membre, structure validée | Membre |
| Gestionnaire structure | membre, structure candidate | Candidat |
| Gestionnaire structure | sans gouvernance | Structure |
| Administrateur dispositif, gestionnaire groupement | — | vide |

`MIN_ROLE_USER` et `ROLEFNE` sont des attributs de type catégorie : chaque valeur envoyée
doit exister dans les catégories de l'attribut dans Brevo, sinon elle est ignorée sans erreur.

## Compte partagé avec la Coop

- La synchro Coop passe après (2h) : sur un contact commun, ses prénoms et noms l'emportent.
- Un compte supprimé dans MIN est retiré de la liste, jamais supprimé des contacts Brevo.
- Deux comptes MIN avec le même e-mail ne sont pas envoyés, et sont signalés dans les logs.

## Variables Airflow

| Variable | Valeur |
|---|---|
| `MIN_EXPORT_BREVO_URL` | Adresse complète de la route MIN |
| `MIN_EXPORT_BREVO_SECRET` | Même valeur que `EXPORT_BREVO_SECRET` côté MIN |
| `BREVO_API_KEY` | Clé API Brevo dédiée à l'entrepôt |
| `BREVO_LISTE_ID` | `63` en prod |

## Exploitation

- **Mise en service** : variables posées, DAG en pause, un run manuel avec `simulation`
  pour lire le bilan, puis réactivation du DAG.
- **`RetraitMassif`** : l'export MIN est probablement incomplet, le vérifier avant de relancer.
- **`ExportMinInvalide`** : l'export a changé de forme, aligner la route MIN et `etl/core/brevo_min.py`.
- **`TraitementBrevoEchoue`** : un import n'a pas abouti chez Brevo, le numéro de traitement est dans l'erreur.
- **401 de Brevo** : clé invalide, ou adresse IP de l'Airflow non autorisée dans le compte.

"""Core notification : contenu des messages Mattermost des DAGs.

Functional core (docs/architecture/architecture-code-fcis.md) : aucune I/O.
Les shells (mattermost_notifier.py, ci-cd-dag.py) lisent le contexte Airflow,
appellent ces fonctions et postent le résultat.

Le contrat exact est fixé par tests-unitaires/notification/.
"""

from typing import Any

# Au-delà, le message noie le canal : le détail reste dans les logs Airflow.
LONGUEUR_MAX_EXCEPTION = 800


def resumer_exception(
    exception: BaseException | str | None,
    longueur_max: int = LONGUEUR_MAX_EXCEPTION,
) -> str | None:
    """Ligne Markdown donnant la raison d'un échec de tâche, ou None.

    La raison est mise en bloc de code (les messages contiennent des « → »,
    des « * » ou des « _ » que Markdown interpréterait) ; les ``` du message
    sont neutralisés pour ne pas fermer le bloc.
    """
    if exception is None:
        return None
    if isinstance(exception, BaseException):
        texte = f"{type(exception).__name__}: {exception}"
    else:
        texte = str(exception)
    texte = texte.strip().replace("```", "'''")
    if not texte:
        return None
    if len(texte) > longueur_max:
        texte = texte[: longueur_max - 1] + "…"
    return f"**Erreur :**\n```\n{texte}\n```"


def fusionner_conf_cible(
    conf_cible: dict[str, Any] | None, db_conn_id: str
) -> dict[str, Any]:
    """Conf transmise au DAG cible par l'orchestrateur CI/CD.

    `conf_cible` surcharge les params du DAG cible (ex. le seuil de la garde
    de volume idposte) ; `db_conn_id` est toujours imposé par l'orchestrateur,
    qui seul décide de la base visée (test puis prod).
    """
    if conf_cible is None:
        conf_cible = {}
    if not isinstance(conf_cible, dict):
        raise ValueError(
            f"conf_cible doit être un objet JSON, reçu {type(conf_cible).__name__}"
        )
    return {**conf_cible, "db_conn_id": db_conn_id}


def bilan_runs_cicd(
    dag_cible: str,
    etat_cible: str | None,
    url_cible: str | None,
    auto_deploy: bool,
    verdict: str | None,
    etat_prod: str | None,
    url_prod: str | None,
) -> str:
    """Bloc Markdown sur les runs déclenchés par l'orchestrateur CI/CD.

    Se fonde sur l'état réel des tâches de déclenchement, pas sur le verdict :
    un verdict OK ne dit rien du run prod, qui peut échouer ensuite (ex. garde
    de volume idposte, comparée à la base prod).
    """
    lignes = []
    if etat_cible == "failed":
        lien = f" ([run]({url_cible}))" if url_cible else ""
        lignes.append(
            f":x: **Run de test** : `{dag_cible}` en échec{lien} — la raison "
            "figure dans la notification de ce DAG ; évaluation non faite."
        )
    elif etat_cible == "upstream_failed":
        lignes.append(
            f":x: **Run de test** : `{dag_cible}` non lancé (restauration ou "
            "snapshot en échec)."
        )

    if auto_deploy:
        lien = f" ([run]({url_prod}))" if url_prod else ""
        if etat_prod == "success":
            lignes.append(
                f":rocket: **Déploiement prod** : `{dag_cible}` exécuté sur "
                f"`sonum-prod-db`{lien}."
            )
        elif etat_prod == "failed":
            lignes.append(
                f":x: **Déploiement prod** : `{dag_cible}` en échec sur "
                f"`sonum-prod-db`{lien} — la raison figure dans la notification "
                "de ce DAG."
            )
        elif verdict == "OK":
            lignes.append(
                f":warning: **Déploiement prod** : verdict OK mais run prod "
                f"non exécuté (état `{etat_prod}`), vérifier dans Airflow."
            )
        else:
            lignes.append(
                ":no_entry_sign: **Déploiement prod** : ignoré "
                "(verdict NOK ou évaluation non faite)."
            )
    return "\n\n".join(lignes)

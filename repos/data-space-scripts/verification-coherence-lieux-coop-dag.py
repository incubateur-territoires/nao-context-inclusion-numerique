"""DAG verification-coherence-lieux-coop — remplace coop-import (SEPT #2102).

Le registre des lieux fait foi : la coop double-écrit chaque modification de
lieu (coop.lieu_inclusion + main.lieu_inclusion, même transaction) et lit le
registre ; MIN modifie les lieux coop au registre seul. Plus rien n'écrit le
registre à la place de la coop : on lui fait confiance et on vérifie chaque jour,
en lecture seule, trois cas qui ne devraient jamais arriver (lieu coop vivant
absent du registre, inscription orpheline, inscription supprimée sous un lieu
coop vivant sans décision de MIN). Verdict OK / NOK sur Mattermost ;
un NOK fait aussi échouer la tâche. Rien n'est corrigé.

Retirés avec coop-import :
- le filet qui réalignait le registre sur coop.lieu_inclusion (#1724, #1950) ;
- le rafraîchissement du compteur mediateurs_en_activite (calculé à la lecture
  par les vues depuis V185) ;
- la capture brute des utilisateurs coop (/api/v1/utilisateurs), sans
  consommateur depuis V159 — tables source/staging.coop__utilisateurs à
  supprimer (SEPT #2114) ;
- le déclenchement du reset du cache carto (plus aucune écriture ici) ;
- la chaîne ci-cd-coop-import (restore, snapshots, déploiement) : une
  vérification en lecture seule n'a rien à déployer.
"""

import logging
from datetime import timedelta

import pendulum
import requests
from airflow import DAG
from airflow.exceptions import AirflowException
from airflow.models import Variable
from airflow.providers.postgres.hooks.postgres import PostgresHook
from airflow.providers.standard.operators.python import PythonOperator
from airflow.sdk import Param
from mattermost_notifier import MattermostNotifier

default_args = {
    "owner": "airflow",
    "depends_on_past": False,
    # Une vérification ne se rejoue pas : un NOK doit remonter tel quel.
    "retries": 0,
}


def _get_notifier():
    """Lazy init du notifier pour éviter Variable.get() au top-level."""
    if not hasattr(_get_notifier, "_instance"):
        _get_notifier._instance = MattermostNotifier(
            webhook_url=Variable.get("MATTERMOST_WEBHOOK_URI"),
            default_channel=Variable.get("MATTERMOST_NOTIFICATION_CHANNEL"),
        )
    return _get_notifier._instance


def dag_failure_callback(context):
    _get_notifier().notify(context, "DAG", "FAILURE")


def _publier(message):
    notifier = _get_notifier()
    response = requests.post(
        notifier.webhook_url,
        json={
            "text": message,
            "channel": notifier.default_channel,
            "username": notifier.username,
        },
        timeout=10,
    )
    if response.status_code != 200:
        raise AirflowException(f"Envoi Mattermost en échec : {response.text}")


def verifier_coherence_lieux_coop(**kwargs):
    """Constate les trois cas, publie le verdict, échoue sur NOK."""
    from etl.coherence_lieux_coop import message_mattermost
    from etl.coherence_lieux_coop import verifier_coherence

    db_conn_id = kwargs["params"]["db_conn_id"]
    conn = PostgresHook(postgres_conn_id=db_conn_id).get_conn()
    try:
        verification = verifier_coherence(conn)
    finally:
        conn.close()

    if verification is None:
        logging.info(
            "Schéma coop ou registre absent sur %s — rien à vérifier.", db_conn_id
        )
        return
    message = message_mattermost(verification, db_conn_id)
    logging.info(message)
    _publier(message)
    if not verification.est_coherente:
        raise AirflowException(
            "Cohérence des lieux Coop : NOK (détail sur Mattermost)."
        )


def tests_main(**kwargs):
    """Tests qualité mode warn (fiche 03) : exécute les invariants SQL de
    tests/quality/ sur la base cible du run. Jamais bloquant."""
    # Import lazy pour ne pas alourdir le parsing du DAG
    from etl.qualite_tests import executer_tests_qualite

    executer_tests_qualite(db_conn_id=kwargs["params"]["db_conn_id"])


with DAG(
    dag_id="verification-coherence-lieux-coop",
    default_args=default_args,
    description=(
        "Vérification quotidienne, en lecture seule, de la cohérence entre "
        "coop.lieu_inclusion et le registre main.lieu_inclusion (OK / NOK sur "
        "Mattermost). Le registre fait foi : rien n'est corrigé (#2102)."
    ),
    schedule="0 8 * * *",
    dagrun_timeout=timedelta(minutes=30),
    on_failure_callback=dag_failure_callback,
    start_date=pendulum.datetime(2026, 10, 15, tz="Europe/Paris"),
    catchup=False,
    params={
        "db_conn_id": Param(
            default="sonum-prod-db",
            type="string",
            enum=["sonum-test-db", "sonum-dev-db", "sonum-prod-db"],
            examples=["sonum-test-db", "sonum-dev-db", "sonum-prod-db"],
            title="Airflow DB connection id",
            description="Identifiant Airflow de la connexion à la base de données PostgreSQL.",
        ),
    },
    tags=["coop", "lieux", "verification"],
) as dag:
    verifier_task = PythonOperator(
        task_id="verifier_coherence_lieux_coop",
        python_callable=verifier_coherence_lieux_coop,
    )

    # Tests qualité (mode warn), repris de coop-import : branche indépendante.
    tests_main_task = PythonOperator(
        task_id="tests_main",
        python_callable=tests_main,
    )

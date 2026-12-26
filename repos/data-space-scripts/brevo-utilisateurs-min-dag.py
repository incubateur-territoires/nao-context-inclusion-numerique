"""DAG brevo-utilisateurs-min — synchronise les utilisateurs de MIN vers une liste Brevo (#63 en prod).

Une seule tâche, pour que les données personnelles ne passent jamais par XCom :
1. récupère l'export de MIN (/api/export/brevo-utilisateurs-min) et contrôle ses colonnes ;
2. transforme chaque ligne en attributs Brevo ;
3. lit la liste Brevo et calcule le plan : contacts à importer, à retirer, en double ;
4. refuse un retrait massif (export MIN probablement incomplet) ;
5. écrit dans Brevo, sauf si le run est lancé avec le paramètre « simulation » ;
6. attend la fin de chaque import (asynchrone chez Brevo) et échoue s'il n'aboutit pas.

Chaque nuit à 1h (heure de Paris), avant la synchro Brevo de la Coop (2h) : sur un
contact commun, le prénom et le nom de la Coop l'emportent sur le « ~ » de MIN.

Le compte Brevo est partagé avec la Coop : le prénom et le nom sont envoyés tels que
l'export les renvoie (« ~ » et vide compris). Un compte MIN supprimé est seulement
retiré de la liste : le contact reste dans Brevo, avec ses attributs.

Variables Airflow : MIN_EXPORT_BREVO_URL, MIN_EXPORT_BREVO_SECRET, BREVO_API_KEY,
BREVO_LISTE_ID (détail : docs/reference/sources/brevo-utilisateurs-min.md).

Données personnelles : rien dans les logs ni dans XCom, seulement des compteurs.
"""

import logging
from collections import Counter

import pendulum
import requests
from airflow import DAG
from airflow.sdk import Param
from airflow.sdk import task
from airflow.sdk import Variable
from etl.core.brevo_min import decouper
from etl.core.brevo_min import lire_export_min
from etl.core.brevo_min import plan_synchro
from etl.core.brevo_min import verifier_retraits
from etl.core.brevo_min import vers_attributs_brevo
from etl.extract.connectors.brevo import ClientBrevo

TAILLE_LOT_IMPORT = 1000
TAILLE_LOT_RETRAIT = 150


def _get_notifier():
    """Lazy init du notifier pour éviter Variable.get() au top-level."""
    if not hasattr(_get_notifier, "_instance"):
        from mattermost_notifier import MattermostNotifier

        _get_notifier._instance = MattermostNotifier(
            webhook_url=Variable.get("MATTERMOST_WEBHOOK_URI"),
            default_channel=Variable.get("MATTERMOST_NOTIFICATION_CHANNEL"),
        )
    return _get_notifier._instance


def dag_success_callback(context):
    _get_notifier().notify(context, "DAG", "SUCCESS")


def dag_failure_callback(context):
    _get_notifier().notify(context, "DAG", "FAILURE")


with DAG(
    "brevo-utilisateurs-min",
    default_args={"owner": "airflow", "depends_on_past": False, "retries": 1},
    description=(
        "Synchronise chaque nuit les utilisateurs de MIN vers la liste Brevo "
        "(simulation possible au lancement manuel)."
    ),
    schedule="0 1 * * *",
    start_date=pendulum.datetime(2026, 11, 1, tz="Europe/Paris"),
    catchup=False,
    max_active_runs=1,
    on_success_callback=dag_success_callback,
    on_failure_callback=dag_failure_callback,
    params={
        "simulation": Param(
            default=False,
            type="boolean",
            title="Simulation",
            description=(
                "Calcule et affiche le bilan sans rien écrire dans Brevo. "
                "Les runs planifiés écrivent (valeur par défaut)."
            ),
        ),
        "seuil_retrait_pct": Param(
            default=5,
            type="number",
            minimum=0,
            maximum=100,
            title="Seuil de retrait (%)",
            description=(
                "Au-delà de ce pourcentage de la liste à retirer, le run s'arrête "
                "sans rien écrire."
            ),
        ),
    },
    tags=["brevo", "min"],
) as dag:

    @task
    def mettre_a_jour_liste_brevo(**context):
        # Pas de return : les contacts sont des données personnelles, ils ne doivent pas finir en XCom.
        reponse = requests.get(
            Variable.get("MIN_EXPORT_BREVO_URL"),
            headers={
                "Authorization": f"Bearer {Variable.get('MIN_EXPORT_BREVO_SECRET')}"
            },
            timeout=60,
        )
        reponse.raise_for_status()
        reponse.encoding = "utf-8"
        lignes = lire_export_min(reponse.text)
        attributs = [vers_attributs_brevo(ligne) for ligne in lignes]

        logging.info("Export MIN : %d utilisateurs", len(lignes))
        for role, nombre in sorted(
            Counter(a["MIN_ROLE_USER"] for a in attributs).items()
        ):
            logging.info("  %s : %d", role, nombre)

        client = ClientBrevo(Variable.get("BREVO_API_KEY"))
        liste_id = int(Variable.get("BREVO_LISTE_ID"))
        contacts_liste = client.contacts_de_la_liste(liste_id)
        plan = plan_synchro(attributs, contacts_liste)

        logging.info("Liste Brevo %d : %d contacts", liste_id, len(contacts_liste))
        logging.info(
            "À importer : %d, dont %d nouveaux", len(plan.a_importer), plan.nouveaux
        )
        logging.info("À retirer de la liste : %d", len(plan.a_retirer))
        logging.info(
            "Écartés : %d comptes en double, %d sans e-mail",
            plan.comptes_ecartes_doublon,
            plan.comptes_ecartes_sans_email,
        )
        for attribut, nombre in plan.changements_par_attribut.items():
            logging.info("  %s modifié pour %d contacts", attribut, nombre)
        if plan.comptes_ecartes_doublon:
            logging.warning(
                "Des comptes MIN partagent un e-mail : ils ne sont pas envoyés."
            )

        verifier_retraits(
            len(contacts_liste),
            len(plan.a_retirer),
            float(context["params"]["seuil_retrait_pct"]),
        )

        if context["params"]["simulation"]:
            logging.info("Simulation : rien n'est écrit dans Brevo.")
            return

        for lot in decouper(plan.a_importer, TAILLE_LOT_IMPORT):
            process_id = client.importer(liste_id, lot)
            client.attendre_traitement(process_id)
            logging.info(
                "Import de %d contacts terminé (traitement Brevo %d)",
                len(lot),
                process_id,
            )
        for lot in decouper(plan.a_retirer, TAILLE_LOT_RETRAIT):
            client.retirer_de_la_liste(liste_id, lot)
            logging.info("Retrait de %d contacts de la liste", len(lot))

    mettre_a_jour_liste_brevo()

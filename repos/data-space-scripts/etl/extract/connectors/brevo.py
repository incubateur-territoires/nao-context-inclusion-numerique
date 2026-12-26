"""Client minimal de l'API Brevo (contacts et listes).

Mêmes appels que la synchro de la Coop, qui partage le compte Brevo :
lecture paginée d'une liste, import par lots, retrait d'une liste.
Au plus 10 appels par seconde, comme la Coop.
"""

import time
from typing import Any

import requests

API_BREVO = "https://api.brevo.com/v3"
TAILLE_PAGE_LISTE = 500
PAUSE_ENTRE_APPELS = 0.11

# Réponse de Brevo quand les contacts ne sont déjà plus dans la liste : pas une erreur.
CONTACTS_ABSENTS_DE_LA_LISTE = "Contact already removed from list and/or does not exist"

# Un import Brevo est asynchrone : il passe par ces statuts avant « completed ».
STATUTS_EN_COURS = ("queued", "in_process")
DELAI_MAX_TRAITEMENT = 900
INTERVALLE_SUIVI_TRAITEMENT = 10

# Messages Brevo qu'on peut journaliser sans risque de donnée personnelle
# (les autres peuvent citer un e-mail : seul le code d'erreur est repris).
STATUTS_AVEC_MESSAGE = (401, 403)


class TraitementBrevoEchoue(Exception):
    """Un import n'a pas abouti chez Brevo : des contacts n'ont peut-être pas été mis à jour."""


class ClientBrevo:
    def __init__(self, cle_api: str, session: Any = None, timeout: int = 60):
        self._session = session or requests.Session()
        self._entetes = {"api-key": cle_api, "Content-Type": "application/json"}
        self._timeout = timeout

    def contacts_de_la_liste(self, liste_id: int) -> list[dict[str, Any]]:
        """Tous les contacts de la liste (e-mail et attributs), page par page."""
        contacts: list[dict[str, Any]] = []
        offset = 0
        while True:
            reponse = self._appeler(
                "GET",
                f"/contacts/lists/{liste_id}/contacts",
                params={"limit": TAILLE_PAGE_LISTE, "offset": offset, "sort": "asc"},
            )
            page = reponse.json().get("contacts", [])
            contacts.extend(page)
            if len(page) < TAILLE_PAGE_LISTE:
                return contacts
            offset += TAILLE_PAGE_LISTE

    def importer(self, liste_id: int, contacts: list[dict[str, Any]]) -> int:
        """Crée ou met à jour les contacts et les ajoute à la liste. Renvoie l'id du traitement Brevo.

        emptyContactsAttributes : une valeur vide envoyée efface l'attribut ; un attribut
        absent du contact n'est pas modifié.
        """
        reponse = self._appeler(
            "POST",
            "/contacts/import",
            json={
                "jsonBody": contacts,
                "listIds": [liste_id],
                "updateExistingContacts": True,
                "emptyContactsAttributes": True,
                "disableNotification": True,
            },
        )
        return int(reponse.json()["processId"])

    def attendre_traitement(self, process_id: int) -> None:
        """Attend la fin d'un import : l'appel d'import ne dit pas s'il a réussi."""
        debut = time.monotonic()
        while True:
            statut = str(
                self._appeler("GET", f"/processes/{process_id}").json().get("status")
            )
            if statut == "completed":
                return
            if statut not in STATUTS_EN_COURS:
                raise TraitementBrevoEchoue(
                    f"Traitement Brevo {process_id} terminé avec le statut « {statut} »"
                )
            if time.monotonic() - debut > DELAI_MAX_TRAITEMENT:
                raise TraitementBrevoEchoue(
                    f"Traitement Brevo {process_id} toujours « {statut} » "
                    f"après {DELAI_MAX_TRAITEMENT} s"
                )
            time.sleep(INTERVALLE_SUIVI_TRAITEMENT)

    def retirer_de_la_liste(self, liste_id: int, emails: list[str]) -> None:
        """Retire les contacts de la liste, sans les supprimer des contacts Brevo."""
        try:
            self._appeler(
                "POST",
                f"/contacts/lists/{liste_id}/contacts/remove",
                json={"emails": emails},
            )
        except requests.HTTPError as erreur:
            if not _deja_absents(erreur.response):
                raise

    def _appeler(self, methode: str, chemin: str, **kwargs: Any) -> Any:
        time.sleep(PAUSE_ENTRE_APPELS)
        reponse = self._session.request(
            methode,
            f"{API_BREVO}{chemin}",
            headers=self._entetes,
            timeout=self._timeout,
            **kwargs,
        )
        if reponse.status_code >= 400:
            raise requests.HTTPError(
                f"Brevo {reponse.status_code} sur {methode} {chemin} : {_resumer_erreur(reponse)}",
                response=reponse,
            )
        return reponse


def _resumer_erreur(reponse: Any) -> str:
    try:
        corps = reponse.json()
    except ValueError:
        return "réponse illisible"
    code = corps.get("code", "sans code")
    if reponse.status_code in STATUTS_AVEC_MESSAGE and corps.get("message"):
        return f"{code} ({corps['message']})"
    return str(code)


def _deja_absents(reponse: Any) -> bool:
    if reponse is None:
        return False
    if reponse.status_code == 404:
        return True
    if reponse.status_code != 400:
        return False
    try:
        return reponse.json().get("message") == CONTACTS_ABSENTS_DE_LA_LISTE
    except ValueError:
        return False

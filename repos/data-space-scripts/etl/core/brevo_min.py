"""Synchronisation des utilisateurs de MIN vers la liste Brevo #63 : logique pure.

Source : route MIN /api/export/brevo-utilisateurs-min (CSV, mêmes calculs que
l'export utilisateurs-gouvernances-csv, sans téléphone, SIRET ni territoires).
Chaque ligne est transformée en attributs Brevo : l'export n'est jamais envoyé brut.
"""

import csv
import io
import unicodedata
from collections import Counter
from dataclasses import dataclass
from dataclasses import field
from datetime import datetime
from typing import Any

COLONNES_EXPORT_MIN = (
    "Nom",
    "Prénom",
    "Adresse électronique",
    "Rôle",
    "Structure",
    "Département",
    "Région",
    "Statut",
    "Dernière connexion",
    "Statut de la structure",
    "Rôle gouvernance",
)

ATTRIBUTS_BREVO = (
    "EMAIL",
    "FIRSTNAME",
    "LASTNAME",
    "MIN_ROLE_USER",
    "ROLEFNE",
    "STRUCTURE",
    "MIN_DEPARTEMENT",
    "MIN_REGION",
    "MIN_STATUT",
    "MIN_DERNIERECONNEXION",
)


class ExportMinInvalide(ValueError):
    """L'export ne respecte pas le contrat attendu : rien ne doit partir vers Brevo."""


def lire_export_min(texte: str) -> list[dict[str, str]]:
    """CSV de l'export MIN → une ligne par utilisateur (dict colonne → valeur).

    Les messages d'erreur ne citent aucune valeur : pas de donnée personnelle dans les logs.
    """
    lecteur = csv.DictReader(io.StringIO(texte.removeprefix("\ufeff")))
    entetes = tuple(lecteur.fieldnames or ())
    if entetes != COLONNES_EXPORT_MIN:
        raise ExportMinInvalide(f"Colonnes inattendues : {entetes}")

    lignes = list(lecteur)
    for numero, ligne in enumerate(lignes, start=2):
        if None in ligne or None in ligne.values():
            raise ExportMinInvalide(f"Ligne {numero} : nombre de colonnes incorrect")
    return lignes


def vers_attributs_brevo(ligne: dict[str, str]) -> dict[str, str]:
    """Ligne de l'export MIN → attributs Brevo.

    Toute cellule égale à « ~ » (valeur absente côté MIN) devient vide avant transformation,
    sauf le prénom et le nom : l'import manuel envoyait « ~ » et les contacts Brevo existants
    le portent.
    Les autres valeurs sont reprises telles que l'export les renvoie.
    """
    valeurs = {
        colonne: "" if valeur == "~" else valeur for colonne, valeur in ligne.items()
    }

    # L'export MIN tire département et région de la même fiche : l'un sans l'autre
    # signale un changement de l'export, à examiner plutôt qu'à corriger en silence.
    if valeurs["Département"] and not valeurs["Région"]:
        raise ExportMinInvalide(
            "Département renseigné sans région : cas non prévu par l'export MIN"
        )

    return {
        "EMAIL": valeurs["Adresse électronique"].strip(),
        "FIRSTNAME": ligne["Prénom"],
        "LASTNAME": ligne["Nom"],
        "MIN_ROLE_USER": slug_role(valeurs["Rôle"]),
        "ROLEFNE": role_fne(
            valeurs["Rôle"],
            valeurs["Rôle gouvernance"],
            valeurs["Statut de la structure"],
        ),
        "STRUCTURE": valeurs["Structure"],
        "MIN_DEPARTEMENT": valeurs["Département"],
        "MIN_REGION": valeurs["Région"],
        "MIN_STATUT": valeurs["Statut"],
        "MIN_DERNIERECONNEXION": date_iso(valeurs["Dernière connexion"]),
    }


def slug_role(role: str) -> str:
    """« Gestionnaire région » → « gestionnaire_region » : minuscules, sans accents, espaces → _."""
    sans_accents = (
        unicodedata.normalize("NFKD", role).encode("ascii", "ignore").decode()
    )
    return "_".join(sans_accents.lower().split())


def role_fne(role: str, role_gouvernance: str, statut_structure: str) -> str:
    """Rôle structure du dashboard. Vide pour les administrateurs et les gestionnaires groupement."""
    if role == "Gestionnaire département":
        return "Préfecture département"
    if role == "Gestionnaire région":
        return "Préfecture de région"
    if role != "Gestionnaire structure":
        return ""
    # Coporteur candidat : aucun cas à ce jour, Coporteur retenu par défaut
    if role_gouvernance == "coporteur":
        return "Coporteur"
    if role_gouvernance == "membre":
        return "Candidat" if statut_structure == "candidate" else "Membre"
    return "Structure"


def date_iso(date_francaise: str) -> str:
    """« 05/08/2026 » → « 2026-08-05 » ; tout autre format → vide."""
    try:
        return datetime.strptime(date_francaise, "%d/%m/%Y").date().isoformat()
    except ValueError:
        return ""


# --- Envoi vers Brevo -------------------------------------------------------


class RetraitMassif(Exception):
    """Trop de contacts à retirer : l'export MIN est sans doute incomplet, rien n'est écrit."""


@dataclass(frozen=True)
class PlanSynchro:
    """Ce que la synchro va écrire dans Brevo. Les compteurs ne contiennent aucune donnée personnelle."""

    a_importer: list[dict[str, Any]]
    a_retirer: list[str]
    nouveaux: int
    comptes_ecartes_doublon: int
    comptes_ecartes_sans_email: int
    changements_par_attribut: dict[str, int] = field(default_factory=dict)


def contact_brevo(attributs: dict[str, str]) -> dict[str, Any]:
    """Attributs Brevo → contact au format de l'import Brevo, valeurs envoyées telles quelles.

    MIN_ROLE_USER et ROLEFNE sont des attributs Brevo de type catégorie : le libellé est
    envoyé en texte, vide pour effacer.
    """
    return {
        "email": attributs["EMAIL"],
        "attributes": {
            cle: valeur for cle, valeur in attributs.items() if cle != "EMAIL"
        },
    }


def plan_synchro(
    attributs_min: list[dict[str, str]], contacts_liste: list[dict[str, Any]]
) -> PlanSynchro:
    """Compare MIN à la liste Brevo, e-mails comparés sans tenir compte de la casse.

    - à importer : tous les comptes MIN, sauf ceux sans e-mail ou en double ;
    - en double : deux comptes MIN pour un seul contact Brevo, on n'en envoie aucun ;
    - à retirer : contacts de la liste sans compte MIN (compte supprimé, e-mail changé).
    """
    occurrences = Counter(a["EMAIL"].lower() for a in attributs_min if a["EMAIL"])
    actuels = {
        str(c["email"]).lower(): c.get("attributes") or {}
        for c in contacts_liste
        if c.get("email")
    }

    a_importer = []
    changements: Counter[str] = Counter()
    for attributs in attributs_min:
        email = attributs["EMAIL"].lower()
        if not email or occurrences[email] > 1:
            continue
        contact = contact_brevo(attributs)
        a_importer.append(contact)
        if email in actuels:
            for cle, valeur in contact["attributes"].items():
                if _normaliser(valeur) != _normaliser(actuels[email].get(cle)):
                    changements[cle] += 1

    emails_min = set(occurrences)
    return PlanSynchro(
        a_importer=a_importer,
        a_retirer=[
            str(c["email"])
            for c in contacts_liste
            if c.get("email") and str(c["email"]).lower() not in emails_min
        ],
        nouveaux=sum(1 for c in a_importer if c["email"].lower() not in actuels),
        comptes_ecartes_doublon=sum(n for n in occurrences.values() if n > 1),
        comptes_ecartes_sans_email=sum(1 for a in attributs_min if not a["EMAIL"]),
        changements_par_attribut=dict(sorted(changements.items())),
    )


def verifier_retraits(nb_liste: int, nb_a_retirer: int, seuil_pct: float) -> None:
    """Refuse un retrait massif : un export MIN incomplet ne doit pas vider la liste."""
    if nb_liste and nb_a_retirer * 100 / nb_liste > seuil_pct:
        raise RetraitMassif(
            f"{nb_a_retirer} contacts à retirer sur {nb_liste} "
            f"({nb_a_retirer * 100 / nb_liste:.1f} %, seuil {seuil_pct} %) : rien n'est écrit"
        )


def decouper(elements: list[Any], taille: int) -> list[list[Any]]:
    """Découpe en lots de `taille` éléments au plus (limites de l'API Brevo)."""
    return [elements[i : i + taille] for i in range(0, len(elements), taille)]


def _normaliser(valeur: Any) -> str:
    """Rend comparables une valeur envoyée et la valeur lue dans Brevo (absente = vide)."""
    return "" if valeur is None else str(valeur)

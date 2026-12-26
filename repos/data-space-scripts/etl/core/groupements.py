"""Lecture des fichiers de groupements (SEPT #2373) — fonctions pures, sans base.

Trois fichiers :
  - hubs : un hub par ligne, avec une région OU un ou deux départements ;
  - grands réseaux : un établissement (SIRET) par ligne, avec son réseau ;
  - candidats : structures à rattacher, validées par oui / non.

Chaque lecteur renvoie (lignes valides, erreurs). Une erreur désigne la ligne du
fichier, jamais une personne.
"""

import re
from dataclasses import dataclass

TYPE_HUB = "hub"
TYPE_RESEAU = "grand_reseau"


@dataclass(frozen=True)
class Territoire:
    groupement: str
    region: str | None
    departement: str | None


@dataclass(frozen=True)
class LigneReseau:
    numero: int
    id_pg: int | None
    siret: str
    reseau: str


@dataclass(frozen=True)
class Candidat:
    numero: int
    structure_id: int
    siret: str | None
    groupement_id: int
    groupement: str


def normaliser_siret(valeur: str | None) -> str | None:
    """Retire espaces et apostrophe de tableur. None si vide, la valeur telle quelle sinon."""
    siret = re.sub(r"[\s']", "", valeur or "")
    return siret or None


def lire_reponse(valeur: str | None) -> str:
    """« oui », « non », « » (vide) ; lève ValueError pour le reste."""
    reponse = (valeur or "").strip().lower()
    if reponse in ("", "oui", "non"):
        return reponse
    raise ValueError(f"réponse illisible : {valeur!r} (attendu : oui, non ou vide)")


def lire_hubs(lignes: list[dict]) -> tuple[list[Territoire], list[str]]:
    territoires, erreurs = [], []
    vus: set[str] = set()
    for numero, ligne in enumerate(lignes, start=2):
        nom = (ligne["name"] or "").strip()
        region = (ligne["region_names[0]"] or "").strip()
        departements = [
            code
            for cle in ("departements[0]", "departements[1]")
            if (code := (ligne[cle] or "").strip())
        ]
        if not nom:
            erreurs.append(f"hubs, ligne {numero} : nom vide")
        elif nom in vus:
            erreurs.append(f"hubs, ligne {numero} : « {nom} » en double")
        elif bool(region) == bool(departements):
            erreurs.append(
                f"hubs, ligne {numero} : « {nom} » doit avoir une région ou des départements"
            )
        elif region:
            territoires.append(Territoire(nom, region, None))
        else:
            territoires.extend(Territoire(nom, None, code) for code in departements)
        vus.add(nom)
    return territoires, erreurs


def lire_reseaux(lignes: list[dict]) -> tuple[list[LigneReseau], list[str]]:
    valides, erreurs = [], []
    reseau_du_siret: dict[str, str] = {}
    for numero, ligne in enumerate(lignes, start=2):
        siret = normaliser_siret(ligne["siret"])
        reseau = (ligne["reseau"] or "").strip()
        id_pg = (ligne["idPG"] or "").strip()
        if siret is None or not re.fullmatch(r"\d{14}", siret):
            erreurs.append(f"réseaux, ligne {numero} : SIRET invalide")
        elif not reseau:
            erreurs.append(f"réseaux, ligne {numero} : réseau vide")
        elif id_pg and not id_pg.isdecimal():
            erreurs.append(f"réseaux, ligne {numero} : idPG invalide")
        elif reseau_du_siret.setdefault(siret, reseau) != reseau:
            erreurs.append(
                f"réseaux, ligne {numero} : SIRET {siret} dans deux réseaux "
                f"({reseau_du_siret[siret]}, {reseau})"
            )
        else:
            valides.append(
                LigneReseau(numero, int(id_pg) if id_pg else None, siret, reseau)
            )
    return valides, erreurs


def lire_candidats(lignes: list[dict]) -> tuple[list[Candidat], list[str]]:
    """Ne garde que les « oui »."""
    valides, erreurs = [], []
    vues: set[int] = set()
    for numero, ligne in enumerate(lignes, start=2):
        try:
            if lire_reponse(ligne["rattacher_oui_non"]) != "oui":
                continue
            candidat = Candidat(
                numero,
                int(ligne["structure_id"]),
                normaliser_siret(ligne["siret"]),
                int(ligne["groupement_id"]),
                (ligne["groupement"] or "").strip(),
            )
        except ValueError as erreur:
            erreurs.append(f"candidats, ligne {numero} : {erreur}")
            continue
        if candidat.structure_id in vues:
            erreurs.append(
                f"candidats, ligne {numero} : structure {candidat.structure_id} en double"
            )
            continue
        vues.add(candidat.structure_id)
        valides.append(candidat)
    return valides, erreurs

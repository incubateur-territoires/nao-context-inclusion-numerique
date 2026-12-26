"""Décision d'appariement des doublons de lieux d'inclusion (SEPT #2224, #2225).

Functional core : aucune I/O. Le shell (scripts/apparier_doublons_lieux.py)
fournit les groupes de doublons et la mémoire d'appariement existante ; ce
module dit, pour chaque fiche externe, quelle paire écrire et avec quel statut.

Règles (décisions du 02/11/2026) :
  - le lieu Coop survit : la fiche externe lui cède ses segments d'identifiant,
    l'étape 0c de l'intégration carto lui transfère l'identité publique et la
    fiche externe sort de la carte ;
  - sans lieu Coop, la fiche publiée la plus récemment mise à jour par la
    source survit (à égalité, la plus ancienne du registre) ; les autres lui
    cèdent leurs segments de la même façon ;
  - deux lieux de typologies incompatibles ne sont jamais appariés
    automatiquement : la paire part en revue manuelle (même règle que la
    déduplication de la librairie lieux-de-mediation-numerique) ;
  - une décision humaine (`valide`, `rejete`) n'est jamais réécrite ;
  - un segment déjà rattaché avec certitude à un autre lieu écarte le groupe.
"""

import re
from dataclasses import dataclass
from datetime import datetime
from dataclasses import field

from etl.core.typologies_depuis_nom import TYPOLOGIES_DEPUIS_NOM

_MOTIFS = tuple(
    (typologie, tuple(re.compile(m, re.IGNORECASE) for m in motifs))
    for typologie, motifs in TYPOLOGIES_DEPUIS_NOM
)

# Paires de typologies que la librairie tient pour compatibles.
_EQUIVALENCES = (("RFS", "PIMMS"),)

_SEGMENT_COOP = "Coop-numérique_"

LOT_A = "A"
LOT_E = "E"


def typologies_depuis_nom(nom: str | None) -> list[str]:
    """Typologies reconnues dans le nom, sans doublon, dans l'ordre de la table."""
    if not nom:
        return []
    trouvees: list[str] = []
    for typologie, motifs in _MOTIFS:
        if typologie not in trouvees and any(m.search(nom) for m in motifs):
            trouvees.append(typologie)
    return trouvees


def typologies_de(declarees: list[str] | None, nom: str | None) -> list[str]:
    """Typologies déclarées, sinon déduites du nom (comme `comparer`)."""
    return list(declarees) if declarees else typologies_depuis_nom(nom)


def typologies_incompatibles(unes: list[str], autres: list[str]) -> bool:
    """Vrai si les deux lieux ont une typologie et n'en partagent aucune."""
    if not unes or not autres or set(unes) & set(autres):
        return False
    return not any(
        (a in unes and b in autres) or (b in unes and a in autres)
        for a, b in _EQUIVALENCES
    )


def segments_externes(carto_id: str | None) -> list[str]:
    """Segments d'un identifiant mednum composite, hors segments Coop."""
    if not carto_id:
        return []
    return [
        s
        for s in dict.fromkeys(carto_id.split("__"))
        if s and not s.startswith(_SEGMENT_COOP)
    ]


@dataclass(frozen=True)
class Fiche:
    id: int
    coop: bool
    min: bool
    visible: bool | None
    nom: str | None
    typologies: list[str] | None
    carto_id: str | None
    source: str | None
    # Dernière mise à jour par la source (updated_at_carto) : départage les
    # fiches externes quand aucun lieu Coop ne survit.
    fraicheur: datetime | None = None


@dataclass(frozen=True)
class Paire:
    """Ligne de main.lieu_appariement à écrire."""

    carto_segment: str
    lieu_id: int
    carto_record_id: str
    source: str | None
    carto_nom: str | None
    statut: str  # 'valide' | 'a_valider'
    fiche_id: int


@dataclass(frozen=True)
class Memoire:
    """Ligne existante de main.lieu_appariement."""

    carto_segment: str
    lieu_id: int
    statut: str
    methode: str


@dataclass
class Decision:
    groupe: int
    lot: str | None
    paires: list[Paire] = field(default_factory=list)
    ecart: str | None = None
    # Fiches externes sans paire à écrire : déjà rattachées au survivant, ou
    # incompatibles et déjà dans la file de revue.
    deja_rattachees: list[int] = field(default_factory=list)
    deja_en_revue: list[int] = field(default_factory=list)
    # Fiches externes sans identifiant mednum : rien à transférer, la ligne
    # relève du rangement des lignes masquées.
    sans_identifiant: list[int] = field(default_factory=list)


def lot_du_groupe(fiches: list[Fiche]) -> str | None:
    """Lot du groupe, parmi ceux traités ; None sinon. Aucune fiche MIN.

    A : un seul lieu Coop, publié, et au moins une fiche externe publiée.
    E : aucun lieu Coop, au moins deux fiches externes publiées.
    """
    if any(f.min and not f.coop for f in fiches):
        return None
    coop = [f for f in fiches if f.coop]
    externes_publiees = [f for f in fiches if not f.coop and f.visible is True]
    if len(coop) == 1 and coop[0].visible is True and externes_publiees:
        return LOT_A
    if not coop and len(externes_publiees) >= 2:
        return LOT_E
    return None


def survivant(fiches: list[Fiche], lot: str) -> Fiche:
    """Fiche qui reste : le lieu Coop (A), sinon la fiche publiée la plus
    fraîche, à égalité la plus ancienne du registre (E)."""
    if lot == LOT_A:
        return next(f for f in fiches if f.coop)
    publiees = [f for f in fiches if f.visible is True]
    return min(publiees, key=lambda f: (f.fraicheur is None, _recul(f.fraicheur), f.id))


def _recul(instant: datetime | None) -> float:
    # Plus récent d'abord : clef de tri croissante.
    return -instant.timestamp() if instant else 0.0


def decider(groupe: int, fiches: list[Fiche], memoire: list[Memoire]) -> Decision:
    """Paires à écrire pour un groupe de doublons.

    `memoire` contient au moins toutes les lignes de main.lieu_appariement
    dont le segment appartient à une fiche externe du groupe.
    """
    lot = lot_du_groupe(fiches)
    decision = Decision(groupe=groupe, lot=lot)
    if lot is None:
        return decision
    garde = survivant(fiches, lot)
    typo_garde = typologies_de(garde.typologies, garde.nom)
    externes = {f.id for f in fiches if not f.coop and not f.min}
    par_segment: dict[str, list[Memoire]] = {}
    for m in memoire:
        par_segment.setdefault(m.carto_segment, []).append(m)

    def ailleurs(m: Memoire, fiche: Fiche) -> bool:
        # Certitude qui désigne un lieu hors de la fusion. La mémoire externe
        # d'une autre fiche du groupe n'en est pas une : elle dit seulement
        # que cette fiche a porté le segment, et elle rejoint le même lieu.
        if m.statut not in ("auto", "valide") or m.lieu_id in (fiche.id, garde.id):
            return False
        return not (m.methode == "segment_externe" and m.lieu_id in externes)

    for fiche in fiches:
        if fiche.coop or fiche.min or fiche.id == garde.id:
            continue
        segments = segments_externes(fiche.carto_id)
        if fiche.carto_id is None or not segments:
            decision.sans_identifiant.append(fiche.id)
            continue
        statut = (
            "a_valider"
            if typologies_incompatibles(
                typologies_de(fiche.typologies, fiche.nom), typo_garde
            )
            else "valide"
        )
        avant = len(decision.paires)
        for seg in segments:
            lignes = par_segment.get(seg, [])
            if any(ailleurs(m, fiche) for m in lignes):
                decision.paires = []
                decision.ecart = "segment déjà rattaché à un autre lieu"
                return decision
            if any(m.lieu_id == garde.id and m.statut == "rejete" for m in lignes):
                decision.paires = []
                decision.ecart = "paire rejetée par un humain"
                return decision
            if any(
                m.lieu_id == garde.id and m.statut in ("auto", "valide") for m in lignes
            ):
                continue
            if statut == "a_valider" and any(
                m.lieu_id == garde.id and m.statut == "a_valider" for m in lignes
            ):
                continue
            decision.paires.append(
                Paire(
                    carto_segment=seg,
                    lieu_id=garde.id,
                    carto_record_id=fiche.carto_id,
                    source=fiche.source,
                    carto_nom=fiche.nom,
                    statut=statut,
                    fiche_id=fiche.id,
                )
            )
        if len(decision.paires) == avant:
            if statut == "a_valider" and any(
                m.lieu_id == garde.id and m.statut == "a_valider"
                for s in segments
                for m in par_segment.get(s, [])
            ):
                decision.deja_en_revue.append(fiche.id)
            else:
                decision.deja_rattachees.append(fiche.id)
    return decision

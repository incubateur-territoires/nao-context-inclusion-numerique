"""Vérification de cohérence des lieux coop (SEPT #2102, ex-filet #1724 / #1707).

Le registre fait foi : la coop écrit chaque modification de lieu dans
``coop.lieu_inclusion`` ET dans ``main.lieu_inclusion`` (double écriture, même
transaction) et lit le registre ; MIN modifie les lieux coop dans le registre
seul. Plus aucun traitement n'écrit le registre à la place de la coop : on lui
fait confiance, et on VÉRIFIE seulement trois cas qui ne devraient jamais
arriver.

1. Un lieu coop vivant absent du registre (aucune ligne avec ce
   ``structure_coop_id``) : un chemin d'écriture coop a contourné la double
   écriture. Le lieu manque à MIN et à la cartographie.
2. Une inscription orpheline (SEPT #1950) : ligne registre vivante dont le lieu
   coop n'existe plus du tout (suppression physique côté coop sans écho).
3. Une inscription supprimée sous un lieu coop vivant (27/10/2026) : la ligne
   registre existe mais porte un ``deleted_at``, et personne dans MIN n'a
   jamais touché cette ligne. Le cas 1 ne le voyait pas — il cherche l'absence
   de ligne, et la ligne est là — alors que le lieu manque tout autant à MIN et
   à la carte. Cause probable : un reste de l'ancien filet (qui retirait les
   orphelins) sous un lieu coop revenu, ou une double écriture de suppression
   non rejouée à la restauration. Volontairement SÉPARÉ du cas 1 : causes et
   actions correctives différentes.

Lecture seule : rien n'est corrigé. Le verdict est OK (aucun des trois cas) ou
NOK, et c'est un humain qui tranche. Le compteur ``mediateurs_en_activite``,
autrefois recopié ici, est calculé à la lecture par les vues depuis V185.
"""

from __future__ import annotations

from dataclasses import dataclass

SQL_GARDE = """
SELECT to_regclass('coop.lieu_inclusion') IS NOT NULL
   AND to_regclass('main.lieu_inclusion') IS NOT NULL
"""

SQL_LIEUX_COOP_VIVANTS = """
SELECT count(*) FROM coop.lieu_inclusion WHERE suppression IS NULL
"""

# Pas de filtre sur r.deleted_at, et c'est VOLONTAIRE : ce cas constate
# l'absence de toute ligne. Une inscription supprimée est une ligne présente,
# traitée par SQL_INSCRIPTIONS_SUPPRIMEES (cas 3) — sans quoi les cas 1 et 3
# signaleraient le même lieu deux fois.
SQL_LIEUX_COOP_ABSENTS_DU_REGISTRE = """
SELECT cl.id::text
FROM coop.lieu_inclusion cl
WHERE cl.suppression IS NULL
  AND NOT EXISTS (SELECT 1 FROM main.lieu_inclusion r
                  WHERE r.structure_coop_id = cl.id)
ORDER BY cl.id
"""

SQL_INSCRIPTIONS_ORPHELINES = """
SELECT r.id, r.structure_coop_id::text
FROM main.lieu_inclusion r
WHERE r.structure_coop_id IS NOT NULL
  AND r.deleted_at IS NULL
  AND NOT EXISTS (SELECT 1 FROM coop.lieu_inclusion cl
                  WHERE cl.id = r.structure_coop_id)
ORDER BY r.id
"""

# ``r.updated_at_min IS NULL`` : une suppression décidée dans MIN est
# légitime et ne se signale pas (règle L-11, le registre fait foi). MIN ne
# signe pas ses suppressions par ``source``, mais pose ``updated_at_min`` à
# chaque écriture (règle L-10) : c'est la seule marque disponible. On ne
# signale donc que les lignes qu'aucune main de MIN n'a jamais touchées.
SQL_INSCRIPTIONS_SUPPRIMEES = """
SELECT r.id, r.structure_coop_id::text
FROM main.lieu_inclusion r
JOIN coop.lieu_inclusion cl ON cl.id = r.structure_coop_id
WHERE r.deleted_at IS NOT NULL
  AND r.updated_at_min IS NULL
  AND cl.suppression IS NULL
ORDER BY r.id
"""

# Au-delà, le message renvoie à la requête : il doit rester lisible.
IDENTIFIANTS_AFFICHES = 20


@dataclass(frozen=True)
class Verification:
    lieux_coop_vivants: int
    absents_du_registre: list[str]
    orphelines: list[tuple[int, str]]
    inscriptions_supprimees: list[tuple[int, str]]

    @property
    def est_coherente(self) -> bool:
        return (
            not self.absents_du_registre
            and not self.orphelines
            and not self.inscriptions_supprimees
        )


def verifier_coherence(conn) -> Verification | None:
    """Constate les trois cas sur ``conn`` (psycopg2), sans rien écrire.

    Retourne None si le schéma coop ou le registre est absent (CI, base neuve).
    La transaction de lecture est annulée en fin de vérification.
    """
    try:
        with conn.cursor() as cur:
            cur.execute(SQL_GARDE)
            if not cur.fetchone()[0]:
                return None
            cur.execute(SQL_LIEUX_COOP_VIVANTS)
            (vivants,) = cur.fetchone()
            cur.execute(SQL_LIEUX_COOP_ABSENTS_DU_REGISTRE)
            absents = [coop_id for (coop_id,) in cur.fetchall()]
            cur.execute(SQL_INSCRIPTIONS_ORPHELINES)
            orphelines = [(lieu_id, coop_id) for (lieu_id, coop_id) in cur.fetchall()]
            cur.execute(SQL_INSCRIPTIONS_SUPPRIMEES)
            supprimees = [(lieu_id, coop_id) for (lieu_id, coop_id) in cur.fetchall()]
    finally:
        conn.rollback()
    return Verification(
        lieux_coop_vivants=vivants,
        absents_du_registre=absents,
        orphelines=orphelines,
        inscriptions_supprimees=supprimees,
    )


def message_mattermost(verification: Verification, db_conn_id: str) -> str:
    """Message du verdict, OK ou NOK, avec le détail de chaque cas."""
    if verification.est_coherente:
        return (
            f":large_green_circle: **Cohérence des lieux Coop : OK** (base `{db_conn_id}`)\n"
            f"{verification.lieux_coop_vivants} lieux Coop vivants, tous inscrits au "
            "registre ; aucune inscription orpheline ni supprimée."
        )
    lignes = [
        f":red_circle: **Cohérence des lieux Coop : NOK** (base `{db_conn_id}`)",
        f"{verification.lieux_coop_vivants} lieux Coop vivants.",
    ]
    if verification.absents_du_registre:
        lignes.append(
            f"- {len(verification.absents_du_registre)} lieux Coop vivants absents du "
            f"registre : {_liste(verification.absents_du_registre)}"
        )
    if verification.orphelines:
        lignes.append(
            f"- {len(verification.orphelines)} inscriptions orphelines (lieu Coop "
            "disparu) : " + _liste(_paires(verification.orphelines))
        )
    if verification.inscriptions_supprimees:
        lignes.append(
            f"- {len(verification.inscriptions_supprimees)} inscriptions supprimées au "
            "registre alors que le lieu Coop est vivant (le lieu manque à MIN et à la "
            "carte) : " + _liste(_paires(verification.inscriptions_supprimees))
        )
    lignes.append(
        "Rien n'a été corrigé : le registre fait foi, ces cas sont à instruire "
        "avec l'équipe Coop."
    )
    return "\n".join(lignes)


def _paires(elements: list[tuple[int, str]]) -> list[str]:
    return [f"{lieu_id} → {coop_id}" for lieu_id, coop_id in elements]


def _liste(elements: list[str]) -> str:
    affiches = ", ".join(elements[:IDENTIFIANTS_AFFICHES])
    reste = len(elements) - IDENTIFIANTS_AFFICHES
    return f"{affiches} (et {reste} autres)" if reste > 0 else affiches

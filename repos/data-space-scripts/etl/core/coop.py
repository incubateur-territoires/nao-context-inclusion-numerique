"""Core coop-numerique : transformations pures source.* → lignes finales.

Functional core (docs/architecture/architecture-code-fcis.md) : aucune I/O ici. L'entrée est la forme
brute capturée dans source.coop__* (donnee JSONB : {"id", "attributes": {...}},
cf. contracts/coop__*.yml) ; la sortie, des lignes (dicts) aux colonnes de la
chaîne d'ingest existante.

Comportement aligné sur le legacy `_transform_data` (http_airflow.py).

#1805 : les activités ne passent plus par ce core — elles se lisent dans
coop.activites (vue main.activites_coop V144, supprimée par V209, #2015).
V159 : les structures non plus. #2102 : la capture des utilisateurs coop est
retirée (sans consommateur depuis V159) avec le DAG coop-import, remplacé par
verification-coherence-lieux-coop. Ne restent
que des utilitaires purs partagés (etl/core/ac.py, aidants-connect-dag.py).

Le contrat exact est fixé par tests-unitaires/coop/.
"""

from typing import Any

import pandas as pd


def parse_timestamp(value: str | None) -> str | None:
    """Timestamp source (tz quelconque) → chaîne UTC naïve, ou None si illisible."""
    if not value:
        return None
    ts = pd.to_datetime(value, utc=True, errors="coerce")
    if pd.isna(ts):
        return None
    ts = ts.tz_convert("UTC").tz_localize(None)
    return ts.strftime("%Y-%m-%d %H:%M:%S.%f")


def to_pg_array(value: list[Any] | None) -> str | None:
    """Liste → littéral pg-array "{a,b}" (liste vide → None).

    Comportement legacy conservé : pas d'échappement pg, les virgules internes
    d'un label sont supprimées (perte documentée au contrat).
    """
    if isinstance(value, list):
        if not value:
            return None
        cleaned = [str(v).replace(",", "") for v in value]
        return "{" + ",".join(cleaned) + "}"
    return value


def dedupe_par_id(items: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """Dernière occurrence par `id` (ordre de première apparition conservé).

    Un retry du fetch peut capturer deux fois la même page dans source.*
    (append-only) : on ne garde que la version la plus récente de chaque objet.
    """
    par_id: dict[Any, dict[str, Any]] = {}
    for item in items:
        par_id[item.get("id")] = item
    return list(par_id.values())

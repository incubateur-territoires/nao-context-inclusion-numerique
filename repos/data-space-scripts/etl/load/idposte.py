"""SQL de chargement id-poste partagé entre schema-idPoste.py et ses tests
d'intégration (tests/test_idposte_recalcul_affectations.py)."""

# L'upsert de process_personne_affectations_file ne recalcule que les couples
# (personne, structure) du fichier : un couple sorti du fichier (changement de
# structure, personne sortie de l'export, structure ayant perdu son
# structure_tp_id) gardait son dernier est_active. Recalcul de toutes les
# affectations idposte depuis main.contrat, rechargé en entier à chaque run.
# N'écrit que les lignes qui changent ; les autres sources ne sont pas touchées.
SQL_RECALCULER_AFFECTATIONS_IDPOSTE = """
    WITH calcul AS (
        SELECT a.id,
               EXISTS (
                   SELECT 1 FROM main.contrat c
                   WHERE c.personne_id = a.personne_id
                     AND c.structure_id = a.structure_administrative_id
                     AND c.date_rupture IS NULL
               ) AS est_active
        FROM main.personne_affectations_emploi a
        WHERE a.source = 'idposte'
    )
    UPDATE main.personne_affectations_emploi a
    SET est_active = calcul.est_active
    FROM calcul
    WHERE a.id = calcul.id
      AND a.est_active IS DISTINCT FROM calcul.est_active;
"""

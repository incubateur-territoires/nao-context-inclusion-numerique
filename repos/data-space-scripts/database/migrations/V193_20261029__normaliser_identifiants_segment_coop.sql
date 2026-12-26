-- ============================================================
-- V193 – Normaliser les identifiants mednum portant un segment Coop (lot 1)
-- ============================================================
-- CONTEXTE (SEPT #2180, suite de #2167) :
-- Depuis la bascule sur le fichier national hors Coop, mednum ne publie plus
-- les lieux de la Coop. Le registre conserve pourtant des identifiants de
-- l'époque où mednum fusionnait la Coop avec les autres sources :
--
--   registre : Coop-numérique_5801…__France-Services_3241
--   fichier  : France-Services_3241
--
-- La voie de rapprochement par `structure_cartographie_nationale_id` compare
-- deux chaînes différentes : elle ne reconnaît plus rien. Ces lieux ne tiennent
-- que par la mémoire d'appariement (`main.lieu_appariement`, #1855), consultée
-- par segment — 2 027 records en dépendaient au run du 26/10. La suppression
-- d'une seule de ses lignes, ou son passage en 'rejete' par un relecteur, suffit
-- à faire naître un doublon à l'étape 3 de `integration_lieux`.
--
-- CHOIX : retirer les segments Coop, conserver les autres. L'identifiant reste
-- NON NUL, donc aucun lieu ne quitte la carte (`api.carto` exige encore
-- `carto_id IS NOT NULL` tant que V192 n'est pas déployée).
--
-- HORS PÉRIMÈTRE — lot 2 : tout identifiant dont le retrait des segments Coop
-- ne laisserait RIEN, donc un identifiant nul, qui sortirait le lieu de la
-- carte tant qu'`api.carto` exige `carto_id IS NOT NULL`. Bloqué par #2166 /
-- V192. Deux formes :
--   * « Coop-numérique_<uuid> » seul — 6 239 en prod le 27/10 ;
--   * un composite fait UNIQUEMENT de segments Coop — 3 cas (11725, 12824,
--     19359), deux lieux Coop fusionnés en amont par mednum. Le filtre
--     `new_carto_id <> ''` les écarte sans cas particulier.
--
-- ⚠️ ORDRE DE DÉPLOIEMENT : déployer APRÈS V192 (!1047) et la PR carto #228.
-- `api.carto.id` EST aujourd'hui l'identifiant mednum
-- (`SELECT li.structure_cartographie_nationale_id AS id`), et le segment d'URL
-- `/<region>/<departement>/lieux/<id>` est cette valeur.
--   * AVANT V192 : cette migration change l'URL canonique de ~1 747 fiches,
--     sans alias possible puisque `id_cartographie_nationale` n'est pas servi.
--     404 franc, propagé en <= 10 min par le reset de cache du front.
--   * APRÈS V192 + #228 : l'URL canonique porte l'identifiant du registre et ne
--     bouge pas. L'impact n'est pas nul pour autant — #228 garde les URL
--     héritées vivantes en indexant `id_cartographie_nationale` comme alias
--     (src/libraries/lieux-cache/index-lieux-by-id.ts), et cette migration
--     efface justement ces composites : les anciens liens de ces 1 747 lieux
--     cessent de résoudre. Perte de compatibilité ascendante, pas rupture de
--     l'adresse officielle. `audit.normalisation_id_segment_coop` conserve la
--     correspondance ancien -> nouveau si l'on veut un jour servir ces alias.
--
-- MESURES (dev au 29/10/2026, prod au 27/10 dans #2180) :
--   porteurs d'un segment Coop        7 986  (prod 7 997)
--   dont purement Coop (lot 2)        6 239  (prod 6 239)
--   dont composites (ce lot)          1 747  (prod 1 758)
--   cible libre                       1 744
--   cible tenue par un lieu supprimé      3  (les résurrections purgées #2174)
--   cible tenue par un lieu vivant        0
--   doublons internes de cible            0
--
-- Un segment Coop est toujours le reflet de `structure_coop_id` du lieu
-- (1 750/1 750 vérifiés), mais il n'est PAS toujours en tête (66 cas) et peut
-- être présent plusieurs fois (5 cas) : le retour arrière n'est donc pas
-- recalculable, d'où la trace `audit.normalisation_id_segment_coop`.
--
-- Ni `edited_by` ni `updated_at_*` ne sont touchés : c'est une normalisation
-- technique de clef, pas un changement métier. Une date de mise à jour ne doit
-- refléter qu'un vrai changement (règle d'arbitrage § 1.3).
-- Aucun NOTIFY pgrst : aucun schéma `api.*` n'est modifié.
-- ============================================================

-- 0) Trace du retour arrière, sur le modèle de `audit.backfill_geocodage_ac`.
CREATE TABLE IF NOT EXISTS audit.normalisation_id_segment_coop (
    id           bigserial PRIMARY KEY,
    run_ts       timestamptz NOT NULL DEFAULT now(),
    lieu_id      integer     NOT NULL,
    old_carto_id text        NOT NULL,
    new_carto_id text,
    motif        text        NOT NULL
);

COMMENT ON TABLE audit.normalisation_id_segment_coop IS
    'SEPT #2180 lot 1 : identifiants mednum avant/après retrait des segments '
    'Coop-numérique. motif = normalisation (segment retiré) ou liberation_cible '
    '(fiche supprimée qui retenait la clef). Source du rollback U193.';

DO $v193$
DECLARE
    nb_doublons_internes int;
    nb_liberees          int;
    nb_normalises        int;
    nb_bloques           int;
    nb_restants          int;
BEGIN
    -- Segment Coop = segment ENTIER « Coop-numérique_<uuid> ». Jamais un
    -- fragment : un `replace` textuel amputerait un identifiant légitime.
    CREATE TEMP TABLE _porteurs_2180 ON COMMIT DROP AS
    SELECT l.id                                        AS lieu_id,
           l.structure_cartographie_nationale_id       AS old_carto_id,
           array_to_string(ARRAY(
               SELECT seg
                 FROM unnest(string_to_array(l.structure_cartographie_nationale_id, '__')) AS seg
                WHERE seg !~ '^Coop-numérique_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
           ), '__')                                    AS new_carto_id
      FROM main.lieu_inclusion l
     WHERE l.structure_cartographie_nationale_id ~ '(^|__)Coop-numérique_[0-9a-f]{8}-';

    -- Fail-fast : deux porteurs qui se normaliseraient sur la même clef sont un
    -- conflit amont, pas un cas à trancher dans une migration.
    SELECT count(*) INTO nb_doublons_internes
      FROM (SELECT new_carto_id
              FROM _porteurs_2180
             WHERE new_carto_id <> ''
             GROUP BY 1 HAVING count(*) > 1) x;
    IF nb_doublons_internes > 0 THEN
        RAISE EXCEPTION
            'V193 : % clefs normalisées seraient en doublon interne — arbitrage humain requis (SEPT #2180)',
            nb_doublons_internes;
    END IF;

    -- 1) Libérer les clefs retenues par une fiche SUPPRIMÉE (#2174). La
    --    contrainte UNIQUE n'étant pas déférable, il faut retirer avant de
    --    poser — même ordre que les étapes 0b/0c de `integration_lieux`.
    CREATE TEMP TABLE _a_liberer_2180 ON COMMIT DROP AS
    SELECT o.id AS lieu_id, o.structure_cartographie_nationale_id AS old_carto_id
      FROM main.lieu_inclusion o
     WHERE o.deleted_at IS NOT NULL
       AND o.structure_cartographie_nationale_id IN (
             SELECT new_carto_id FROM _porteurs_2180 WHERE new_carto_id <> '')
       -- jamais une ligne qu'on s'apprête à normaliser
       AND NOT EXISTS (SELECT 1 FROM _porteurs_2180 p WHERE p.lieu_id = o.id);

    INSERT INTO audit.normalisation_id_segment_coop (lieu_id, old_carto_id, new_carto_id, motif)
    SELECT lieu_id, old_carto_id, NULL, 'liberation_cible' FROM _a_liberer_2180;

    UPDATE main.lieu_inclusion o
       SET structure_cartographie_nationale_id = NULL
      FROM _a_liberer_2180 a
     WHERE o.id = a.lieu_id;
    GET DIAGNOSTICS nb_liberees = ROW_COUNT;

    -- 2) Normaliser, sauf si un lieu VIVANT tient déjà la clef : ce couple est
    --    un doublon à arbitrer (mémoire d'appariement, file de revue), pas
    --    quelque chose qu'une migration doit trancher.
    CREATE TEMP TABLE _a_normaliser_2180 ON COMMIT DROP AS
    SELECT p.lieu_id, p.old_carto_id, p.new_carto_id
      FROM _porteurs_2180 p
     WHERE p.new_carto_id <> ''
       AND NOT EXISTS (
             SELECT 1 FROM main.lieu_inclusion o
              WHERE o.structure_cartographie_nationale_id = p.new_carto_id
                AND o.id <> p.lieu_id);

    INSERT INTO audit.normalisation_id_segment_coop (lieu_id, old_carto_id, new_carto_id, motif)
    SELECT lieu_id, old_carto_id, new_carto_id, 'normalisation' FROM _a_normaliser_2180;

    UPDATE main.lieu_inclusion l
       SET structure_cartographie_nationale_id = n.new_carto_id
      FROM _a_normaliser_2180 n
     WHERE l.id = n.lieu_id;
    GET DIAGNOSTICS nb_normalises = ROW_COUNT;

    SELECT count(*) INTO nb_bloques
      FROM _porteurs_2180 p
     WHERE p.new_carto_id <> ''
       AND NOT EXISTS (SELECT 1 FROM _a_normaliser_2180 n WHERE n.lieu_id = p.lieu_id);

    -- Vérification : plus aucun composite normalisable sans collision.
    SELECT count(*) INTO nb_restants
      FROM main.lieu_inclusion l
     WHERE l.structure_cartographie_nationale_id ~ '(^|__)Coop-numérique_[0-9a-f]{8}-'
       AND array_to_string(ARRAY(
               SELECT seg
                 FROM unnest(string_to_array(l.structure_cartographie_nationale_id, '__')) AS seg
                WHERE seg !~ '^Coop-numérique_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
           ), '__') <> ''
       AND NOT EXISTS (
             SELECT 1 FROM main.lieu_inclusion o
              WHERE o.structure_cartographie_nationale_id = array_to_string(ARRAY(
                        SELECT seg
                          FROM unnest(string_to_array(l.structure_cartographie_nationale_id, '__')) AS seg
                         WHERE seg !~ '^Coop-numérique_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                    ), '__')
                AND o.id <> l.id);
    IF nb_restants > 0 THEN
        RAISE EXCEPTION
            'V193 : % identifiants composites restent normalisables après exécution (SEPT #2180)',
            nb_restants;
    END IF;

    RAISE NOTICE 'V193 (SEPT #2180) : % clefs libérées, % identifiants normalisés, % laissés en place (clef tenue par un lieu vivant)',
        nb_liberees, nb_normalises, nb_bloques;
END
$v193$;

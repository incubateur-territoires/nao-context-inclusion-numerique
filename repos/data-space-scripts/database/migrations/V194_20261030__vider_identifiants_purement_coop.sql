-- ============================================================
-- V194 – Vider les identifiants mednum faits uniquement de segments Coop (lot 2)
-- ============================================================
-- CONTEXTE (SEPT #2180 lot 2, suite de V193) :
-- Le lot 1 a retiré les segments Coop des identifiants COMPOSITES, en gardant
-- les segments externes. Restaient ceux dont le retrait ne laisse rien :
--
--   « Coop-numérique_<uuid> » seul                        6 239 (dev 30/10)
--   composite fait UNIQUEMENT de segments Coop                3 (11725, 12824, 19359)
--
-- Ces lieux n'existent que dans la Coop. Mednum ne les publie plus depuis la
-- bascule hors Coop (#2167) : leur identifiant est une clef que plus personne
-- n'émet, pourtant publiée comme `id_cartographie_nationale` sur `api.carto` et
-- en données ouvertes. Un lieu qui n'existe que dans la Coop n'a aucune
-- correspondance mednum à porter — ADR-003.
--
-- CHOIX : mettre l'identifiant à NULL, pas à la chaîne vide (L-15 lot 1 :
-- « la normalisation n'écrit jamais la chaîne vide »).
--
-- ⚠️ POURQUOI UNE TABLE DE TRACE À PART, et pas celle du lot 1 :
-- U193 restaure les lignes de `audit.normalisation_id_segment_coop` dont
-- `run_ts = (SELECT max(run_ts) …)`. Y insérer les lignes du lot 2 déplacerait
-- ce maximum et U193 ne restaurerait plus RIEN, silencieusement. Chaque
-- migration garde donc sa propre trace, et chaque retour arrière reste exact.
--
-- ⚠️ CE VIDAGE DÉTRUIT UNE VALEUR, contrairement au lot 1 où le composite
-- restait reconstituable. La trace est la SEULE source du retour arrière, et
-- la seule mémoire de l'alias d'URL héritée indexé par la PR carto #228.
--
-- ORDRE DE DÉPLOIEMENT — les deux prérequis sont tombés :
--   * V192 (!1047, en production le 29/10) : `api.carto` ne filtre plus sur
--     `carto_id IS NOT NULL` et expose `li.id::text AS id`. Vider l'identifiant
--     ne sort donc AUCUN lieu de la carte et ne change AUCUNE URL canonique.
--   * PR carto #228 (déployée le 28/10, v6.29.0) : les URL héritées résolvent
--     via `id_cartographie_nationale`, servi en alias.
-- Impact résiduel assumé : ce sont justement ces alias que la migration efface.
-- Les anciens liens `/<region>/<departement>/lieux/Coop-numérique_<uuid>` de ces
-- ~6 242 lieux cessent de résoudre — perte de compatibilité ascendante sur des
-- liens partagés, pas rupture de l'adresse officielle. Les pages lieux ne sont
-- pas au sitemap. `audit.vidage_id_purement_coop` conserve la correspondance si
-- l'on veut un jour servir ces alias.
--
-- MESURES (dev au 30/10/2026 ; à revérifier en production avant application) :
--   porteurs entièrement Coop             6 239
--   dont composites tout-Coop                 3
--   dont supprimés                           10
--   dont visibles sur la carte             6 171
--   dont rattachés à la Coop              6 239  (100 %)
--   dont touchés par MIN                      0
--   dont présents au fichier national         0  (run du 27/10)
--
-- Ni `edited_by` ni `updated_at_*` ne sont touchés : normalisation technique de
-- clef, pas changement métier (règle d'arbitrage § 1.3).
-- `main.lieu_appariement` est conservée : elle garde la mémoire du segment.
-- Aucun NOTIFY pgrst : aucune définition de vue `api.*` n'est modifiée.
-- ============================================================

-- 0) Trace du retour arrière, sur le modèle de `audit.normalisation_id_segment_coop`.
CREATE TABLE IF NOT EXISTS audit.vidage_id_purement_coop (
    id           bigserial PRIMARY KEY,
    run_ts       timestamptz NOT NULL DEFAULT now(),
    lieu_id      integer     NOT NULL,
    old_carto_id text        NOT NULL
);

COMMENT ON TABLE audit.vidage_id_purement_coop IS
    'SEPT #2180 lot 2 : identifiants mednum faits uniquement de segments '
    'Coop-numérique, mis à NULL par V194. Seule source du rollback U194, et '
    'seule mémoire de l''alias d''URL héritée indexé par la carto (PR #228).';

DO $v194$
DECLARE
    nb_au_fichier int;
    nb_orphelins  int;
    nb_vides      int;
    nb_restants   int;
BEGIN
    -- Un segment Coop est un segment ENTIER « Coop-numérique_<uuid> ». Jamais
    -- un fragment : « Coop-numérique_ » est aussi un nom de source possible
    -- pour un segment externe mal formé, et un `replace` textuel amputerait un
    -- identifiant légitime.
    -- Le périmètre est l'identifiant dont il ne reste RIEN après retrait des
    -- segments Coop. Les lieux supprimés sont inclus : leur identifiant est
    -- une clef morte comme les autres, et la pierre tombale (#2174) s'adosse au
    -- segment d'appariement, pas à cette colonne.
    CREATE TEMP TABLE _entierement_coop_2180 ON COMMIT DROP AS
    SELECT l.id                                  AS lieu_id,
           l.structure_cartographie_nationale_id AS old_carto_id,
           l.structure_coop_id
      FROM main.lieu_inclusion l
     WHERE l.structure_cartographie_nationale_id ~ '(^|__)Coop-numérique_[0-9a-f]{8}-'
       AND array_to_string(ARRAY(
               SELECT seg
                 FROM unnest(string_to_array(l.structure_cartographie_nationale_id, '__')) AS seg
                WHERE seg !~ '^Coop-numérique_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
           ), '__') = '';

    -- Garde 1 — ne vider que ce que la source n'émet plus. Si mednum publiait
    -- encore l'un de ces identifiants, le vider rendrait le record non
    -- rapprochable et l'étape 3 de `integration_lieux` insérerait un lieu neuf
    -- à côté de celui qu'il décrit déjà. 0 cas sur le run du 27/10.
    IF to_regclass('staging.carto__structures') IS NULL THEN
        RAISE NOTICE 'V194 : pas de table de transit carto — garde « présent au fichier » non vérifiable';
    ELSE
        SELECT count(*) INTO nb_au_fichier
          FROM _entierement_coop_2180 p
          JOIN staging.carto__structures c ON c.id = p.old_carto_id
         WHERE c.run_id = (SELECT max(run_id) FROM staging.carto__structures);
        IF nb_au_fichier > 0 THEN
            RAISE EXCEPTION
                'V194 : % identifiants à vider sont encore émis par le fichier national — vider créerait des doublons (SEPT #2180)',
                nb_au_fichier;
        END IF;
    END IF;

    -- Garde 2 — ne pas rendre un lieu apatride. Un porteur sans
    -- `structure_coop_id` n'aurait plus AUCUNE clef d'identité une fois vidé :
    -- ni mednum, ni Coop. C'est une anomalie à arbitrer, pas une décision que
    -- doit prendre une migration. 0 cas en dev le 30/10.
    SELECT count(*) INTO nb_orphelins
      FROM _entierement_coop_2180
     WHERE structure_coop_id IS NULL;
    IF nb_orphelins > 0 THEN
        RAISE EXCEPTION
            'V194 : % lieux porteurs d''un identifiant purement Coop ne sont pas rattachés à la Coop — arbitrage humain requis (SEPT #2180)',
            nb_orphelins;
    END IF;

    INSERT INTO audit.vidage_id_purement_coop (lieu_id, old_carto_id)
    SELECT lieu_id, old_carto_id FROM _entierement_coop_2180;

    UPDATE main.lieu_inclusion l
       SET structure_cartographie_nationale_id = NULL
      FROM _entierement_coop_2180 p
     WHERE l.id = p.lieu_id;
    GET DIAGNOSTICS nb_vides = ROW_COUNT;

    -- Vérification : plus aucun segment Coop dans aucun identifiant, lot 1 et
    -- lot 2 réunis. C'est l'invariant complet de L-15.
    SELECT count(*) INTO nb_restants
      FROM main.lieu_inclusion
     WHERE structure_cartographie_nationale_id ~ '(^|__)Coop-numérique_[0-9a-f]{8}-';
    IF nb_restants > 0 THEN
        RAISE EXCEPTION
            'V194 : % identifiants portent encore un segment Coop après exécution (SEPT #2180)',
            nb_restants;
    END IF;

    RAISE NOTICE 'V194 (SEPT #2180 lot 2) : % identifiants vidés', nb_vides;
END
$v194$;

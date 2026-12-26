-- ============================================================
-- V209 – #2015 : suppression des vues de compatibilité
--        main.activites_coop et llm.activites_coop
-- ============================================================
-- main.activites_coop est une vue sur coop.activites depuis V144 (#1805),
-- llm.activites_coop (V173) en est la projection pour l'agent Nao. Elles
-- n'apportaient rien que coop.* n'offre : les consommateurs lisent désormais
-- le schéma coop en direct (DS-ADR-001 : la Coop possède son schéma, l'entrepôt
-- ne le recopie pas).
--
-- Équivalences pour qui lisait la vue :
--   - coop_id                 = coop.activites.id ;
--   - lieu_id                 = main.lieu_inclusion.id joint sur
--                               structure_coop_id = coop.activites.structure_id
--                               (index unique : pas de duplication ; NULL =
--                               à distance / à domicile) ;
--   - personne_id             = main.personne.id joint sur coop_id =
--                               coop.mediateurs.user_id (via mediateur_id) ;
--   - accompagnements         = coop.activites.accompagnements_count ;
--   - thematiques             = coop.activites.thematiques (codes d'enum en
--                               snake_case, la vue remplaçait '_' par ' ') ;
--   - beneficiaires (jsonb)   = agrégat de coop.accompagnements ×
--                               coop.beneficiaires ;
--   - filtre implicite        = coop.activites.suppression IS NULL.
--   Côté Nao : llm.coop_activites, llm.lieu_inclusion (structure_coop_id),
--   llm.coop_mediateurs, llm.personne (coop_id).
--
-- Prérequis vérifiés avant d'écrire cette migration :
--   - V208 (#2053) a supprimé les 6 vues dataviz qui lisaient
--     main.activites_coop ; seul dépendant restant : llm.activites_coop,
--     supprimée ici ;
--   - MIN : les loaders lisent coop.activites (PR à déployer en prod AVANT
--     cette migration) ; Nao : la documentation de l'agent ne cite plus
--     llm.activites_coop (`nao sync` après application en prod) ;
--   - Coop, cartographie : aucune référence ; aucune fonction ne la cite.
--
-- DROP sans CASCADE : un dépendant inattendu fait échouer la migration.
-- Pas de NOTIFY pgrst : le schéma api n'est pas touché.
-- ============================================================

DROP VIEW IF EXISTS llm.activites_coop;

-- Sur une base neuve sans schéma coop (CI test_migration), le swap de V144
-- a été ignoré : main.activites_coop y est encore la table d'origine (vide).
DO $$
DECLARE
    genre "char";
BEGIN
    SELECT relkind INTO genre
    FROM pg_class
    WHERE oid = to_regclass('main.activites_coop');

    IF genre = 'v' THEN
        EXECUTE 'DROP VIEW main.activites_coop';
    ELSIF genre = 'r' THEN
        EXECUTE 'DROP TABLE main.activites_coop';
    ELSIF genre IS NOT NULL THEN
        RAISE EXCEPTION 'main.activites_coop : type de relation inattendu (%)', genre;
    END IF;
END
$$;

-- Les commentaires des vues llm qui renvoyaient vers llm.activites_coop
-- pointent désormais vers llm.coop_activites. Vues absentes en CI (schéma
-- coop) : ignorées.
DO $$
DECLARE
    texte text;
BEGIN
    IF to_regclass('llm.lieu_inclusion') IS NOT NULL THEN
        texte := obj_description('llm.lieu_inclusion'::regclass, 'pg_class');
        IF strpos(texte, 'Activites : llm.activites_coop (lieu_id).') > 0 THEN
            EXECUTE format(
                'COMMENT ON VIEW llm.lieu_inclusion IS %L',
                replace(
                    texte,
                    'Activites : llm.activites_coop (lieu_id).',
                    'Activites : llm.coop_activites (structure_id = structure_coop_id, '
                    'filtrer suppression IS NULL).'
                )
            );
        ELSE
            RAISE NOTICE 'llm.lieu_inclusion : renvoi vers llm.activites_coop introuvable, commentaire inchangé';
        END IF;
    END IF;

    IF to_regclass('llm.coop_activites') IS NOT NULL THEN
        texte := obj_description('llm.coop_activites'::regclass, 'pg_class');
        IF strpos(texte, ' Pour un agregat deja rapproche de l''entrepot, preferer llm.activites_coop.') > 0 THEN
            EXECUTE format(
                'COMMENT ON VIEW llm.coop_activites IS %L',
                replace(
                    texte,
                    ' Pour un agregat deja rapproche de l''entrepot, preferer llm.activites_coop.',
                    ' Activites supprimees incluses : filtrer suppression IS NULL. Lieu dans le '
                    'registre de l''entrepot : llm.lieu_inclusion.structure_coop_id = structure_id. '
                    'Mediateur dans l''entrepot : llm.coop_mediateurs.user_id = llm.personne.coop_id.'
                )
            );
        ELSE
            RAISE NOTICE 'llm.coop_activites : renvoi vers llm.activites_coop introuvable, commentaire inchangé';
        END IF;
    END IF;
END
$$;

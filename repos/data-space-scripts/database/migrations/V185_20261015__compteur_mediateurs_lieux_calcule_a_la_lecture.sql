-- Le compteur de médiateurs d'un lieu coop est calculé à la lecture (SEPT #2102).
--
-- main.lieu_inclusion.mediateurs_en_activite était recopié chaque jour par le
-- filet coop (registre_lieux_coop.py) depuis la bascule du registre en table
-- (V162). Le DAG coop-import est remplacé par une vérification en lecture
-- seule (verification-coherence-lieux-coop) : plus rien n'écrit la colonne.
--
-- Ses seuls lecteurs sont trois vues (ni api.carto ni MIN ne la lisent) :
-- dataviz.lieux_inclusion_numerique (« nombre_de_médiateurs »),
-- dataviz.structures et llm.lieu_inclusion. Elles comptent désormais
-- directement les affectations actives de coop.mediateurs_en_activite — même
-- règle que l'ancien filet (ni supprimée ni terminée). Un lieu hors coop
-- reste à NULL. Sous-requête et non fonction : elle s'exécute avec les droits
-- du propriétaire de la vue, pas ceux du lecteur (Metabase, LLM).
--
-- Chaque définition en vigueur est reprise telle quelle (pg_get_viewdef) et
-- seule l'expression du compteur est remplacée : la migration échoue si le
-- motif attendu n'apparaît pas exactement une fois. CREATE OR REPLACE garde
-- colonnes, types, grants et commentaires. La colonne de la table reste
-- (Prisma MIN lit toutes les colonnes) mais n'est plus maintenue.
--
-- Garde : sur l'instance fraîche du job CI test_migration, ni le schéma coop
-- ni ces vues n'existent.

DO $compteur$
DECLARE
    v_vue        text;
    v_motif      text;
    v_alias      text;
    v_definition text;
    v_compteur   text;
    v_nb         integer;
BEGIN
    IF to_regclass('coop.mediateurs_en_activite') IS NULL THEN
        RAISE NOTICE 'V185 : schéma coop absent — no-op.';
        RETURN;
    END IF;

    FOR v_vue, v_motif, v_alias IN
        VALUES ('dataviz.lieux_inclusion_numerique', 'li\.mediateurs_en_activite AS "nombre_de_médiateurs"', 'li'),
               ('dataviz.structures',                'li\.mediateurs_en_activite,',                         'li'),
               ('llm.lieu_inclusion',                '\n(\s+)mediateurs_en_activite,',                      'lieu_inclusion')
    LOOP
        CONTINUE WHEN to_regclass(v_vue) IS NULL;

        v_definition := pg_get_viewdef(v_vue::regclass);
        v_nb := (SELECT count(*) FROM regexp_matches(v_definition, v_motif, 'g'));
        IF v_nb <> 1 THEN
            RAISE EXCEPTION 'V185 : % — motif du compteur trouvé % fois (1 attendu).', v_vue, v_nb;
        END IF;

        v_compteur := format(
            'CASE WHEN %1$s.structure_coop_id IS NULL THEN NULL::integer '
            'ELSE (SELECT count(*)::integer FROM coop.mediateurs_en_activite mea '
            'WHERE mea.structure_id = %1$s.structure_coop_id '
            'AND mea.suppression IS NULL AND mea.fin_activite IS NULL) END',
            v_alias);

        v_definition := regexp_replace(
            v_definition,
            v_motif,
            CASE v_vue
                WHEN 'dataviz.lieux_inclusion_numerique' THEN v_compteur || ' AS "nombre_de_médiateurs"'
                WHEN 'dataviz.structures' THEN v_compteur || ' AS mediateurs_en_activite,'
                ELSE E'\n\\1' || v_compteur || ' AS mediateurs_en_activite,'
            END);

        EXECUTE format('CREATE OR REPLACE VIEW %s AS %s', v_vue, v_definition);
    END LOOP;
END
$compteur$;

DO $commentaire$
BEGIN
    IF to_regclass('main.lieu_inclusion') IS NOT NULL THEN
        COMMENT ON COLUMN main.lieu_inclusion.mediateurs_en_activite IS
            'Obsolète depuis V185 (SEPT #2102) : plus maintenu. Le nombre de '
            'médiateurs actifs d''un lieu coop se calcule à la lecture depuis '
            'coop.mediateurs_en_activite (cf. dataviz.lieux_inclusion_numerique).';
    END IF;
END
$commentaire$;

-- V186 — main.personne_visibilite_carto : masquer un ex-conseiller numérique tant
-- qu'il n'a pas confirmé sa visibilité après sa rupture (SEPT #2126, suite #2123).
--
-- Constat : la rupture d'un contrat CoNum arrive de façon asynchrone par le DAG
-- idposte. La personne reste exposée tant qu'elle garde un emploi actif déclaré
-- dans la Coop, souvent sur la structure même où son contrat a été rompu
-- (cas `manque_cn_contrat_rompu` de tests/carto/cas_visibilite.yml).
--
-- Règle convenue avec la Coop (même règle des deux côtés, la Coop affiche un
-- écran bloquant tant qu'elle est vraie — PR coop-mediation-numerique #683) :
--
--   rupture_sans_choix =
--         au moins une date_rupture passée
--     ET  aucun contrat actif
--     ET  (coop.mediateurs.visibilite_choisie_le IS NULL
--          OU antérieur à minuit, heure de Paris, de la dernière rupture passée)
--
--   contrat actif  = (date_debut NULL ou passée) ET pas de date_rupture passée ;
--                    date_fin ignorée.
--   « passée »     = au plus tard aujourd'hui, jour calendaire de Paris : une
--                    rupture compte dès minuit (Paris) le jour de la rupture.
--
-- `visibilite_choisie_le` (timestamp(3), UTC comme tout DateTime Prisma) est posé
-- par la Coop : écran bloquant après rupture et réglage de visibilité (médiateur
-- ou admin). NULL pour tous au départ, sans rattrapage.
--
-- Ce que V186 fait :
--   - deux colonnes ajoutées en fin de vue (CREATE OR REPLACE n'autorise que
--     l'ajout en fin) : `derniere_rupture` (date) et `rupture_sans_choix` ;
--   - `expose` exige en plus NOT rupture_sans_choix ;
--   - motif `rupture_sans_choix_visibilite`, placé après `masque_coop` : une
--     personne qui s'est elle-même masquée garde ce motif.
--
-- Effet mesuré, base dev du 2026-10-21 (colonne coop ajoutée dans une
-- transaction annulée, visibilite_choisie_le NULL pour tous) :
--   personnes publiées (côté personne)   2 323 → 1 947
--   paires (personne, lieu) publiées     9 672 → 8 195
--   lieux perdant tous leurs médiateurs  1 117 (le lieu reste sur la carte)
--   nouvelles expositions                    0
-- Un choix posé après la rupture ramène toutes les personnes concernées.
--
-- ⚠️ Ordre de déploiement : la colonne coop.mediateurs.visibilite_choisie_le doit
-- exister AVANT application (migration Prisma coop
-- 20261020150000_visibilite_choisie_le). Sinon la migration échoue explicitement
-- (RAISE EXCEPTION, transaction annulée) plutôt que de passer sans rien faire.
--
-- Bloc défensif (doctrine V151/V164/V165/V171) : sans schéma coop, rien n'est fait.

DO $mig$
BEGIN
    IF to_regclass('coop.users') IS NULL OR to_regclass('coop.mediateurs') IS NULL THEN
        RAISE NOTICE 'Schéma coop absent (CI/base neuve) : V186 ignorée.';
        RETURN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                   WHERE table_schema = 'coop' AND table_name = 'mediateurs'
                     AND column_name = 'visibilite_choisie_le') THEN
        RAISE EXCEPTION 'V186 : coop.mediateurs.visibilite_choisie_le absente — déployer la migration Prisma coop 20261020150000_visibilite_choisie_le avant cette migration.';
    END IF;

    EXECUTE $v0$
    CREATE OR REPLACE VIEW main.personne_visibilite_carto AS
    SELECT s.personne_id,
           s.lieu_id,
           s.prenom,
           s.nom,
           s.lieu_actif,
           s.compte_coop_actif,
           s.visible_coop,
           s.est_cn,
           s.est_ac,
           s.a_emploi_actif_non_ac,
           s.emploi_autorise,
           (s.lieu_actif AND s.compte_coop_actif AND s.visible_coop AND s.emploi_autorise
            AND NOT s.rupture_sans_choix) AS expose,
           CASE
               WHEN NOT s.lieu_actif        THEN 'lieu_inactif'
               WHEN NOT s.compte_coop_actif THEN 'compte_coop_supprime'
               WHEN NOT s.visible_coop      THEN 'masque_coop'
               WHEN s.rupture_sans_choix    THEN 'rupture_sans_choix_visibilite'
               WHEN NOT s.emploi_autorise   THEN 'cn_sans_emploi_actif'
           END AS motif_exclusion,
           ARRAY( SELECT labels.lbl
                  FROM ( SELECT 1 AS ord, 'Conseiller Numerique'::text AS lbl WHERE s.est_cn
                         UNION ALL
                         SELECT 2, 'Aidant Connect'::text WHERE s.est_ac
                         UNION ALL
                         SELECT 3, 'Médiateur numérique'::text WHERE NOT s.est_cn AND NOT s.est_ac) labels
                  ORDER BY labels.ord) AS label,
           s.email,
           s.telephone,
           s.personne_active,
           s.derniere_rupture,
           s.rupture_sans_choix
    FROM ( SELECT pal.personne_id,
                  pal.lieu_id,
                  p.prenom,
                  p.nom,
                  (p.deleted_at IS NULL) AS personne_active,
                  pal.est_active AS lieu_actif,
                  (u.deleted IS NULL) AS compte_coop_actif,
                  (m.is_visible IS DISTINCT FROM false) AS visible_coop,
                  flags.est_cn,
                  flags.est_ac,
                  flags.a_emploi_actif_non_ac,
                  (flags.est_ac
                   OR flags.est_cn AND flags.a_emploi_actif_non_ac
                   OR NOT flags.est_cn AND NOT flags.est_ac) AS emploi_autorise,
                  COALESCE(NULLIF(btrim(u.email), ''::text),
                           (p.contact -> 'idposte'::text) ->> 'mail_pro'::text) AS email,
                  COALESCE(main.normaliser_telephone(u.phone),
                           (p.contact -> 'idposte'::text) ->> 'telephone'::text) AS telephone,
                  contrats.derniere_rupture,
                  (contrats.derniere_rupture IS NOT NULL
                   AND NOT contrats.a_contrat_actif
                   AND (m.visibilite_choisie_le IS NULL
                        OR m.visibilite_choisie_le
                           < (contrats.derniere_rupture::timestamp AT TIME ZONE 'Europe/Paris') AT TIME ZONE 'UTC'))
                    AS rupture_sans_choix
           FROM main.personne_affectations_lieu pal
           JOIN main.personne p ON p.id = pal.personne_id
           JOIN coop.users u ON u.id = p.coop_id
           JOIN coop.mediateurs m ON m.user_id = u.id
           CROSS JOIN LATERAL (
               SELECT p.conseiller_numerique_id IS NOT NULL OR p.cn_pg_id IS NOT NULL AS est_cn,
                      (EXISTS ( SELECT 1 FROM main.personne_affectations_emploi pa_ac
                                WHERE pa_ac.personne_id = p.id
                                  AND pa_ac.source::text = 'aidants-connect'::text
                                  AND pa_ac.est_active = true)) AS est_ac,
                      (EXISTS ( SELECT 1 FROM main.personne_affectations_emploi pa_emp
                                WHERE pa_emp.personne_id = p.id
                                  AND pa_emp.est_active = true
                                  AND pa_emp.source::text <> 'aidants-connect'::text)) AS a_emploi_actif_non_ac
           ) flags
           CROSS JOIN LATERAL (
               SELECT max(c.date_rupture) FILTER (WHERE c.date_rupture <= j.jour) AS derniere_rupture,
                      COALESCE(bool_or(c.id IS NOT NULL
                                       AND (c.date_debut IS NULL OR c.date_debut <= j.jour)
                                       AND (c.date_rupture IS NULL OR c.date_rupture > j.jour)),
                               false) AS a_contrat_actif
               FROM (SELECT (now() AT TIME ZONE 'Europe/Paris')::date AS jour) j
               LEFT JOIN main.contrat c ON c.personne_id = p.id
           ) contrats
         ) s
    $v0$;
    EXECUTE $c0$ COMMENT ON VIEW main.personne_visibilite_carto IS $t0$ Règle de visibilité d'une personne sur la cartographie nationale (V165, V171, V186), une ligne par (personne, lieu) de main.personne_affectations_lieu. `expose` = lieu_actif ET compte_coop_actif ET visible_coop ET emploi_autorise ET NOT rupture_sans_choix ; `motif_exclusion` = premier critère en défaut. Les critères côté lieu restent dans api.carto. Le courriel publié est l'adresse Coop ou le mail_pro, jamais mail_perso (V170). Spécification exécutable : tests/carto/cas_visibilite.yml. $t0$ $c0$;
    EXECUTE $c1$ COMMENT ON COLUMN main.personne_visibilite_carto.personne_active IS 'INFORMATIF UNIQUEMENT — ne conditionne PAS expose (V171). main.personne.deleted_at est un marqueur posé par une source (aidants-connect notamment) et jamais effacé quand une autre source fait vivre la personne : il ne vaut pas fin d''activité. Colonne conservée faute de pouvoir la retirer par CREATE OR REPLACE.' $c1$;
    EXECUTE $c2$ COMMENT ON COLUMN main.personne_visibilite_carto.derniere_rupture IS 'Dernière date_rupture passée (jour de Paris) parmi les contrats main.contrat de la personne ; NULL si aucune (V186).' $c2$;
    EXECUTE $c3$ COMMENT ON COLUMN main.personne_visibilite_carto.rupture_sans_choix IS 'Rupture passée, aucun contrat actif (date_debut NULL ou passée, pas de rupture passée ; date_fin ignorée) et coop.mediateurs.visibilite_choisie_le NULL ou antérieur à minuit (Paris) de derniere_rupture. Vrai = masqué de la carte et écran bloquant côté Coop (V186, règle partagée avec la Coop).' $c3$;
END
$mig$;

NOTIFY pgrst, 'reload schema';

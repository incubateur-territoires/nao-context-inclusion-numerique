-- V196 — main.personne_visibilite_carto : `est_cn` signifie enfin « est conseiller
-- numérique », c'est-à-dire affectation idposte ACTIVE (suite de V186).
--
-- Constat : depuis V101, `est_cn` valait `conseiller_numerique_id IS NOT NULL OR
-- cn_pg_id IS NOT NULL` — un identifiant CoNum renseigné, jamais effacé. Il
-- signifiait donc « a été ou est encore CN ». Le libellé « Conseiller Numerique »
-- était ainsi publié sur api.carto pour des ex-conseillers restés médiateurs (emploi
-- Coop actif, ou visibilité reconfirmée après rupture) : 121 personnes, 460 couples
-- (personne, lieu) publiés (base dev synchronisée, 2026-11-03).
--
-- Règle métier : une personne est conseillère numérique SI elle a une affectation
-- idposte active (`personne_affectations_emploi.source = 'idposte' AND est_active`,
-- elle-même pilotée par date_rupture IS NULL — assertion P-03). C'est aussi la règle
-- de la Coop depuis le 20/08/2026 (`conseillersNumeriquesUserIdsSql`, coop 0b78df5fd).
--
-- Les deux usages de l'ancien drapeau sont séparés :
--   - `est_cn` (nouveau sens, idposte actif) → LIBELLÉ « Conseiller Numerique » ;
--     un ex-CN est libellé « Médiateur numérique » (ou « Aidant Connect » seul) ;
--   - `a_ete_cn` (ancien sens, identifiant CoNum renseigné, colonne ajoutée en fin
--     de vue) → CRITÈRE 4 `emploi_autorise`, inchangé : un ex-CN sans aucun emploi
--     actif reste écarté (motif `cn_sans_emploi_actif`). Basculer ce critère sur le
--     nouveau sens le rendrait vide (un CN actif a toujours un emploi idposte actif)
--     et exposerait 4 ex-CN sans emploi ni rupture enregistrée — non retenu.
--
-- Effet mesuré (transaction annulée, base dev du 2026-11-03) :
--   expositions                            inchangées (aucune gagnée ni perdue)
--   libellé CN → Médiateur numérique       398 couples / 98 personnes
--   libellé CN+AC → Aidant Connect          62 couples / 23 personnes
--   lieux publiés affichant un CN           5 491 → 5 095
--
-- Aucun consommateur externe de la vue (MIN, Coop, Cartographie, Nao vérifiés) ;
-- api.carto n'en lit que lieu_id, expose et les champs publiés.
--
-- Bloc défensif (doctrine V151/V164/V165/V171/V186) : sans schéma coop, rien n'est fait.

DO $mig$
BEGIN
    IF to_regclass('coop.users') IS NULL OR to_regclass('coop.mediateurs') IS NULL THEN
        RAISE NOTICE 'Schéma coop absent (CI/base neuve) : V196 ignorée.';
        RETURN;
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
           s.rupture_sans_choix,
           s.a_ete_cn
    FROM ( SELECT pal.personne_id,
                  pal.lieu_id,
                  p.prenom,
                  p.nom,
                  (p.deleted_at IS NULL) AS personne_active,
                  pal.est_active AS lieu_actif,
                  (u.deleted IS NULL) AS compte_coop_actif,
                  (m.is_visible IS DISTINCT FROM false) AS visible_coop,
                  flags.est_cn,
                  flags.a_ete_cn,
                  flags.est_ac,
                  flags.a_emploi_actif_non_ac,
                  (flags.est_ac
                   OR flags.a_ete_cn AND flags.a_emploi_actif_non_ac
                   OR NOT flags.a_ete_cn AND NOT flags.est_ac) AS emploi_autorise,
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
               SELECT (EXISTS ( SELECT 1 FROM main.personne_affectations_emploi pa_cn
                                WHERE pa_cn.personne_id = p.id
                                  AND pa_cn.source::text = 'idposte'::text
                                  AND pa_cn.est_active = true)) AS est_cn,
                      (p.conseiller_numerique_id IS NOT NULL OR p.cn_pg_id IS NOT NULL) AS a_ete_cn,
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
    EXECUTE $c0$ COMMENT ON VIEW main.personne_visibilite_carto IS $t0$ Règle de visibilité d'une personne sur la cartographie nationale (V165, V171, V186, V196), une ligne par (personne, lieu) de main.personne_affectations_lieu. `expose` = lieu_actif ET compte_coop_actif ET visible_coop ET emploi_autorise ET NOT rupture_sans_choix ; `motif_exclusion` = premier critère en défaut. Libellé « Conseiller Numerique » = est_cn, affectation idposte active (V196). Les critères côté lieu restent dans api.carto. Le courriel publié est l'adresse Coop ou le mail_pro, jamais mail_perso (V170). Spécification exécutable : tests/carto/cas_visibilite.yml. $t0$ $c0$;
    EXECUTE $c1$ COMMENT ON COLUMN main.personne_visibilite_carto.est_cn IS 'Est conseiller numérique : au moins une affectation main.personne_affectations_emploi de source idposte active (V196). Pilote le libellé « Conseiller Numerique ».' $c1$;
    EXECUTE $c2$ COMMENT ON COLUMN main.personne_visibilite_carto.a_ete_cn IS 'A été ou est conseiller numérique : identifiant CoNum renseigné (conseiller_numerique_id ou cn_pg_id), jamais effacé. Pilote le critère 4 emploi_autorise : un ex-CN doit garder un emploi actif hors Aidants Connect (V196, ancien sens de est_cn).' $c2$;
END
$mig$;

NOTIFY pgrst, 'reload schema';

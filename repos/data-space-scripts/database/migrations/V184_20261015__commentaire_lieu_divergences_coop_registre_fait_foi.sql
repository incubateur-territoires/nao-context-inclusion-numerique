-- Le registre des lieux fait foi (SEPT #2102, chantier #2101).
--
-- La coop double-écrit chaque modification de lieu dans coop.lieu_inclusion
-- ET dans main.lieu_inclusion, et lit le registre ; MIN modifie désormais les
-- lieux coop au registre seul. Le filet quotidien ne réaligne plus le
-- registre sur la table coop (etl/load/registre_lieux_coop.py).
--
-- La description de la vue (V176) annonçait un état nominal « uniquement des
-- lignes contact.* » : c'est faux depuis #2102, les corrections MIN y créent
-- des écarts légitimes, que la coop présente à ses médiateurs dans sa modale
-- d'écart. Seule la description change ; la vue est inchangée.
--
-- Garde (pattern V176) : la vue n'existe pas sur l'instance fraîche du job
-- CI test_migration (pas de schéma coop).

DO $commentaire$
BEGIN
    IF to_regclass('main.lieu_divergences_coop') IS NOT NULL THEN
        COMMENT ON VIEW main.lieu_divergences_coop IS
            'SEPT #1724 — une ligne par (lieu coop vivant, champ où le référentiel '
            'diverge de la fiche coop). Les listes vides {} et NULL sont '
            'équivalentes (V166 — les écritures Prisma coop posent [], '
            'l''historique porte NULL). coop.lieu_inclusion.site_web est lu '
            'par to_jsonb, texte ou liste (V176 — la coop le convertit en text[]). '
            'Le registre fait foi (SEPT #2102) : un écart n''est pas une anomalie, '
            'c''est en général une correction faite au registre hors de la coop '
            '(MIN), que la coop présente à ses médiateurs ; le filet ne réaligne plus.';
    END IF;
END
$commentaire$;

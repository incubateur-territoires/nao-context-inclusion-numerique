-- SEPT #2390 : la fusion de structures MIN échoue en 42501 « permission denied
-- for table mediateurs ».
-- MIN (min_scalingo) a le droit UPDATE sur coop.activites (V142) pour repointer
-- structure_employeuse_main_id lors d'une fusion. Mais les triggers de compteurs
-- posés par la Coop sur coop.activites (et les tables liées) appellent des
-- fonctions coop.compteurs_apres_* qui mettent à jour coop.mediateurs,
-- coop.lieu_inclusion, coop.tags et coop.beneficiaires avec les droits de
-- l'appelant. min_scalingo n'a que SELECT sur ces tables. Ces triggers sont par
-- instruction : ils s'exécutent même quand l'UPDATE ne touche aucune ligne, donc
-- toutes les fusions échouent.
-- Correctif : les fonctions de compteurs passent en SECURITY DEFINER (exécutées
-- avec les droits de leur propriétaire, sonum), avec un search_path figé. Le
-- rôle qui écrit une activité n'a plus besoin d'écrire lui-même dans les tables
-- de compteurs. Aucun droit supplémentaire pour min_scalingo.
-- Les fonctions compteurs_garder_* (gardes en lecture seule) et compteurs_lignes
-- (générateur de SQL) ne sont pas concernées.
-- ⚠️ Un CREATE OR REPLACE FUNCTION de ces fonctions côté Coop les remettrait en
-- SECURITY INVOKER sans prévenir : il faudrait alors rejouer cette migration.
-- Bloc défensif : le schéma coop appartient à la Coop (Prisma), les fonctions
-- peuvent ne pas exister sur un environnement (CI, base neuve).
DO $$
DECLARE
  fonction text;
BEGIN
  FOREACH fonction IN ARRAY ARRAY[
    'coop.compteurs_apres_accompagnements()',
    'coop.compteurs_apres_activite_coordination()',
    'coop.compteurs_apres_activite_coordination_tags()',
    'coop.compteurs_apres_activite_tags()',
    'coop.compteurs_apres_activites()',
    'coop.compteurs_apres_beneficiaires()'
  ] LOOP
    IF to_regprocedure(fonction) IS NOT NULL THEN
      EXECUTE format('ALTER FUNCTION %s SECURITY DEFINER SET search_path = pg_catalog, coop', fonction);
    END IF;
  END LOOP;
END
$$;

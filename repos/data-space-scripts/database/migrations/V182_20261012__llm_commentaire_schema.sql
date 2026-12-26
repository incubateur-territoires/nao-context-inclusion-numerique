-- ============================================================
-- V182 – Commentaire de schéma `llm` : les règles transverses, en un seul endroit
-- ============================================================
-- V172 a commenté chaque vue du schéma `llm`, et V173/V178/V179 ont porté le
-- schéma à 38 vues. Mais les règles les plus importantes sont TRANSVERSES :
-- elles portent sur plusieurs tables à la fois et n'apparaissaient donc en
-- entier nulle part — chaque commentaire de vue n'en portait que son morceau.
-- Or l'outil ingère ces commentaires (vérifié : la description qu'il affiche
-- pour min.postes_conseiller_numerique_synthese est mot pour mot le
-- COMMENT ON VIEW de cette vue).
--
-- Le texte est dérivé de la documentation, et doit rester d'accord avec elle :
--   * docs/reference/regles/cycle-de-vie-lieux-personnes.md § 1.5
--     (lieux et personnes : fusion = suppression physique) ;
--   * docs/reference/regles/cycle-de-vie-structures-membres.md § 1
--     (structures administratives et membres : autre sémantique) ;
--   * le garde-fou d'exécution posé par V180.
-- Le manifeste docs/reference/regles/cycle-de-vie.gardes.yml garde les objets
-- `llm.`, `nao_ro` (T-09) et `audit.structure_merge_log` (S-01) : toucher ces
-- objets sans toucher la documentation déclenche `docs-guard`.
--
-- Sans accent : même convention que V172 pour les commentaires lus par des
-- outils qui ne les gèrent pas tous correctement.
-- Pas de NOTIFY pgrst : on ne touche pas au schéma api.*
-- ============================================================

COMMENT ON SCHEMA llm IS
  'Vues en lecture seule pour l''outil LLM de support, sans donnee nominative '
  '(V102/V103/V172, perimetre etendu par V173/V178/V179). '
  'REGLE TRANSVERSE — rien n''est supprime physiquement. Une entite qui semble '
  'avoir disparu est dans l''un de ces quatre etats : deleted_at non nul '
  '(structures administratives, lieux, personnes) ; membre.statut = ''supprimer'' '
  'avec date_suppression ; utilisateur.is_supprime ; ou absorbee par une fusion. '
  'Une requete sans resultat ne prouve donc PAS l''inexistence : verifier les '
  'quatre avant de conclure. '
  'FUSIONS — deux semantiques. Lieux et personnes : la perdante est supprimee '
  'physiquement. Structures administratives : la perdante reste en base, '
  'seulement marquee (deleted_at), et ses identifiants passent au gagnant. Dans '
  'les deux cas, seul le journal d''audit (structure_merge_log / '
  'personne_merge_log) porte le lien entre perdante et gagnante — aucune colonne '
  'metier ne le donne. '
  'IDENTIFIANTS — ceux des structures administratives et ceux des lieux '
  'd''inclusion se recouvrent : un nombre nu est ambigu, dire toujours de quelle '
  'table il vient. Un meme SIRET porte souvent plusieurs lignes (siege, '
  'antennes, ligne recreee apres une fusion). '
  'MAILLE — verifier que la maille d''une vue repond bien a la question posee : '
  'le COMMENT ON VIEW l''annonce, et une vue de synthese ne compte pas forcement '
  'ce que compte sa table source. '
  'EXECUTION — les requetes de ce role sont bornees (V180 : statement_timeout '
  '2 min, lock_timeout 10 s, transactions idle coupees). Preferer des agregats '
  'cadres ; un COUNT DISTINCT sur plusieurs millions de lignes sera annule. '
  'RESTITUTION — les identites sont masquees par conception : designer les '
  'acteurs par identifiant, role et departement, ne jamais inventer un nom ou un '
  'courriel, signaler quand la reponse exige une identite absente de ces vues, '
  'et donner la requete SQL qui fonde la reponse.';

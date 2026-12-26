-- ============================================================
-- V195 – SEPT #2218 : mémoire d'appariement des segments externes
-- ============================================================
-- La mémoire d'appariement (V152) ne retenait que les segments rattachés à un
-- lieu coop : une recomposition d'identifiant purement externe créait donc une
-- nouvelle ligne à côté de la fiche existante. La méthode 'segment_externe'
-- porte désormais les segments des fiches non coop.
--
-- Distincte de 'segment_coop' parce que sa valeur de preuve l'est : elle dit
-- « ce segment était porté par cette fiche », pas « une fusion amont les a
-- reliés ». Une décision ou une preuve coop prime donc sur elle à l'ingestion.
--
-- Lecteurs vérifiés : MIN ne lit que les statuts a_valider, valide et rejete ;
-- llm.lieu_appariement et dataviz.lieu_appariements_a_valider ne filtrent pas
-- sur la méthode. Aucune donnée n'est écrite ici.

ALTER TABLE main.lieu_appariement
    DROP CONSTRAINT lieu_appariement_methode_check,
    ADD CONSTRAINT lieu_appariement_methode_check
        CHECK (methode IN ('segment_coop', 'similarite', 'segment_externe'));

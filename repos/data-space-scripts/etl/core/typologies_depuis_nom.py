r"""Typologies d'un lieu déduites de son nom — portage de la librairie
`@gouvfr-anct/lieux-de-mediation-numerique` 3.0.1
(`src/deduplication/typologies-depuis-nom`), utilisée par la déduplication
nationale pour décider si deux lieux peuvent être fusionnés.

Table générée depuis le fichier de la librairie, motifs dans le même ordre.
Seule adaptation : `\w`/`\W` sont restreints à l'ASCII, comme en JavaScript
sans drapeau `u` ; Python les étendrait aux lettres accentuées. La casse est
ignorée sur tout l'Unicode, comme le `/i` JavaScript.
"""

# fmt: off
TYPOLOGIES_DEPUIS_NOM = (
    ("BIB", (
        'm[ée]diath[èeé]que',
        'bibl?ioth[èeé]que',
        'Mediathquete',
        'Mediathque',
        'Médiathqèue',
        'Médiatthèque',
    )),
    ("TIERS_LIEUX", (
        'tiers[\\s-]lieu',
        'cowork',
    )),
    ("ML", (
        'mission locale',
        'mis local',
    )),
    ("MDS", (
        '(?:^|[^A-Za-z0-9_])MDSI?(?:[^A-Za-z0-9_]|$)',
        '(?:^|[^A-Za-z0-9_])MSD(?:[^A-Za-z0-9_]|$)',
        '(?:^|[^A-Za-z0-9_])EDS(?:[^A-Za-z0-9_]|$)',
        'maison du d[ée]partement',
        '(?:maison|espace|centre) d[eé]partementale?s? des? (?:la )?solidarit[eé]s?',
        '(?:maison|espace|centre) d[eé]partementale?s? de proximit[eé]',
        '(?:maison|espace|centre) des? (?:la )?solidarit[eé]s? d[eé]partementale?s?',
    )),
    ("CHRS", (
        "centre d'h[eé]bergement et de r[eé]insertion sociale",
    )),
    ("CHU", (
        "Centre (?:d')?h[ée]bergement (?:d')?urgence",
    )),
    ("CAF", (
        "caisse d[’'\\s]allocations familiales",
        '(?:^|\\s)CAF(?:\\s|@|$)',
    )),
    ("CADA", (
        'CADA\\s',
        "centre d'accueil (?:pour )?demandeurs? d'Asile",
    )),
    ("CAARUD", (
        'CAARUD',
    )),
    ("CD", (
        '^CON?SEIL DEP',
        'CDAD',
    )),
    ("CDAS", (
        '^CDAS(?:\\s|$)',
        "Maison Départementale d'Action Sociale",
    )),
    ("CFP", (
        'Finances Publiques',
        'Finances Public',
    )),
    ("RS_FJT", (
        '(?:^|[^A-Za-z0-9_])FJT(?:[^A-Za-z0-9_]|$)',
    )),
    ("ACI", (
        '^ACI\\s',
        "Chantier d'Insertion",
    )),
    ("ASSO", (
        '(?:^|[^A-Za-z0-9_])ASS(?:[^A-Za-z0-9_]|$)',
        '(?:^|[^A-Za-z0-9_])ASSOC(?:[^A-Za-z0-9_]|$)',
        'association',
        'emma[üu]s',
        'secours populaire',
        'croix[\\s-]Rouge',
        'secours catholique',
        'restos du c(?:oe|œ)ur',
        'familles? rurales?',
        "LIGUE (?:DE L[\\s']|D')?ENSEIGNEMENT",
        'Konexio',
        'Groupe SOS',
        'APF\\s',
        'ASSO\\s',
        'associatif',
        'Coallia',
        'Restaurants du Coeur',
        '(?:^|[^A-Za-z0-9_])AFR(?:[^A-Za-z0-9_]|$)',
    )),
    ("CD", (
        'conseil d[eé]partemental',
    )),
    ("CC", (
        '^communaut[ée] (?:des? )?(?:inter)?com(?:munes?)?',
        '^cdc(?:[^A-Za-z0-9_]|$)',
        '^cc(?:[^A-Za-z0-9_]|$)',
    )),
    ("CCAS", (
        '(?:^|[^A-Za-z0-9_])ccas(?:[^A-Za-z0-9_]|$)',
        '(?:^|[^A-Za-z0-9_])c\\.c\\.a\\.s(?:[^A-Za-z0-9_]|$)',
        'c(?:en)?tr?e com(?:munal)? action social',
        "centre communal.? d[’'\\s]action social",
    )),
    ("CCONS", (
        'CONSULAT',
    )),
    ("CIAS", (
        '(?:^|[^A-Za-z0-9_])CIAS(?:[^A-Za-z0-9_]|$)',
        "centre intercommunal d[’'\\s]actions? sociale",
    )),
    ("CIDFF", (
        '(?:^|[^A-Za-z0-9_])CIDFF(?:[^A-Za-z0-9_]|\\d|$)',
    )),
    ("CITMET", (
        "Cit[ée] de l'Emploi",
        'CJM',
        'Cit[ée] des M[ée]tiers',
    )),
    ("CMP", (
        '(?:^|[^A-Za-z0-9_])CMP(?:[^A-Za-z0-9_]|\\d|$)',
        'Centre Médico Psychologique',
    )),
    ("CMS", (
        '^CMS(?:\\s|$)',
        '^PMS(?:\\s|$)',
        '(?:Centre|P[oô]le|Relais|Permanence)[^A-Za-z0-9_]m[ée]dic(?:o|aux)[^A-Za-z0-9_]Socia(?:l|ux)',
    )),
    ("CPAM", (
        '(?:^|[^A-Za-z0-9_])CPAM(?:[^A-Za-z0-9_]|$)',
        "CAISSE PRIMAIRE D?[’' ]?ASSURANCE MALADIE",
    )),
    ("CPH", (
        '(?:^|[^A-Za-z0-9_])CPH(?:[^A-Za-z0-9_]|$)',
        "Centre provisoire d'Hébergement",
    )),
    ("CS", (
        '(?:^|[^A-Za-z0-9_])CS(?:[^A-Za-z0-9_]|$)',
        '(?:espace|c(?:en)?tre)s? (?:socia(?:l|ux)|soc[^A-Za-z0-9_])',
    )),
    ("CSAPA", (
        '(?:^|[^A-Za-z0-9_])CSAPA(?:[^A-Za-z0-9_]|$)',
    )),
    ("CSC", (
        '(?:^|[^A-Za-z0-9_])CSC(?:[^A-Za-z0-9_]|$)',
        'soci(?:o|al)[^A-Za-z0-9_]?cul?turel',
        'Sociale? et Culturel(?:le)?',
        'Culturel(?:le)? et Sociale?',
        'Centres? Culturels?',
    )),
    ("DEPT", (
        '(?:^|[^A-Za-z0-9_])DPT(?:[^A-Za-z0-9_]|$)',
        '^D[ée]partement(?:[^A-Za-z0-9_]|$)',
    )),
    ("E2C", (
        '(?:^|[^A-Za-z0-9_])[ée]cole deuxième chance(?:[^A-Za-z0-9_]|$)',
    )),
    ("EI", (
        '(?:^|[^A-Za-z0-9_])EI(?:[^A-Za-z0-9_]|$)',
    )),
    ("ENM", (
        '(?:^|[^A-Za-z0-9_])Bus(?:[^A-Za-z0-9_]|$)',
        'Van numérique',
    )),
    ("EPCI", (
        '(?:^|[^A-Za-z0-9_])EPCI(?:[^A-Za-z0-9_]|$)',
        'Intercommunalité',
    )),
    ("EPI", (
        '(?:^|[^A-Za-z0-9_])EPI(?:[^A-Za-z0-9_]|$)',
        'Esp[a@]ce (?:Public )?(?:Internet|Informatique|Connecté)',
    )),
    ("EPIDE", (
        '(?:^|[^A-Za-z0-9_])EPIDE(?:[^A-Za-z0-9_]|$)',
    )),
    ("EPN", (
        '(?:^|[^A-Za-z0-9_])EPN(?:[^A-Za-z0-9_]|$)',
        '(?:Espace|[ée]tablissement)s?(?: Publi(?:c|que))? (?:Multim[ée]dia|Num[ée]riques?)',
        'Cyber[^A-Za-z0-9_]?(?:base|centre|espace)',
    )),
    ("ES", (
        '[ée]picerie (?:bar|sociale|solidaire)',
    )),
    ("ESAT", (
        '(?:^|[^A-Za-z0-9_])ESAT(?:[^A-Za-z0-9_]|$)',
    )),
    ("ESS", (
        '[ée]conomique Social et Solidaire',
    )),
    ("ETTI", (
        'travail temporaire',
    )),
    ("EVS", (
        '(?:^|[^A-Za-z0-9_])EVS(?:[^A-Za-z0-9_]|$)',
        '(?:Espace|Centre) de Vie Sociale',
    )),
    ("FABLAB", (
        '(?:^|[^A-Za-z0-9_])FAB[^A-Za-z0-9_]?(?:LAB|AT)(?:[^A-Za-z0-9_]|$)',
        'Atelier de fabrication numérique',
    )),
    ("FT", (
        'france travail',
        'p[ôo]le emploi',
    )),
    ("GEIQ", (
        "Groupement (?:local )?(?:d')?Employeurs",
        "Groupement pour l'Insertion",
    )),
    ("HUDA", (
        '(?:^|[^A-Za-z0-9_])HUDA(?:[^A-Za-z0-9_]|$)',
    )),
    ("LA_POSTE", (
        'la\\s?poste',
        'poste\\s',
        'Agence (?:communale )?postale',
        'Bureau de poste',
    )),
    ("MDE", (
        "Maison de l'emploi",
        "Maison de l'économie",
    )),
    ("MDH", (
        'Maison des Habitant',
        '(?:^|[^A-Za-z0-9_])MJH(?:[^A-Za-z0-9_]|$)',
        '(?:^|[^A-Za-z0-9_])MDH(?:[^A-Za-z0-9_]|$)',
    )),
    ("MDPH", (
        '(?:^|[^A-Za-z0-9_])MDPH(?:[^A-Za-z0-9_]|$)',
        'Maison D[ée]p(?:artementale des)? Personnes Handicap[ée]es',
    )),
    ("MJC", (
        '(?:^|[^A-Za-z0-9_])MJC(?:[^A-Za-z0-9_]|$)',
        '(?:^|[^A-Za-z0-9_])M\\.J\\.C(?:[^A-Za-z0-9_]|$)',
        'maison (?:des? )?jeunes,? (?:et |& )?(?:de )?(?:la )?culture',
    )),
    ("MQ", (
        'maison de quartier',
    )),
    ("MSAP", (
        '(?:^|[^A-Za-z0-9_])MSAP(?:[^A-Za-z0-9_]|$)',
        '(?:Maison|Relais) des? Services?',
    )),
    ("MSA", (
        '(?:^|[^A-Za-z0-9_])MSA(?:[^A-Za-z0-9_]|$)',
        'Mutualité Sociale Agricole',
    )),
    ("MUNI", (
        '(?:^|[^A-Za-z0-9_])Municipalité(?:[^A-Za-z0-9_]|$)',
        '(?:^|[^A-Za-z0-9_])mairie(?:[^A-Za-z0-9_]|$)',
        '(?:^|[^A-Za-z0-9_])maire(?:[^A-Za-z0-9_]|$)',
        '^commune(?:[^A-Za-z0-9_]|$)',
        '^CA\\s',
        '\\sAgglo(?:m[ée]ration)?$',
        'Agglom[ée]ration d',
        'Communaut[ée] (?:d[^A-Za-z0-9_])?Agglom[ée]ration',
        "^ville d[eu']",
        'h[oô]tel de ville',
        'marie de\\s',
    )),
    ("OIL", (
        'intermédiation locative',
    )),
    ("PAD", (
        'Acc[èe]s aux? Droit',
        'Justice et du Droit',
        'Maison du droit',
    )),
    ("PENSION", (
        'Pension de famille',
    )),
    ("PI", (
        "Point d'information",
        'Point Info',
    )),
    ("PIJ_BIJ", (
        '(?:^|[^A-Za-z0-9_])BIJ(?:[^A-Za-z0-9_]|$)',
        'info(?:rmation)?s? jeune',
        '(?:^|[^A-Za-z0-9_])PIJ(?:[^A-Za-z0-9_]|$)',
        '(?:^|[^A-Za-z0-9_])CRIJ(?:[^A-Za-z0-9_]|$)',
        'point accueil jeunesse',
        'Espace jeune',
    )),
    ("PIMMS", (
        '(?:^|[^A-Za-z0-9_])PIMMS(?:[^A-Za-z0-9_]|$)',
        'point information mediation multi services',
    )),
    ("PJJ", (
        'JUDICIAIRE JEUNESSE',
    )),
    ("PLIE", (
        '^PLIE(?:[^A-Za-z0-9_]|$)',
    )),
    ("PREF", (
        'Pr[ée]fecture',
    )),
    ("REG", (
        '^R[ée]gion',
    )),
    ("RESSOURCERIE", (
        'Ressourcerie',
    )),
    ("RS_FJT", (
        'Résidence Sociale',
        'Foyer des? Jeunes Travailleurs',
    )),
    ("SCP", (
        'Club prévention',
    )),
    ("SPIP", (
        '(?:^|[^A-Za-z0-9_])SPIP(?:[^A-Za-z0-9_]|$)',
        "Service Pénitentiaire D'Insertion et de Probation",
    )),
    ("UDAF", (
        '(?:^|[^A-Za-z0-9_])UDAF(?:[^A-Za-z0-9_]|\\d|$)',
    )),
    ("AFPA", (
        '(?:^|[^A-Za-z0-9_])AFPA(?:[^A-Za-z0-9_]|$)',
    )),
    ("CHRS", (
        '(?:^|[^A-Za-z0-9_])CHRS(?:[^A-Za-z0-9_]|$)',
    )),
    ("MDE", (
        '(?:^|[^A-Za-z0-9_])MDE(?:[^A-Za-z0-9_]|$)',
        "maison[A-Za-z0-9_\\s',]+de l[’'\\s]emploi",
    )),
    ("CCONS", (
        "chambre[A-Za-z0-9_\\s']+agriculture",
        "chambre[A-Za-z0-9_\\s']+m[ée]tiers[A-Za-z0-9_\\s']+artisanat",
        "chambre[A-Za-z0-9_\\s']+commerce[A-Za-z0-9_\\s']+industrie",
        '(?:^|[^A-Za-z0-9_])CCI(?:[^A-Za-z0-9_]|$)',
    )),
    ("CAP_EMPLOI", (
        'cap emploi',
    )),
    ("UDAF", (
        '(?:^|[^A-Za-z0-9_])UDAF(?:[^A-Za-z0-9_]|$)',
        'union des associations familiales',
    )),
    ("RFS", (
        '(?:^|[^A-Za-z0-9_])EFS(?:[^A-Za-z0-9_]|$)',
        '(?:^|[^A-Za-z0-9_])MFS(?:[^A-Za-z0-9_]|$)',
        'frances?[\\s-]services?',
        "Fixe Bruay-sur-l'Escaut\\s{2}\\( D[ée]partement du Nord\\)",
        "Folschviller - Antenne de L'H[ôo]pital",
        'Communaut[eé] de communes Vaison Ventoux',
    )),
)
# fmt: on

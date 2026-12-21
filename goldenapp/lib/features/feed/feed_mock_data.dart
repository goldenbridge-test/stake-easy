import '../../app_theme.dart';
import 'models/feed_models.dart';

// Données factices du fil : créateurs et publications inventés, aucun appel
// réseau. Les dates sont relatives à l'ouverture de l'app.

abstract final class FeedMockData {
  static const me = Creator(
    id: 'me',
    name: 'Vous',
    initials: 'V',
    color: AppColors.primaryBlue,
    followers: 186,
    following: 42,
    likes: 1240,
  );

  static const lea = Creator(
    id: 'lea',
    name: 'Léa Marchand',
    initials: 'LM',
    color: AppColors.primaryBlue,
    verified: true,
    bio:
        'Analyse on-chain : flux des exchanges, réserves, positions des baleines. '
        'Des graphiques sourcés, pas de signaux.',
    attributes: ['Détient du BTC', 'Trade chaque semaine', '4,2 ans'],
    following: 212,
    followers: 48300,
    likes: 31200,
    pinnedPostId: 'p2',
  );

  static const atlas = Creator(
    id: 'atlas',
    name: 'Atlas Macro',
    initials: 'AM',
    color: AppColors.violet,
    verified: true,
    bio: 'Taux, dollar, liquidité : ce qui bouge les marchés avant la crypto.',
    attributes: ['Actualités', '6,1 ans'],
    following: 18,
    followers: 126400,
    likes: 88900,
  );

  static const yanis = Creator(
    id: 'yanis',
    name: 'Yanis Okafor',
    initials: 'YO',
    color: AppColors.success,
    bio: 'DeFi et rendements. Je teste les protocoles avec de petits montants avant d\'en parler.',
    attributes: ['Détient de l\'ETH', 'Staking', '2,8 ans'],
    following: 301,
    followers: 9800,
    likes: 7400,
  );

  static const carnet = Creator(
    id: 'carnet',
    name: 'Le Carnet DeFi',
    initials: 'CD',
    color: AppColors.secondaryBlue,
    verified: true,
    bio: 'Une fiche par protocole : risques, audits, frais. Mise à jour chaque lundi.',
    attributes: ['Pédagogie', '3,5 ans'],
    following: 64,
    followers: 21700,
    likes: 15300,
  );

  static const camille = Creator(
    id: 'camille',
    name: 'Camille Roux',
    initials: 'CR',
    color: AppColors.gold,
    verified: true,
    bio: 'Swing trading sur BTC et SOL. Je publie mes entrées, mes sorties et mes erreurs.',
    attributes: ['Détient du SOL', 'Trade chaque jour', '5,1 ans'],
    following: 139,
    followers: 79400,
    likes: 46100,
    pinnedPostId: 'p5',
  );

  static const sami = Creator(
    id: 'sami',
    name: 'Sami Benali',
    initials: 'SB',
    color: AppColors.secondaryBlue,
    bio: 'Validateur indépendant. Staking, sécurité des clés, coûts réels.',
    attributes: ['Staking', '1,9 an'],
    following: 88,
    followers: 3100,
    likes: 2600,
  );

  static const flux = Creator(
    id: 'flux',
    name: 'Flux Hebdo',
    initials: 'FH',
    color: AppColors.secondaryBlue,
    verified: true,
    bio: 'Les faits de la semaine en crypto, sourcés et datés.',
    attributes: ['Actualités', '2,3 ans'],
    following: 5,
    followers: 54200,
    likes: 19800,
  );

  static const nadia = Creator(
    id: 'nadia',
    name: 'Nadia Ferrand',
    initials: 'NF',
    color: AppColors.success,
    bio: 'Gestion du risque et taille de position. Débutants bienvenus.',
    attributes: ['Pédagogie', '3 ans'],
    following: 156,
    followers: 12900,
    likes: 9100,
  );

  static const creators = [lea, atlas, yanis, carnet, camille, sami, flux, nadia];

  /// Créateurs suivis au premier lancement.
  static const initialFollowing = {'lea', 'carnet'};

  static List<Post> posts(DateTime now) {
    DateTime ago({int minutes = 0, int hours = 0, int days = 0}) =>
        now.subtract(Duration(minutes: minutes, hours: hours, days: days));

    return [
      Post(
        id: 'p1',
        author: camille,
        createdAt: ago(minutes: 18),
        text:
            'Entrée partielle sur \$SOL après le retest des 182\u00A0\$. Stop sous 171\u00A0\$, '
            'objectif sur la zone des 205\u00A0\$. Je renforce seulement si la clôture '
            'journalière tient au-dessus de 186\u00A0\$.',
        label: 'Analyse',
        media: const PostMedia(kind: MediaKind.candles, seed: 7, caption: 'SOL/USDT · 4 h'),
        trade: const TradeCard(pair: 'SOL/USDT', isBuy: true, total: 1240.5),
        coins: const [CoinTag('SOL', 1.88), CoinTag('BTC', -0.92)],
        reposts: 14,
        views: 12400,
        reactions: const {Reaction.like: 211, Reaction.bullish: 64, Reaction.insightful: 12},
      ),
      Post(
        id: 'p2',
        author: lea,
        createdAt: ago(hours: 2),
        text:
            'Les réserves de \$BTC sur les exchanges viennent de toucher leur plus bas '
            'depuis 2018. Moins de BTC disponibles à la vente, ce n\'est pas un signal '
            'd\'achat en soi : une bonne partie part vers des ETF et des conservateurs.\n\n'
            'Ce que je surveille cette semaine :\n'
            '1. les sorties nettes des trois plus gros exchanges\n'
            '2. le ratio des stablecoins sur les exchanges\n'
            '3. les transferts des portefeuilles dormants depuis plus de 5 ans\n\n'
            'Fil complet avec les sources en réponse. #onchain #bitcoin',
        media: const PostMedia(
          kind: MediaKind.lineChart,
          seed: 3,
          caption: 'Réserves BTC des exchanges',
        ),
        coins: const [CoinTag('BTC', -0.92)],
        reposts: 38,
        views: 28700,
        reactions: const {Reaction.like: 402, Reaction.insightful: 151, Reaction.bullish: 40},
      ),
      Post(
        id: 'p3',
        author: atlas,
        createdAt: ago(hours: 3),
        text:
            'La banque centrale américaine laisse ses taux inchangés. Le dollar recule '
            'de 0,4\u00A0% dans l\'heure, l\'or et \$BTC montent ensemble.',
        isNews: true,
        coins: const [CoinTag('BTC', 1.12), CoinTag('ETH', 0.82)],
        reposts: 96,
        views: 64100,
        reactions: const {Reaction.like: 530, Reaction.bullish: 120},
      ),
      Post(
        id: 'p4',
        author: yanis,
        createdAt: ago(hours: 5),
        text:
            'Tester un protocole avant d\'y mettre de l\'argent, ma méthode en 4 minutes : '
            'audit, ancienneté du contrat, liquidité réelle, droits de l\'admin. #DeFi',
        media: const PostMedia(kind: MediaKind.video, seed: 4, caption: '4:12'),
        reposts: 5,
        views: 3600,
        reactions: const {Reaction.like: 12},
      ),
      Post(
        id: 'p5',
        author: camille,
        createdAt: ago(hours: 7),
        text:
            '« Si j\'avais acheté 1 000\u00A0\$ de \$ETH en 2017… » Oui, mais vous auriez aussi '
            'traversé une baisse de 94\u00A0% en 2018. Le rendement passé ne dit rien de votre '
            'capacité à tenir pendant la baisse.\n\n'
            'Avant de regarder un graphique sur 8 ans, demandez-vous combien vous pouvez '
            'perdre sans vendre au pire moment.',
        label: 'À vérifier',
        coins: const [CoinTag('ETH', 0.82)],
        reposts: 21,
        views: 9100,
        reactions: const {Reaction.like: 188, Reaction.insightful: 47},
      ),
      Post(
        id: 'p6',
        author: carnet,
        createdAt: ago(hours: 9),
        text:
            'Fiche de la semaine : le staking liquide. Vous recevez un jeton qui représente '
            'vos ETH stakés et vous pouvez l\'utiliser ailleurs. Le risque : ce jeton peut '
            'décrocher de l\'ETH en cas de panique. #staking',
        media: const PostMedia(
          kind: MediaKind.quote,
          seed: 6,
          caption: 'Un jeton de staking liquide vaut ce que vaut sa sortie.',
        ),
        coins: const [CoinTag('ETH', 0.82), CoinTag('LDO', -2.41)],
        reposts: 17,
        views: 7800,
        reactions: const {Reaction.like: 96, Reaction.insightful: 70},
      ),
      Post(
        id: 'p7',
        author: nadia,
        createdAt: ago(hours: 11),
        text: 'Taille de position : combien risquez-vous par trade ?',
        poll: const Poll(
          options: ['Moins de 1\u00A0%', '1 à 2\u00A0%', '3 à 5\u00A0%', 'Plus de 5\u00A0%'],
          votes: [412, 655, 231, 98],
        ),
        reposts: 9,
        views: 5200,
        reactions: const {Reaction.like: 64},
      ),
      Post(
        id: 'p8',
        author: flux,
        createdAt: ago(hours: 13),
        text:
            'Un réseau de couche 2 annonce une panne de 47 minutes sur son séquenceur. '
            'Les fonds n\'ont pas été touchés, les retraits ont repris à 14 h 20.',
        isNews: true,
        reposts: 44,
        views: 22300,
        reactions: const {Reaction.like: 140, Reaction.bearish: 61},
      ),
      Post(
        id: 'p9',
        author: sami,
        createdAt: ago(hours: 15),
        text:
            'Ce qu\'un validateur coûte vraiment par mois : serveur, sauvegarde, '
            'surveillance, et le temps passé à mettre à jour. Le rendement brut affiché '
            'n\'inclut aucun de ces postes.',
        repostOf: 'p6',
        reposts: 3,
        views: 1800,
        reactions: const {Reaction.like: 31, Reaction.insightful: 9},
      ),
      Post(
        id: 'p10',
        author: lea,
        createdAt: ago(hours: 20),
        text:
            'Les stablecoins sur les exchanges remontent pour la troisième semaine. '
            'C\'est de la liquidité prête à acheter, ou à servir de garantie. #onchain',
        media: const PostMedia(
          kind: MediaKind.lineChart,
          seed: 11,
          caption: 'Stablecoins sur exchanges',
        ),
        coins: const [CoinTag('USDC', 0.01)],
        reposts: 12,
        views: 9900,
        reactions: const {Reaction.like: 150, Reaction.bullish: 33},
      ),
      Post(
        id: 'p11',
        author: atlas,
        createdAt: ago(days: 1, hours: 1),
        text: 'Inflation de la zone euro à 2,1\u00A0% sur un an, en ligne avec les attentes.',
        isNews: true,
        reposts: 27,
        views: 18300,
        reactions: const {Reaction.like: 98},
      ),
      Post(
        id: 'p12',
        author: camille,
        createdAt: ago(days: 1, hours: 3),
        text:
            'Sortie de la moitié de ma position \$BTC à 98 400\u00A0\$. Le reste court avec un '
            'stop remonté au prix d\'entrée.',
        trade: const TradeCard(pair: 'BTC/USDT', isBuy: false, total: 4920),
        coins: const [CoinTag('BTC', -0.92)],
        reposts: 8,
        views: 11200,
        reactions: const {Reaction.like: 260, Reaction.hot: 18},
      ),
      Post(
        id: 'p13',
        author: yanis,
        createdAt: ago(days: 1, hours: 6),
        text:
            'Pool de liquidité ETH/USDC : sur 30 jours, les frais touchés couvrent à peine '
            'la perte d\'impermanence. Le rendement affiché ne la compte pas. #DeFi',
        media: const PostMedia(
          kind: MediaKind.lineChart,
          seed: 21,
          caption: 'Frais et perte, 30 jours',
        ),
        coins: const [CoinTag('ETH', 0.82), CoinTag('USDC', 0.01)],
        reposts: 6,
        views: 4100,
        reactions: const {Reaction.like: 72, Reaction.insightful: 25},
      ),
      Post(
        id: 'p14',
        author: flux,
        createdAt: ago(days: 1, hours: 9),
        text:
            'Les ETF bitcoin au comptant enregistrent 412 M\$ d\'entrées nettes hier, '
            'quatrième jour positif d\'affilée.',
        isNews: true,
        coins: const [CoinTag('BTC', 1.12)],
        reposts: 61,
        views: 33400,
        reactions: const {Reaction.like: 310, Reaction.bullish: 140},
      ),
      Post(
        id: 'p15',
        author: nadia,
        createdAt: ago(days: 2),
        text:
            'Trois règles que je donne à chaque débutant :\n'
            '1. Jamais plus de 2\u00A0% du capital sur un trade.\n'
            '2. Le stop se place avant l\'entrée, pas après.\n'
            '3. Une perte ne se rattrape pas en doublant la mise.',
        reposts: 52,
        views: 15600,
        reactions: const {Reaction.like: 480, Reaction.insightful: 130},
      ),
      Post(
        id: 'p16',
        author: carnet,
        createdAt: ago(days: 2, hours: 4),
        text:
            'Avant de connecter votre wallet à un site : vérifiez l\'adresse, refusez les '
            'autorisations illimitées, et révoquez celles que vous n\'utilisez plus.',
        media: const PostMedia(kind: MediaKind.video, seed: 16, caption: '2:47'),
        reposts: 33,
        views: 8700,
        reactions: const {Reaction.like: 205},
      ),
      Post(
        id: 'p17',
        author: sami,
        createdAt: ago(days: 3),
        text:
            'Récompenses de staking du mois : 0,31\u00A0% net après frais du validateur. '
            'Moins que l\'affiche, plus qu\'un compte courant.',
        coins: const [CoinTag('ETH', 0.82)],
        reposts: 2,
        views: 1300,
        reactions: const {Reaction.like: 22},
      ),
      Post(
        id: 'p18',
        author: lea,
        createdAt: ago(days: 3, hours: 5),
        text:
            'Les baleines (plus de 1 000 BTC) ont ajouté 47 000\u00A0\$BTC en un mois. '
            'Accumulation lente, sans pic de volume.',
        media: const PostMedia(kind: MediaKind.candles, seed: 18, caption: 'BTC/USDT · 1 j'),
        coins: const [CoinTag('BTC', -0.92)],
        reposts: 41,
        views: 25100,
        reactions: const {Reaction.like: 377, Reaction.bullish: 90},
      ),
      Post(
        id: 'p19',
        author: atlas,
        createdAt: ago(days: 4),
        text:
            'Le rendement du Trésor américain à 10 ans repasse sous 4\u00A0%. '
            'Historiquement, la crypto suit la liquidité avec quelques semaines de retard.',
        isNews: true,
        reposts: 19,
        views: 14800,
        reactions: const {Reaction.like: 121},
      ),
      Post(
        id: 'p20',
        author: yanis,
        createdAt: ago(days: 5),
        text: 'Quelle part de votre portefeuille est stakée ?',
        poll: const Poll(
          options: ['Rien', 'Moins d\'un quart', 'La moitié', 'Presque tout'],
          votes: [310, 402, 188, 77],
        ),
        reposts: 4,
        views: 2900,
        reactions: const {Reaction.like: 41},
      ),
    ];
  }

  /// Réponses existantes, par publication.
  static Map<String, List<Reply>> replies(DateTime now) {
    DateTime ago({int minutes = 0, int hours = 0}) =>
        now.subtract(Duration(minutes: minutes, hours: hours));

    return {
      'p1': [
        Reply(
          id: 'r1',
          author: nadia,
          createdAt: ago(minutes: 9),
          text:
              'Stop à 171\u00A0\$ pour une entrée à 182\u00A0\$ : quelle taille de position pour rester sous 1\u00A0% de risque ?',
          likes: 14,
          children: [
            Reply(
              id: 'r2',
              author: camille,
              createdAt: ago(minutes: 4),
              text:
                  'Environ 9\u00A0% du capital sur ce trade, donc un peu moins de 1\u00A0% à risque.',
              likes: 22,
            ),
          ],
        ),
        Reply(
          id: 'r3',
          author: yanis,
          createdAt: ago(minutes: 6),
          text: 'Même lecture. La zone des 186\u00A0\$ a déjà rejeté deux fois.',
          likes: 5,
        ),
      ],
      'p2': [
        Reply(
          id: 'r4',
          author: atlas,
          createdAt: ago(hours: 1),
          text: 'Les sorties vers les ETF expliquent une bonne partie du mouvement depuis janvier.',
          likes: 31,
        ),
        Reply(
          id: 'r5',
          author: sami,
          createdAt: ago(minutes: 40),
          text: 'Vous excluez les adresses des conservateurs de votre calcul ?',
          likes: 3,
          children: [
            Reply(
              id: 'r6',
              author: lea,
              createdAt: ago(minutes: 25),
              text: 'Oui, celles qui sont identifiées. La liste est dans le fil.',
              likes: 9,
            ),
          ],
        ),
      ],
      'p7': [
        Reply(
          id: 'r7',
          author: carnet,
          createdAt: ago(hours: 3),
          text: '1\u00A0% maximum, et 0,5\u00A0% sur les nouvelles stratégies.',
          likes: 18,
        ),
      ],
    };
  }

  /// Variations du jour pour les puces ajoutées à la rédaction.
  static const market = [
    CoinTag('BTC', -0.92),
    CoinTag('ETH', 0.82),
    CoinTag('SOL', 1.88),
    CoinTag('BNB', 0.35),
    CoinTag('USDC', 0.01),
    CoinTag('LDO', -2.41),
  ];
}

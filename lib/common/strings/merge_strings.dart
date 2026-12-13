// --- Lume Merge -------------------------------------------------------------

const String mergeTitle = 'Lume Merge';

const String mergeHudEnergy = 'Energia';
const String mergeHudCoins = 'Moedas';
const String mergeHudRecharge = 'Recarregar energia';

const String mergeGeneratorEasel = 'Cavalete';
const String mergeGeneratorGlobe = 'Globo';
const String mergeGeneratorNoEnergy = 'Sem energia';
const String mergeGeneratorBoardFull = 'Tabuleiro cheio';
const String mergeGeneratorEaselLockedHint = 'Estágio 1 do museu';
const String mergeGeneratorGlobeLockedHint = 'Estágio 2 do museu';

// Board.
const String mergeBoardFull = 'Tabuleiro cheio';

// Orders.
const String mergeOrderReady = 'Pronto para entregar';
const String mergeOrderInProgress = 'Em andamento';

// Entry points.
const String mergeHomeCardTitle = 'Construa seu Museu do Conhecimento';
const String mergeHomeCardDescription =
    'Junte peças, atenda pedidos e monte sua coleção.';
const String mergeHubTileTitle = 'Lume Merge';
const String mergeHubTileDescription = 'Junte peças e construa seu museu.';

// Board screen.
const String mergeLoadError = 'Não foi possível abrir o Lume Merge.';
const String mergeOfflineTitle = 'Sem conexão';
const String mergeOfflineMessage =
    'O Lume Merge precisa de internet. Conecte-se e tente de novo.';
const String mergeRetry = 'Tentar de novo';

// Order delivery.
const String mergeDeliveryDelivering = 'Entregando pedido...';
const String mergeDeliveryMissingItems =
    'Faltam peças no tabuleiro para este pedido.';
const String mergeDeliveryRejected = 'Este pedido não pode mais ser entregue.';
const String mergeDeliveryFailed =
    'Não foi possível entregar o pedido. Tente de novo.';
const String mergeDeliveryDismiss = 'Fechar';
const String mergeDeliveryTitle = 'Pedido entregue!';
const String mergeDeliveryReactionLine =
    'Era exatamente o que eu precisava. Obrigado!';
const String mergeDeliveryCuriosityTitle = 'Você sabia?';
const String mergeDeliveryCoinsLabel = 'Moedas recebidas';
const String mergeDeliveryContinue = 'Continuar';

// Museum screen.
const String mergeMuseumTitle = 'Museu';
const String mergeMuseumLevelLabel = 'Nível do museu';
String mergeMuseumLevelOf(int stage, int total) => 'Estágio $stage de $total';
const String mergeMuseumStageReached = 'Desbloqueado';
const String mergeMuseumStageNext = 'Próximo estágio';
const String mergeMuseumStageLocked = 'Bloqueado';
const String mergeMuseumUnlocksTitle = 'Libera';
const String mergeMuseumUnlockAction = 'Desbloquear estágio';
String mergeMuseumMissingCoins(int coins) => 'Faltam $coins moedas';
const String mergeMuseumComplete = 'Museu completo';
const String mergeMuseumUnlockError =
    'Não foi possível desbloquear o estágio. Tente de novo.';
const String mergeMuseumUnlockGeneratorEasel = 'Gerador: Cavalete';
const String mergeMuseumUnlockGeneratorGlobe = 'Segundo gerador: Globo';
const String mergeMuseumUnlockWingPainting = 'Nova ala: Pintura';
const String mergeMuseumUnlockWingHistory = 'Nova ala: História';
const String mergeMuseumUnlockHallGrand = 'Novo salão: Grande Salão';

// New discovery modal.
const String mergeDiscoveryBanner = 'Nova descoberta!';
const String mergeDiscoveryCuriosityLabel = 'Curiosidade';
const String mergeDiscoveryLearnMore = 'Quer saber mais?';
const String mergeDiscoveryClose = 'Continuar';

// Board feedback.
const String mergeFeedbackBoardFull =
    'Tabuleiro cheio. Junte peças para abrir espaço.';
const String mergeFeedbackNoEnergy = 'Sem energia. Recarregue para continuar.';
const String mergeFeedbackGeneratorLocked =
    'Este gerador ainda está bloqueado.';
const String mergeFeedbackSpawnFailed =
    'Não foi possível criar a peça. Tente de novo.';
// Recharge checklist screen.
const String mergeRechargeTitle = 'Recarregar energia';
const String mergeRechargeLuminho = 'Luminho';
const String mergeRechargeLineEmpty =
    'Sua energia acabou! Aprenda algo novo e eu devolvo energia para você '
    'continuar.';
const String mergeRechargeLine =
    'Aprender dá energia! Escolha uma atividade e volte para juntar mais '
    'peças.';
const String mergeRechargeLineFull =
    'Sua energia está cheia. Quando precisar, é só voltar aqui!';
const String mergeRechargeActivitiesTitle = 'Atividades recomendadas';
const String mergeRechargeCardRead = 'Ler um card de curiosidade';
const String mergeRechargeSubmodule = 'Concluir um submódulo';
const String mergeRechargeMinigame = 'Jogar um minigame';
const String mergeRechargeDailyChallenge = 'Completar o desafio do dia';
String mergeRechargeProgress(int energy, int max) => '$energy de $max';
String mergeRechargeReward(int amount) => '+$amount';

// Discoveries album.
const String mergeAlbumTitle = 'Álbum de descobertas';
const String mergeAlbumEntry = 'Abrir álbum';
const String mergeAlbumSummaryLabel = 'Descobertas';
String mergeAlbumProgress(int found, int total) => '$found/$total';
const String mergeAlbumNotFound = 'Ainda não encontrado';
const String mergeAlbumEmpty = 'Nenhuma coleção disponível ainda.';
const String mergeAlbumItemClose = 'Fechar';
const String mergeAlbumCollectionRenaissance = 'Renascimento';
const String mergeAlbumCollectionImpressionism = 'Impressionismo';
const String mergeAlbumCollectionEurope = 'Europa';
const String mergeAlbumCollectionAmericas = 'Américas';

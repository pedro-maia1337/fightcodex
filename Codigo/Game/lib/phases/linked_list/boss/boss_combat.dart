/// Módulo 14/15 — the numeric model behind the fight (HP, phases, cadence).
///
/// Kept as plain data + pure functions in its own file, deliberately free
/// of Flame imports, so the rules the design doc pins down (the 100-66 /
/// 65-33 / 32-0 phase bands, the exposed windows, what each attack costs
/// the player) can be unit-tested without booting a game, and so the
/// components below only ever *consume* them.
///
/// **Módulo 15 (playtest correction pass)** cut the attack roster down to
/// two primitives — `RemoverNo` and `InserirNo` — so everything here that
/// described Corrente Restritiva, Lista Dupla, Nó Órfão or Ciclo
/// Corrompido is gone with it. The phases survive unchanged in *meaning*
/// (three bands, same HP thresholds); what differs between them now is
/// only cadence and combination, never mechanics.
///
/// Nothing here touches the section 2.3 scale calibration or the wagon
/// state machine.
library;

/// The three phases of the fight.
///
/// Bands are expressed as fractions of [bossMaxHp] exactly as the design
/// doc writes them in percentages:
///  * `fase1` — 100%..66%
///  * `fase2` — 65%..33%
///  * `fase3` — 32%..0%
///
/// Módulo 15: the labels no longer promise a new *mechanic* per phase,
/// because there isn't one. They name the cadence, which is the only
/// thing that actually changes.
enum BossPhase {
  fase1,
  fase2,
  fase3;

  /// Human-readable label used by the HUD.
  String get label => switch (this) {
        BossPhase.fase1 => 'FASE 1 — um nó por vez',
        BossPhase.fase2 => 'FASE 2 — cadência acelerada',
        BossPhase.fase3 => 'FASE 3 — remove e insere em sequência',
      };
}

/// Lower bound (inclusive) of the phase-1 band, as a fraction of max HP.
const double bossPhase1LowerBound = 0.66;

/// Lower bound (inclusive) of the phase-2 band, as a fraction of max HP.
const double bossPhase2LowerBound = 0.33;

/// Which phase a boss at [hpFraction] (0..1) is in.
BossPhase phaseForHpFraction(double hpFraction) {
  if (hpFraction >= bossPhase1LowerBound) {
    return BossPhase.fase1;
  }
  if (hpFraction >= bossPhase2LowerBound) {
    return BossPhase.fase2;
  }
  return BossPhase.fase3;
}

/// Boss hit points.
///
/// Padronizado com o boss da Árvore Binária (`treeBossMaxHp` = 36, pisos
/// 24/12): 12 era pouco — com o combo de espada o boss caía em poucas
/// janelas. Cada fase vale 12 de HP: 36..25 é a fase 1, 24..13 a fase 2 e
/// 12..1 a fase 3.
const int bossMaxHp = 36;

/// HP em que cada fase termina — o "piso" de cada ato, igual à Árvore. Um
/// golpe nunca atravessa um piso: o dano para nele, a janela fecha e a
/// transição de fase começa.
const List<int> bossPhaseFloors = [24, 12];

/// O piso de HP da [phase] (0 para a última).
int bossFloorFor(BossPhase phase) =>
    phase.index < bossPhaseFloors.length ? bossPhaseFloors[phase.index] : 0;

/// A fase de um boss com [hp] pontos de vida: chegar ao piso de uma fase
/// já é estar na seguinte (como os atos da Árvore).
BossPhase phaseForHp(int hp) {
  for (final phase in BossPhase.values) {
    if (hp > bossFloorFor(phase)) return phase;
  }
  return BossPhase.fase3;
}

/// Dano do golpe 1 da espada e do golpe 2 (finalizador) — os mesmos números
/// da Árvore (`treeSwingDamage` / `treeFinisherDamage`).
const int bossSwingDamage = 1;
const int bossFinisherDamage = 2;

/// Quanto dura a animação de troca de fase. Durante ela o boss está
/// invulnerável e não ataca: a janela de punição fecha no golpe que cruzou
/// o piso e só reabre depois do próximo combo.
const double bossPhaseTransitionDuration = 2.0;

// The player's own numbers (`playerMaxHp`, `playerAttackDamage`,
// `playerInvulnerabilityDuration`, the stagger) live in
// `shared/player/player_combat_config.dart` — they describe the player,
// not this boss. Every source of damage below costs exactly 1.

/// Damage for standing on the wagon `RemoverNo` drops, charged the instant
/// the floor stops being solid (`Player.onSupportLost`). This is the
/// pre-existing fall hook, not a new hitbox — Mudança 1 (a) is explicit
/// that the removal must reuse it.
const int removerNoDamage = 1;

/// Damage for actually falling out of the arena. Routed through the
/// pre-existing `Player.onDeath` extension hook rather than a second death
/// path (design doc section 10.2, item 3).
const int quedaDamage = 1;

/// Damage `InserirNo` deals to a player who was standing on the wagon that
/// fell off the far end of the line.
const int inserirNoDamage = 1;

/// How long the boss stays vulnerable after the push.
///
/// Was 1.5s (Módulo 14). Playtest: the push that opens the window is the
/// same push that carries a player standing on slot 0 one slot *away* from
/// the boss, so 1.5s barely covered the jump back — the only damage window
/// in the fight was mostly spent travelling. 2.5s leaves ~1s of actual
/// swinging after the return jump.
///
/// Correção 2: um golpe da espada dura ~0.32s (6 frames de 0.07s / 1.3), e
/// a janela tem que caber 2, no máximo 3 golpes. O empurrão joga quem está
/// no slot 0 um vagão para longe, então o tempo inclui o pulo de volta.
const double bossExposedAfterInsercao = 2.0;

/// How long the boss stays vulnerable after being hit while already
/// exposed — the stagger that lets a player chain a couple of hits inside
/// one window instead of one hit ending it.
const double bossExposedAfterHit = 0.25;

/// Quantos golpes a janela de punição aceita antes de fechar sozinha, por
/// mais tempo que ainda reste — é o que garante "2, no máximo 3 golpes"
/// qualquer que seja a janela.
const int bossMaxHitsPerWindow = 3;

// ---------------------------------------------------------------------------
// Cadence — the *only* thing that separates the three phases (Mudança 1).
//
// Every field below is a number, not a capability: no phase unlocks an
// attack, a direction, a node or a pointer that another phase lacks. A
// reader comparing two [PhaseCadence]s should be able to say "faster, and
// more of the same" and nothing else.
// ---------------------------------------------------------------------------

/// Seconds of breathing room between one combo's recovery window closing
/// and the next combo's telegraph (phase 1; later phases scale it).
///
/// Módulo 16: was 4.2s between single attacks with no window in between.
/// Now every combo ends in a punish window, so the idle gap is shorter —
/// the fight alternates "boss attacks / player's turn" instead of long
/// stretches of waiting.
///
/// Correção: 2.4 -> 1.6. As janelas de punição ficaram mais longas, então o
/// respiro entre combos pode ser mais curto sem deixar a luta sufocante —
/// o ritmo fica "combo / sua vez / combo" sem tempo morto.
const double baseAttackInterval = 1.6;

/// How one phase paces the two primitives.
class PhaseCadence {
  /// Seconds of telegraph before an attack executes. Phase 1 is the
  /// 1.2-1.5s window the brief asks for; later phases compress it by their
  /// speed factor.
  final double telegraphMin;
  final double telegraphMax;

  /// Seconds between the end of one attack and the start of the next.
  final double interval;

  /// How many holes `RemoverNo` may leave open at once. Never lets two of
  /// them be adjacent — that rule lives in the slot selection and is not
  /// a function of the phase (Mudança 1 (a): "sob nenhuma circunstância,
  /// em nenhuma fase").
  final int maxSimultaneousHoles;

  /// How many `InserirNo`s the boss may chain back to back.
  final int maxChainedInsertions;

  /// Whether the boss may follow a `RemoverNo` immediately with an
  /// `InserirNo`. Still only the two primitives — this is a combination,
  /// not a third attack.
  final bool canChainRemoveThenInsert;

  const PhaseCadence({
    required this.telegraphMin,
    required this.telegraphMax,
    required this.interval,
    required this.maxSimultaneousHoles,
    required this.maxChainedInsertions,
    required this.canChainRemoveThenInsert,
  });

  /// Seconds between the beats of a chained sequence — deliberately much
  /// shorter than [interval], because a chain is meant to read as one
  /// attack with two halves, not as two attacks that happened to be close.
  double get chainGap => 0.35;
}

/// Phase 1 — one attack at a time, 1.2-1.5s telegraph.
const PhaseCadence cadenceFase1 = PhaseCadence(
  telegraphMin: 1.2,
  telegraphMax: 1.5,
  interval: baseAttackInterval,
  maxSimultaneousHoles: 1,
  maxChainedInsertions: 1,
  canChainRemoveThenInsert: false,
);

/// Phase 2 — "~30% mais rápido", up to two (non-adjacent) holes, and
/// insertions chained twice in a row.
///
/// 0.7x is that 30%, applied uniformly to both the telegraph and the
/// interval so the *shape* of the beat is preserved and only its tempo
/// moves: 1.2 -> 0.84, 1.5 -> 1.05, 4.2 -> 2.94.
const double phase2SpeedFactor = 0.7;
const PhaseCadence cadenceFase2 = PhaseCadence(
  telegraphMin: 1.2 * phase2SpeedFactor,
  telegraphMax: 1.5 * phase2SpeedFactor,
  interval: baseAttackInterval * phase2SpeedFactor,
  maxSimultaneousHoles: 2,
  maxChainedInsertions: 2,
  canChainRemoveThenInsert: false,
);

/// Phase 3 — maximum cadence, and `RemoverNo -> InserirNo` back to back.
///
/// 0.55x of the phase-1 numbers: 1.2 -> 0.66, 1.5 -> 0.825, 4.2 -> 2.31.
/// The telegraph stays above the ~0.5s floor below which a wind-up stops
/// being readable at all, which is the point past which "faster" would
/// become "unfair" rather than "harder".
const double phase3SpeedFactor = 0.55;
const PhaseCadence cadenceFase3 = PhaseCadence(
  telegraphMin: 1.2 * phase3SpeedFactor,
  telegraphMax: 1.5 * phase3SpeedFactor,
  interval: baseAttackInterval * phase3SpeedFactor,
  maxSimultaneousHoles: 2,
  maxChainedInsertions: 2,
  canChainRemoveThenInsert: true,
);

PhaseCadence cadenceFor(BossPhase phase) => switch (phase) {
      BossPhase.fase1 => cadenceFase1,
      BossPhase.fase2 => cadenceFase2,
      BossPhase.fase3 => cadenceFase3,
    };

/// Beat between the boss's attacks, for callers that only want the number.
double attackIntervalFor(BossPhase phase) => cadenceFor(phase).interval;

/// The two primitives the boss has. There is no third one, and Mudança 1
/// says there must never be: this enum is the enforcement point — an
/// attack that does not fit one of these two names has nowhere to live.
enum BossAttack {
  removerNo,
  inserirNo;

  String get label =>
      this == BossAttack.removerNo ? 'RemoverNo' : 'InserirNo';
}

/// Outcome of a player attack, resolved by the combat controller.
enum AttackOutcome {
  /// Real damage landed — the boss was inside its `exposed` window.
  hit,

  /// The boss was not exposed. Cuphead rule: outside the punish window the
  /// boss simply does not take damage.
  missInvulnerable,
}

// ---------------------------------------------------------------------------
// Combos (Módulo 16)
// ---------------------------------------------------------------------------

/// The boss's attack *sequences*, built only from the two primitives.
///
/// Módulo 15 cut the roster to [BossAttack.removerNo] and
/// [BossAttack.inserirNo] and the type system keeps it that way. What made
/// the fight feel flat was not the roster but the rhythm: a strict
/// remove/insert alternation at a fixed interval, and a single punish
/// window that only opened after an insertion. Combos fix the rhythm:
///
/// * each one is a short, readable sequence with a name the HUD shows;
/// * **each one ends in a recovery window** (the boiler overheats) sized to
///   how much the combo asked of the player — so the fight is a loop of
///   "survive the combo, then punish";
/// * which combos a phase can draw is derived from its [PhaseCadence]
///   (how many holes at once, whether insertions or remove+insert may
///   chain), so phases still differ only in cadence and combination.
enum BossCombo {
  /// One removal, aimed at the player's wagon.
  corte([BossAttack.removerNo], 1.6, 'CORTE'),

  /// Two removals: the player's wagon, then the one they would flee to.
  varredura([BossAttack.removerNo, BossAttack.removerNo], 1.8, 'VARREDURA'),

  /// One head insertion (its window is the insertion's own).
  empurrao([BossAttack.inserirNo], bossExposedAfterInsercao, 'EMPURRAO'),

  /// Two head insertions back to back.
  empurraoDuplo(
    [BossAttack.inserirNo, BossAttack.inserirNo],
    bossExposedAfterInsercao + 0.2,
    'EMPURRAO DUPLO',
  ),

  /// A hole opens, then the rail shifts it towards the player.
  cortaEEmpurra(
    [BossAttack.removerNo, BossAttack.inserirNo],
    bossExposedAfterInsercao + 0.3,
    'CORTA E EMPURRA',
  );

  const BossCombo(this.steps, this.recoveryWindow, this.label);

  final List<BossAttack> steps;

  /// Seconds the boss stays exposed once the combo is over.
  final double recoveryWindow;

  final String label;

  bool get removes => steps.contains(BossAttack.removerNo);

  /// Whether [cadence] allows this combo.
  bool isAvailableIn(PhaseCadence cadence) => switch (this) {
        BossCombo.corte || BossCombo.empurrao => true,
        BossCombo.varredura => cadence.maxSimultaneousHoles >= 2,
        BossCombo.empurraoDuplo => cadence.maxChainedInsertions >= 2,
        BossCombo.cortaEEmpurra => cadence.canChainRemoveThenInsert,
      };

  /// Base draw weight; the director adjusts it by where the player is.
  double get baseWeight => switch (this) {
        BossCombo.corte => 3,
        BossCombo.varredura => 3,
        BossCombo.empurrao => 3,
        BossCombo.empurraoDuplo => 2,
        BossCombo.cortaEEmpurra => 3,
      };
}

/// Picks the next combo: weighted, never the same one twice in a row, and
/// biased by the player's position on the list — a player camping by the
/// boss (slots 0-1) draws pushes and cuts at the head; a player far down
/// the list draws the sweep that chases them.
///
/// Pure function (no Flame), so the rule is testable on its own.
BossCombo pickCombo({
  required PhaseCadence cadence,
  required BossCombo? previous,
  required int playerSlot,
  required int slotCount,
  required bool canRemove,
  required double roll,
}) {
  final options = <BossCombo, double>{};
  for (final combo in BossCombo.values) {
    if (!combo.isAvailableIn(cadence)) continue;
    if (combo.removes && !canRemove) continue;
    var weight = combo.baseWeight;
    final nearHead = playerSlot <= 1;
    final farDown = playerSlot >= slotCount ~/ 2;
    if (nearHead &&
        (combo == BossCombo.empurrao || combo == BossCombo.empurraoDuplo)) {
      weight *= 2;
    }
    if (farDown && combo == BossCombo.varredura) {
      weight *= 2;
    }
    if (combo == previous) {
      weight = 0;
    }
    if (weight > 0) options[combo] = weight;
  }
  if (options.isEmpty) {
    return BossCombo.empurrao; // always legal: an insertion never fails.
  }
  final total = options.values.fold<double>(0, (a, b) => a + b);
  var cursor = roll.clamp(0.0, 0.999999) * total;
  for (final entry in options.entries) {
    cursor -= entry.value;
    if (cursor < 0) return entry.key;
  }
  return options.keys.last;
}

// ---------------------------------------------------------------------------
// Projéteis de acompanhamento (Brasa da Locomotiva / Ponteiro Solto)
// ---------------------------------------------------------------------------
//
// Não são ataques: não entram em [BossAttack] nem em [BossCombo]. São
// consequências visíveis das duas primitivas — a locomotiva cospe brasas
// enquanto junta pressão para o InserirNo, e o elo que o RemoverNo arrebenta
// sai voando como bumerangue. O roster continua com dois nomes.

/// Dano de pisar numa brasa acesa sobre um vagão.
const int brasaDamage = 1;

/// Dano de ser atingido pelo elo solto do RemoverNo.
const int ponteiroSoltoDamage = 1;

/// Dano que o elo rebatido pela espada causa ao voltar no boss — só conta
/// dentro da janela `exposed`, pelo mesmo `boss.takeDamage()` de sempre.
const int ponteiroRebatidoDamage = 1;

/// Quantas brasas a chaminé cospe durante o apito de um InserirNo.
int brasasPorInsercao(BossPhase phase) => switch (phase) {
      BossPhase.fase1 => 1,
      BossPhase.fase2 => 2,
      BossPhase.fase3 => 3,
    };

/// Só os vagões perto da cabeça recebem brasas: elas punem quem fica
/// acampado no slot 0 esperando o empurrão, não o trilho inteiro.
const int brasaAlcanceSlots = 4;

/// Tempo de voo da brasa (do topo da chaminé ao teto do vagão), em segundos,
/// e quanto ela queima depois de pousar.
const double brasaFlightTime = 0.75;
const double brasaBurnTime = 1.1;

/// Quanto tempo o alerta no teto fica sozinho antes da primeira brasa sair
/// da chaminé — o aviso precisa ser lido antes de existir o cometa.
const double brasaAlertLead = 0.35;

/// Velocidade inicial do elo solto (px/s) por fase, e quantos slots ele
/// percorre antes de dar a volta.
double ponteiroSoltoSpeed(BossPhase phase) => switch (phase) {
      BossPhase.fase1 => 620,
      BossPhase.fase2 => 720,
      BossPhase.fase3 => 820,
    };

double ponteiroSoltoAlcanceSlots(BossPhase phase) => switch (phase) {
      BossPhase.fase1 => 2.2,
      BossPhase.fase2 => 2.8,
      BossPhase.fase3 => 3.4,
    };

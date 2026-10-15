-- Schema do banco do jogo (baseado em docs/BD-GAME.png)
-- Dialeto: SQLite (compatível com PostgreSQL com pequenos ajustes de tipos)

PRAGMA foreign_keys = ON;

-- ---------------------------------------------------------------
-- Jogador
-- ---------------------------------------------------------------
CREATE TABLE player (
    id     INTEGER PRIMARY KEY AUTOINCREMENT,
    nome   TEXT    NOT NULL,
    email  TEXT    NOT NULL UNIQUE,
    senha  TEXT    NOT NULL,              -- armazenar apenas HASH da senha
    saldo  INTEGER NOT NULL DEFAULT 0 CHECK (saldo >= 0)
);

-- ---------------------------------------------------------------
-- Fases e progresso
-- ---------------------------------------------------------------
CREATE TABLE fase (
    id    INTEGER PRIMARY KEY AUTOINCREMENT,
    nome  TEXT NOT NULL
);

-- Uma linha só existe quando o jogador CONCLUI a fase.
-- Se rejogar, a linha é atualizada (data / quantidade_mortes).
CREATE TABLE progresso (
    id_fase           INTEGER NOT NULL,
    id_player         INTEGER NOT NULL,
    data              TEXT    NOT NULL DEFAULT (datetime('now')),  -- data da conclusão
    quantidade_mortes INTEGER NOT NULL DEFAULT 0 CHECK (quantidade_mortes >= 0),
    PRIMARY KEY (id_player, id_fase),
    FOREIGN KEY (id_fase)   REFERENCES fase(id)   ON DELETE CASCADE,
    FOREIGN KEY (id_player) REFERENCES player(id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------
-- Loja / inventário
-- ---------------------------------------------------------------
CREATE TABLE item (
    id     INTEGER PRIMARY KEY AUTOINCREMENT,
    nome   TEXT    NOT NULL,
    tipo   TEXT    NOT NULL,
    valor  INTEGER NOT NULL DEFAULT 0 CHECK (valor >= 0)
);

CREATE TABLE inventario (
    id_player    INTEGER NOT NULL,
    id_item      INTEGER NOT NULL,
    data_compra  TEXT    NOT NULL DEFAULT (datetime('now')),
    PRIMARY KEY (id_player, id_item),
    FOREIGN KEY (id_player) REFERENCES player(id) ON DELETE CASCADE,
    FOREIGN KEY (id_item)   REFERENCES item(id)   ON DELETE CASCADE
);

-- ---------------------------------------------------------------
-- Conquistas
-- ---------------------------------------------------------------
CREATE TABLE conquista (
    id         INTEGER PRIMARY KEY AUTOINCREMENT,
    nome       TEXT NOT NULL,
    descricao  TEXT,
    logo       TEXT                      -- caminho/URL da imagem
);

CREATE TABLE player_conquista (
    id_player     INTEGER NOT NULL,
    id_conquista  INTEGER NOT NULL,
    data          TEXT    NOT NULL DEFAULT (datetime('now')),
    PRIMARY KEY (id_player, id_conquista),
    FOREIGN KEY (id_player)    REFERENCES player(id)    ON DELETE CASCADE,
    FOREIGN KEY (id_conquista) REFERENCES conquista(id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------
-- NPCs e quizzes
-- ---------------------------------------------------------------
CREATE TABLE npc (
    id    INTEGER PRIMARY KEY AUTOINCREMENT,
    nome  TEXT NOT NULL,
    x     REAL NOT NULL,
    y     REAL NOT NULL
);

CREATE TABLE quiz (
    id      INTEGER PRIMARY KEY AUTOINCREMENT,
    nome    TEXT    NOT NULL,
    id_npc  INTEGER NOT NULL,
    FOREIGN KEY (id_npc) REFERENCES npc(id) ON DELETE CASCADE
);

CREATE TABLE pergunta (
    id        INTEGER PRIMARY KEY AUTOINCREMENT,
    conteudo  TEXT    NOT NULL,
    id_quiz   INTEGER NOT NULL,
    FOREIGN KEY (id_quiz) REFERENCES quiz(id) ON DELETE CASCADE
);

-- Normalização do campo ALTERNATIVAS do diagrama (multivalorado).
CREATE TABLE alternativa (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    id_pergunta  INTEGER NOT NULL,
    texto        TEXT    NOT NULL,
    correta      INTEGER NOT NULL DEFAULT 0 CHECK (correta IN (0, 1)),
    FOREIGN KEY (id_pergunta) REFERENCES pergunta(id) ON DELETE CASCADE
);

CREATE TABLE resposta (
    id_pergunta     INTEGER NOT NULL,
    id_player       INTEGER NOT NULL,
    id_alternativa  INTEGER NOT NULL,    -- alternativa escolhida
    PRIMARY KEY (id_pergunta, id_player),
    FOREIGN KEY (id_pergunta)    REFERENCES pergunta(id)    ON DELETE CASCADE,
    FOREIGN KEY (id_player)      REFERENCES player(id)      ON DELETE CASCADE,
    FOREIGN KEY (id_alternativa) REFERENCES alternativa(id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------
-- Índices auxiliares
-- ---------------------------------------------------------------
CREATE INDEX idx_inventario_item   ON inventario(id_item);
CREATE INDEX idx_pconquista_conq   ON player_conquista(id_conquista);
CREATE INDEX idx_quiz_npc          ON quiz(id_npc);
CREATE INDEX idx_pergunta_quiz     ON pergunta(id_quiz);
CREATE INDEX idx_alternativa_perg  ON alternativa(id_pergunta);
CREATE INDEX idx_resposta_player   ON resposta(id_player);

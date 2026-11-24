CREATE TABLE save_slot (
    id_player       UUID         NOT NULL,
    slot            SMALLINT     NOT NULL,
    personagem_id   VARCHAR(50)  NOT NULL DEFAULT 'hero',
    saldo           INTEGER      NOT NULL DEFAULT 0,
    fases_vencidas  INTEGER      NOT NULL DEFAULT 0,
    dia_label       VARCHAR(40)  NOT NULL DEFAULT 'SEG 08:00',
    concluido       BOOLEAN      NOT NULL DEFAULT FALSE,
    estado_json     TEXT         NOT NULL DEFAULT '{}',
    atualizado_em   TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT pk_save_slot PRIMARY KEY (id_player, slot),
    CONSTRAINT fk_save_slot_player FOREIGN KEY (id_player) REFERENCES player (id) ON DELETE CASCADE,
    CONSTRAINT ck_save_slot_numero CHECK (slot BETWEEN 1 AND 3),
    CONSTRAINT ck_save_slot_saldo CHECK (saldo >= 0),
    CONSTRAINT ck_save_slot_fases CHECK (fases_vencidas >= 0)
);

CREATE INDEX idx_save_slot_player ON save_slot (id_player);

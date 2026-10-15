CREATE TABLE progresso (
    id_player          UUID        NOT NULL,
    id_fase            UUID        NOT NULL,
    data               TIMESTAMPTZ NOT NULL DEFAULT now(),
    quantidade_mortes  INTEGER     NOT NULL DEFAULT 0,
    CONSTRAINT pk_progresso PRIMARY KEY (id_player, id_fase),
    CONSTRAINT fk_progresso_player FOREIGN KEY (id_player) REFERENCES player (id) ON DELETE CASCADE,
    CONSTRAINT fk_progresso_fase   FOREIGN KEY (id_fase)   REFERENCES fase (id)   ON DELETE CASCADE,
    CONSTRAINT ck_progresso_mortes CHECK (quantidade_mortes >= 0)
);

CREATE INDEX idx_progresso_fase ON progresso (id_fase);

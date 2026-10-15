CREATE TABLE player_conquista (
    id_player     UUID        NOT NULL,
    id_conquista  UUID        NOT NULL,
    data          TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_player_conquista PRIMARY KEY (id_player, id_conquista),
    CONSTRAINT fk_pconquista_player   FOREIGN KEY (id_player)    REFERENCES player (id)    ON DELETE CASCADE,
    CONSTRAINT fk_pconquista_conquista FOREIGN KEY (id_conquista) REFERENCES conquista (id) ON DELETE CASCADE
);

CREATE INDEX idx_pconquista_conquista ON player_conquista (id_conquista);

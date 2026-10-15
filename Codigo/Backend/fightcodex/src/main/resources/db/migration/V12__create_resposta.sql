CREATE TABLE resposta (
    id_pergunta     UUID   NOT NULL,
    id_player       UUID   NOT NULL,
    id_alternativa  UUID   NOT NULL,
    CONSTRAINT pk_resposta PRIMARY KEY (id_pergunta, id_player),
    CONSTRAINT fk_resposta_pergunta    FOREIGN KEY (id_pergunta)    REFERENCES pergunta (id)    ON DELETE CASCADE,
    CONSTRAINT fk_resposta_player      FOREIGN KEY (id_player)      REFERENCES player (id)      ON DELETE CASCADE,
    CONSTRAINT fk_resposta_alternativa FOREIGN KEY (id_alternativa) REFERENCES alternativa (id) ON DELETE CASCADE
);

CREATE INDEX idx_resposta_player      ON resposta (id_player);
CREATE INDEX idx_resposta_alternativa ON resposta (id_alternativa);

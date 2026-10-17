CREATE TABLE resposta (
    id_pergunta     TEXT NOT NULL,
    id_alternativa  TEXT NOT NULL,
    CONSTRAINT pk_resposta PRIMARY KEY (id_pergunta),
    CONSTRAINT fk_resposta_pergunta    FOREIGN KEY (id_pergunta)    REFERENCES pergunta (id)    ON DELETE CASCADE,
    CONSTRAINT fk_resposta_alternativa FOREIGN KEY (id_alternativa) REFERENCES alternativa (id) ON DELETE CASCADE
);

CREATE INDEX idx_resposta_alternativa ON resposta (id_alternativa);

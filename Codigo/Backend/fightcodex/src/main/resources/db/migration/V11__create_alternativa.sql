CREATE TABLE alternativa (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    id_pergunta  UUID    NOT NULL,
    texto        TEXT    NOT NULL,
    correta      BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT fk_alternativa_pergunta FOREIGN KEY (id_pergunta) REFERENCES pergunta (id) ON DELETE CASCADE
);

CREATE INDEX idx_alternativa_pergunta ON alternativa (id_pergunta);

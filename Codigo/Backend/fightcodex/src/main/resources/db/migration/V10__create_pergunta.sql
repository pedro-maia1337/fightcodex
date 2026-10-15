CREATE TABLE pergunta (
    id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conteudo  TEXT   NOT NULL,
    id_quiz   UUID   NOT NULL,
    CONSTRAINT fk_pergunta_quiz FOREIGN KEY (id_quiz) REFERENCES quiz (id) ON DELETE CASCADE
);

CREATE INDEX idx_pergunta_quiz ON pergunta (id_quiz);

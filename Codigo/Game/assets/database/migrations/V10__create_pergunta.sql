CREATE TABLE pergunta (
    id        TEXT PRIMARY KEY NOT NULL DEFAULT (lower(hex(randomblob(4))) || '-' || lower(hex(randomblob(2))) || '-4' || substr(lower(hex(randomblob(2))), 2) || '-' || substr('89ab', 1 + (abs(random()) % 4), 1) || substr(lower(hex(randomblob(2))), 2) || '-' || lower(hex(randomblob(6)))),
    conteudo  TEXT NOT NULL,
    id_quiz   TEXT NOT NULL,
    CONSTRAINT fk_pergunta_quiz FOREIGN KEY (id_quiz) REFERENCES quiz (id) ON DELETE CASCADE
);

CREATE INDEX idx_pergunta_quiz ON pergunta (id_quiz);

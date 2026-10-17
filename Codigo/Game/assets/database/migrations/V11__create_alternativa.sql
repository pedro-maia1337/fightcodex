CREATE TABLE alternativa (
    id           TEXT PRIMARY KEY NOT NULL DEFAULT (lower(hex(randomblob(4))) || '-' || lower(hex(randomblob(2))) || '-4' || substr(lower(hex(randomblob(2))), 2) || '-' || substr('89ab', 1 + (abs(random()) % 4), 1) || substr(lower(hex(randomblob(2))), 2) || '-' || lower(hex(randomblob(6)))),
    id_pergunta  TEXT    NOT NULL,
    texto        TEXT    NOT NULL,
    correta      INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT fk_alternativa_pergunta FOREIGN KEY (id_pergunta) REFERENCES pergunta (id) ON DELETE CASCADE,
    CONSTRAINT ck_alternativa_correta  CHECK (correta IN (0, 1))
);

CREATE INDEX idx_alternativa_pergunta ON alternativa (id_pergunta);

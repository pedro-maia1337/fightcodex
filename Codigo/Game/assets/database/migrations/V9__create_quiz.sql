CREATE TABLE quiz (
    id      TEXT PRIMARY KEY NOT NULL DEFAULT (lower(hex(randomblob(4))) || '-' || lower(hex(randomblob(2))) || '-4' || substr(lower(hex(randomblob(2))), 2) || '-' || substr('89ab', 1 + (abs(random()) % 4), 1) || substr(lower(hex(randomblob(2))), 2) || '-' || lower(hex(randomblob(6)))),
    nome    TEXT NOT NULL,
    id_npc  TEXT NOT NULL,
    CONSTRAINT fk_quiz_npc FOREIGN KEY (id_npc) REFERENCES npc (id) ON DELETE CASCADE
);

CREATE INDEX idx_quiz_npc ON quiz (id_npc);

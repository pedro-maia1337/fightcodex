CREATE TABLE quiz (
    id      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nome    VARCHAR(100) NOT NULL,
    id_npc  UUID         NOT NULL,
    CONSTRAINT fk_quiz_npc FOREIGN KEY (id_npc) REFERENCES npc (id) ON DELETE CASCADE
);

CREATE INDEX idx_quiz_npc ON quiz (id_npc);

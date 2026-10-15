CREATE TABLE conquista (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nome       VARCHAR(100) NOT NULL,
    descricao  TEXT,
    logo       VARCHAR(500)
);

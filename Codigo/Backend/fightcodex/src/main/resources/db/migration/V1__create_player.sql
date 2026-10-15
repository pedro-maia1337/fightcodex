CREATE TABLE player (
    id     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nome   VARCHAR(100) NOT NULL,
    email  VARCHAR(255) NOT NULL,
    senha  VARCHAR(255) NOT NULL,
    saldo  INTEGER      NOT NULL DEFAULT 0,
    CONSTRAINT uq_player_email UNIQUE (email),
    CONSTRAINT ck_player_saldo CHECK (saldo >= 0)
);

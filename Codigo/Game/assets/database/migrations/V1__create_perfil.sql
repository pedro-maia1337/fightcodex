CREATE TABLE perfil (
    id     INTEGER PRIMARY KEY NOT NULL DEFAULT 1,
    nome   TEXT    NOT NULL,
    saldo  INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT ck_perfil_unico CHECK (id = 1),
    CONSTRAINT ck_perfil_saldo CHECK (saldo >= 0)
);

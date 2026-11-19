ALTER TABLE fase ADD COLUMN ordem INTEGER;

UPDATE fase SET ordem = 1 WHERE id = '42b4d01c-266f-4b78-b29e-8ea05e5dd9b8';
UPDATE fase SET ordem = 2 WHERE id = '3b0f5c1e-7a2d-4e8b-9f61-2c4d8a7e1b05';
UPDATE fase SET ordem = 3 WHERE id = 'a7c2e9d4-1f6b-4c3a-8e57-9d0b2f4a6c18';
UPDATE fase SET ordem = 4 WHERE id = '5e8d1a3f-9c4b-4b2e-a716-0f3c6d9e2a47';

ALTER TABLE fase ADD CONSTRAINT uq_fase_ordem UNIQUE (ordem);
ALTER TABLE fase ADD CONSTRAINT ck_fase_ordem CHECK (ordem IS NULL OR ordem > 0);

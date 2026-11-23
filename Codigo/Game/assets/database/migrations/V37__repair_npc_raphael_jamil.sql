-- Reparo da V33. Bancos em que a branch feat/logica-polimento rodou tiveram
-- a V33 dela (a conquista da Lógica) no lugar da V33 da main, então a
-- Raphael Jamil nunca foi inserida. Insere só se ela ainda não existir
-- (pelo id ou pelo nome), com os mesmos dados da V33.
INSERT INTO npc (id, nome, x, y)
SELECT 'b1000019-7d3b-4e91-8a52-6c0f9e2b4d19', 'Raphael Jamil', 4, 30
WHERE NOT EXISTS (
    SELECT 1 FROM npc
    WHERE id = 'b1000019-7d3b-4e91-8a52-6c0f9e2b4d19' OR nome = 'Raphael Jamil'
);

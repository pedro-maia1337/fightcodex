INSERT INTO quiz (id, nome, id_npc)
VALUES ('307f251f-0fe7-40a6-aa50-f501e8c8324c', 'Fundamentos de Programação', '4fc83074-ff49-4704-801d-0ad509a05cc4');

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('08b57ade-8ec0-4f6b-afa1-7fe667aae51e', 'Com x = 7, o que mostra o trecho: if (x > 10) escreva("A") else escreva("B")?', 'Como 7 > 10 é falso, o bloco do if é pulado e só o else executa.', '307f251f-0fe7-40a6-aa50-f501e8c8324c');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('75f81534-2c4f-45f0-a206-f86f809b5970', '08b57ade-8ec0-4f6b-afa1-7fe667aae51e', 'B', TRUE),
    ('34e2ad61-2c7e-4b95-b595-12d8314cf777', '08b57ade-8ec0-4f6b-afa1-7fe667aae51e', 'A', FALSE),
    ('0525c4fe-6389-4944-bdeb-4a97571fe779', '08b57ade-8ec0-4f6b-afa1-7fe667aae51e', 'A e depois B', FALSE),
    ('4894dbab-00a3-4688-9a44-65f5bd0e36f1', '08b57ade-8ec0-4f6b-afa1-7fe667aae51e', 'Nada é mostrado', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('ea7614a6-5ed3-404f-88b3-7d823dc7d23f', 'Um for começa com i = 0, repete enquanto i < 5 e faz i++ a cada volta. Quantas vezes o corpo roda?', 'O i vale 0, 1, 2, 3 e 4. Quando chega a 5, a condição i < 5 fica falsa e o laço para.', '307f251f-0fe7-40a6-aa50-f501e8c8324c');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('196eeff6-0fa6-42c7-b18e-a5c0fe907ecc', 'ea7614a6-5ed3-404f-88b3-7d823dc7d23f', '5 vezes', TRUE),
    ('70ba0d38-961d-4c14-acbf-3aa5cb32285b', 'ea7614a6-5ed3-404f-88b3-7d823dc7d23f', '4 vezes', FALSE),
    ('2148b6a8-97ac-4730-abd4-e02eade28c63', 'ea7614a6-5ed3-404f-88b3-7d823dc7d23f', '6 vezes', FALSE),
    ('cc867a00-0655-4ee4-8f1b-a4c320678cb3', 'ea7614a6-5ed3-404f-88b3-7d823dc7d23f', 'Infinitas vezes', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('fa62ba62-1c9c-479b-9499-f1f795bdc529', 'Se a condição de um while já é falsa na primeira verificação, o que acontece?', 'O while testa a condição ANTES de cada volta. Se ela começa falsa, o corpo nunca roda.', '307f251f-0fe7-40a6-aa50-f501e8c8324c');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('85891d6c-181d-4148-843f-0afff6578911', 'fa62ba62-1c9c-479b-9499-f1f795bdc529', 'O corpo não executa nenhuma vez', TRUE),
    ('af238156-06e6-4885-a6a6-8bfc4e82e540', 'fa62ba62-1c9c-479b-9499-f1f795bdc529', 'O corpo executa uma vez antes de parar', FALSE),
    ('6fff29c3-9abe-4546-b865-90022f0084b6', 'fa62ba62-1c9c-479b-9499-f1f795bdc529', 'O laço vira um laço infinito', FALSE),
    ('b3a1d8ab-0f5c-418e-a132-de7439f08ec6', 'fa62ba62-1c9c-479b-9499-f1f795bdc529', 'O programa para com erro', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('fd676a4a-8980-4ac9-acc4-c5a46ed5a50c', 'Qual operador compara se dois valores são IGUAIS?', 'Um = sozinho guarda um valor na variável (atribuição). Para comparar usamos ==.', '307f251f-0fe7-40a6-aa50-f501e8c8324c');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('f537ef1a-a7fc-4c5d-bec3-3fdf72f9fe5f', 'fd676a4a-8980-4ac9-acc4-c5a46ed5a50c', '==', TRUE),
    ('d20ebc0a-8453-4a4f-8f8f-3167eb30b033', 'fd676a4a-8980-4ac9-acc4-c5a46ed5a50c', '=', FALSE),
    ('9b03b932-c919-4ab0-b8ee-ee1f11db9be8', 'fd676a4a-8980-4ac9-acc4-c5a46ed5a50c', '!=', FALSE),
    ('ed34a391-1869-4e8b-8ed3-d4901a68877f', 'fd676a4a-8980-4ac9-acc4-c5a46ed5a50c', '=>', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('191507ed-d5a5-47e1-b35c-9ebd5a1cdb42', 'Por que o laço while (x < 10) { escreva(x) } nunca termina?', 'Nada dentro do laço muda o x, então x < 10 continua verdadeiro para sempre. Faltou o x = x + 1.', '307f251f-0fe7-40a6-aa50-f501e8c8324c');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('98878c23-8e77-4763-a4a2-3ed2766eb996', '191507ed-d5a5-47e1-b35c-9ebd5a1cdb42', 'Porque o x nunca muda dentro do laço', TRUE),
    ('5fa0d929-77b0-4bef-9d06-1a3e493bf051', '191507ed-d5a5-47e1-b35c-9ebd5a1cdb42', 'Porque um while só pode rodar 10 vezes', FALSE),
    ('83dea5be-5af4-4dc3-8749-75a67ad382a6', '191507ed-d5a5-47e1-b35c-9ebd5a1cdb42', 'Porque falta um else depois do while', FALSE),
    ('1ac4cf62-5ceb-4ff4-823a-8d535318b4e2', '191507ed-d5a5-47e1-b35c-9ebd5a1cdb42', 'Porque escreva não pode ficar dentro de um laço', FALSE);

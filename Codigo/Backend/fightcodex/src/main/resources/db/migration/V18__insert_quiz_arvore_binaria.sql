INSERT INTO quiz (id, nome, id_npc)
VALUES ('059b7ee0-44b3-418a-bcd2-596082d8bfc9', 'Árvore Binária', '6d1f3c2a-8b4e-4f7a-9c5d-2e8b7a1f4c30');

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('c11cfc48-548f-445b-80a1-6550669d7e22', 'Em uma árvore binária, quantos filhos um nó pode ter no máximo?', 'Binária vem de dois: no máximo um filho à esquerda e um à direita. Nós sem filhos são folhas.', '059b7ee0-44b3-418a-bcd2-596082d8bfc9');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('15effc82-4672-409b-a286-a164ee9483bb', 'c11cfc48-548f-445b-80a1-6550669d7e22', 'Dois filhos', TRUE),
    ('fb5309f6-d25f-450b-b86c-ca5b77b37406', 'c11cfc48-548f-445b-80a1-6550669d7e22', 'Um filho', FALSE),
    ('03e9fd88-7188-4798-b92a-b1067353892c', 'c11cfc48-548f-445b-80a1-6550669d7e22', 'Três filhos', FALSE),
    ('cd1db1f3-725b-4835-b24a-869c537d0a35', 'c11cfc48-548f-445b-80a1-6550669d7e22', 'Não há limite', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('05700e4d-60cc-4220-9cce-d588cb5d4eca', 'Em uma árvore binária de busca (ABB), onde ficam os valores MENORES que um nó?', 'Regra da ABB: menores à esquerda, maiores à direita. Vale para todo nó da árvore.', '059b7ee0-44b3-418a-bcd2-596082d8bfc9');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('687e39ed-dfbf-47af-b2fe-2cff6e83b583', '05700e4d-60cc-4220-9cce-d588cb5d4eca', 'Na subárvore da esquerda', TRUE),
    ('1719d1f4-0c1c-4a33-94f0-3514aff91e24', '05700e4d-60cc-4220-9cce-d588cb5d4eca', 'Na subárvore da direita', FALSE),
    ('c889d703-1b49-4c20-aa7c-7c9d5f5b4cc8', '05700e4d-60cc-4220-9cce-d588cb5d4eca', 'Sempre na raiz', FALSE),
    ('14269bac-ad33-43a1-a44c-09b32d77340d', '05700e4d-60cc-4220-9cce-d588cb5d4eca', 'Em qualquer lado, tanto faz', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('2934326f-340e-459e-bf67-2d27ff271ec0', 'O percurso EM ORDEM (esquerda, raiz, direita) de uma ABB visita os valores em qual ordem?', 'Visitando tudo que é menor antes da raiz e tudo que é maior depois, os valores saem ordenados.', '059b7ee0-44b3-418a-bcd2-596082d8bfc9');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('6b442d25-15d6-4b73-acfd-dfa06b483667', '2934326f-340e-459e-bf67-2d27ff271ec0', 'Crescente', TRUE),
    ('1092a1fa-5df2-4d56-9b35-6b20e1af9270', '2934326f-340e-459e-bf67-2d27ff271ec0', 'Decrescente', FALSE),
    ('ae59cfa5-dde0-478f-9e36-f89cff368f1c', '2934326f-340e-459e-bf67-2d27ff271ec0', 'Nível por nível', FALSE),
    ('2e8d3037-1b70-4e74-b719-cd9d6ea64e45', '2934326f-340e-459e-bf67-2d27ff271ec0', 'Na ordem em que foram inseridos', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('9ed29023-61fe-435a-af47-aef1e9513a40', 'Inserindo 50, 30, 70 e 20, nessa ordem, em uma ABB vazia, onde o 20 fica?', '50 é a raiz. 20 < 50 desce para a esquerda e encontra o 30. 20 < 30, esquerda de novo.', '059b7ee0-44b3-418a-bcd2-596082d8bfc9');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('f250f0b2-da6b-4ad5-961a-c603cea7a0cf', '9ed29023-61fe-435a-af47-aef1e9513a40', 'Filho esquerdo do 30', TRUE),
    ('fb0979c9-58c5-479b-aaab-fb8bc957f1cb', '9ed29023-61fe-435a-af47-aef1e9513a40', 'Filho direito do 30', FALSE),
    ('90ffad20-98e4-4f29-b23f-8f0c47aab876', '9ed29023-61fe-435a-af47-aef1e9513a40', 'Filho esquerdo do 70', FALSE),
    ('bffc3323-1952-4454-a1ce-5d2caf7b33d9', '9ed29023-61fe-435a-af47-aef1e9513a40', 'Vira a nova raiz', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('b4cb4b77-17bb-400b-98ca-5e43b1d256e5', 'Inserindo 1, 2, 3, 4 e 5, nessa ordem, em uma ABB, qual fica sendo o custo de uma busca?', 'Cada valor vai sempre para a direita e a árvore degenera: a busca passa nó por nó.', '059b7ee0-44b3-418a-bcd2-596082d8bfc9');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('e2a4389f-c1cc-4d1a-90fe-70fed8e83b23', 'b4cb4b77-17bb-400b-98ca-5e43b1d256e5', 'O(n): a árvore vira uma lista', TRUE),
    ('cbb10780-a385-4d14-96ee-b0e07f76a80d', 'b4cb4b77-17bb-400b-98ca-5e43b1d256e5', 'O(log n), como sempre', FALSE),
    ('896e431e-4200-476d-8363-2bf6cf20b797', 'b4cb4b77-17bb-400b-98ca-5e43b1d256e5', 'O(1): a busca é direta', FALSE),
    ('8050457d-f123-4942-ae33-e2c690abccec', 'b4cb4b77-17bb-400b-98ca-5e43b1d256e5', 'O(n log n)', FALSE);

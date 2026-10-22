INSERT INTO quiz (id, nome, id_npc)
VALUES ('97f495e6-3192-41af-bc6a-c667625b135e', 'Grafos', '9b2e7d41-3c5a-4e86-a1f0-7d4c2b8e6a15');

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('416e9d7c-527e-46f9-a6c3-5776f5db450d', 'Um grafo G = (V, A) é formado por quais conjuntos?', 'V são os vértices (os pontos) e A são as arestas, as ligações entre pares de vértices.', '97f495e6-3192-41af-bc6a-c667625b135e');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('36e5e9b0-cfe9-4cf0-8d97-95475e9e395e', '416e9d7c-527e-46f9-a6c3-5776f5db450d', 'Vértices e arestas', TRUE),
    ('92b5a057-9458-4ec4-8180-4584178bdff6', '416e9d7c-527e-46f9-a6c3-5776f5db450d', 'Raízes e folhas', FALSE),
    ('443c929d-0cd4-4f82-8b2b-0a667b86519a', '416e9d7c-527e-46f9-a6c3-5776f5db450d', 'Chaves e valores', FALSE),
    ('2458c9ee-ef53-4381-8e4c-a5edd19cb114', '416e9d7c-527e-46f9-a6c3-5776f5db450d', 'Linhas e colunas', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('84aecd04-c78e-4038-b68e-0706e7d285f5', 'Em um grafo não direcionado, o que é o GRAU de um vértice?', 'Grau = quantas arestas tocam o vértice. Um vértice com 3 vizinhos tem grau 3.', '97f495e6-3192-41af-bc6a-c667625b135e');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('14971318-12dd-41ed-b405-08aeda1e3cb7', '84aecd04-c78e-4038-b68e-0706e7d285f5', 'O número de arestas ligadas a ele', TRUE),
    ('014d3a07-6ad2-4db7-9e97-d139d4287b86', '84aecd04-c78e-4038-b68e-0706e7d285f5', 'O total de vértices do grafo', FALSE),
    ('aeb42979-356b-4eae-aba1-0f641fa34877', '84aecd04-c78e-4038-b68e-0706e7d285f5', 'O peso da maior aresta do grafo', FALSE),
    ('57ccd0fc-73bf-4630-be88-c36c35736b45', '84aecd04-c78e-4038-b68e-0706e7d285f5', 'A distância dele até o primeiro vértice', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('9b4183be-e205-49e7-a4fe-c1bbec3d81ae', 'Qual estrutura a busca em LARGURA (BFS) usa para guardar os próximos vértices a visitar?', 'A BFS anda em camadas: quem entra primeiro na fila sai primeiro. A DFS é que usa pilha.', '97f495e6-3192-41af-bc6a-c667625b135e');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('377da8ba-4489-410e-90e6-c69fd8d586c3', '9b4183be-e205-49e7-a4fe-c1bbec3d81ae', 'Fila', TRUE),
    ('fb3d3e52-8237-449a-a5a6-2ad13cde10ba', '9b4183be-e205-49e7-a4fe-c1bbec3d81ae', 'Pilha', FALSE),
    ('201df595-a4fd-45e5-84bc-c5522f21f722', '9b4183be-e205-49e7-a4fe-c1bbec3d81ae', 'Árvore binária', FALSE),
    ('34568d3c-8c0a-4df5-922b-2b2bfb8e4ad1', '9b4183be-e205-49e7-a4fe-c1bbec3d81ae', 'Tabela hash', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('ac8eb34b-6976-456b-b97b-ecddcdfbebbe', 'Quanto espaço ocupa a MATRIZ de adjacência de um grafo com n vértices?', 'É uma tabela n por n: uma célula para cada par de vértices, exista a aresta ou não.', '97f495e6-3192-41af-bc6a-c667625b135e');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('0cdd6ade-00c8-477d-92ab-bf815740fd82', 'ac8eb34b-6976-456b-b97b-ecddcdfbebbe', 'O(n²)', TRUE),
    ('0e24c6a7-b83d-42f4-a42a-0bfb92dd62d0', 'ac8eb34b-6976-456b-b97b-ecddcdfbebbe', 'O(n)', FALSE),
    ('516f8270-35f1-4b22-9be6-9c390baa7245', 'ac8eb34b-6976-456b-b97b-ecddcdfbebbe', 'O(log n)', FALSE),
    ('3de43f25-0d9c-4fa5-9105-8891a970fd71', 'ac8eb34b-6976-456b-b97b-ecddcdfbebbe', 'O(1)', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('8429ada5-0d60-478c-91da-aec8c9e7368f', 'Em um grafo DIRECIONADO, o que a aresta (A, B) indica?', 'No dígrafo a aresta tem sentido, como rua de mão única. Para voltar, precisaria existir (B, A).', '97f495e6-3192-41af-bc6a-c667625b135e');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('76e434bf-ef88-4c55-b365-7e94ffcc72cf', '8429ada5-0d60-478c-91da-aec8c9e7368f', 'Dá para ir de A até B, mas não necessariamente voltar', TRUE),
    ('0dc27f7d-007f-4b8f-adba-b51b19f73421', '8429ada5-0d60-478c-91da-aec8c9e7368f', 'Dá para ir e voltar entre A e B', FALSE),
    ('003dbe10-7ea6-40a1-8f82-fc28f31bc9c1', '8429ada5-0d60-478c-91da-aec8c9e7368f', 'A e B são o mesmo vértice', FALSE),
    ('a66a01bd-e5a7-41a3-a473-9d0badc7b684', '8429ada5-0d60-478c-91da-aec8c9e7368f', 'A e B não podem ter outras arestas', FALSE);

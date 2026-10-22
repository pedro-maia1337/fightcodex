INSERT INTO quiz (id, nome, id_npc)
VALUES ('ec533ce1-003b-4b91-baac-3120d9dc0f84', 'Lista Encadeada', 'e9828236-e8bb-47a9-b470-7c40c3d50aa9');

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('d3978bd8-4b66-4513-8dc1-68947bded93c', 'Em uma lista simplesmente encadeada, o que cada nó guarda?', 'Cada nó tem duas partes: o dado e o ponteiro PROX, que aponta para o nó seguinte.', 'ec533ce1-003b-4b91-baac-3120d9dc0f84');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('5e2fca1e-c8d4-4cbc-8ea1-abd3e7001480', 'd3978bd8-4b66-4513-8dc1-68947bded93c', 'Um valor e a referência para o próximo nó', TRUE),
    ('920d3a68-ee61-4f19-bafb-ac27166d039d', 'd3978bd8-4b66-4513-8dc1-68947bded93c', 'Apenas o índice da sua posição na memória', FALSE),
    ('5ff19c23-36cb-4919-a699-4fe94ed77cbd', 'd3978bd8-4b66-4513-8dc1-68947bded93c', 'Um valor e referências para todos os outros nós', FALSE),
    ('c8197719-96b3-4059-a169-e7100d3dc4e5', 'd3978bd8-4b66-4513-8dc1-68947bded93c', 'Somente o endereço do primeiro nó da lista', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('043250a1-4916-41d3-b639-baaf32df2f1a', 'Qual é o custo de inserir um novo elemento no INÍCIO de uma lista encadeada?', 'O nó novo aponta para a antiga cabeça e a cabeça passa a ser ele. Nenhum nó é deslocado.', 'ec533ce1-003b-4b91-baac-3120d9dc0f84');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('50759a28-a005-4757-b9da-149d2a61516e', '043250a1-4916-41d3-b639-baaf32df2f1a', 'O(1): basta ajustar dois ponteiros', TRUE),
    ('a43f467c-9ff2-462c-9b37-63afa37a25da', '043250a1-4916-41d3-b639-baaf32df2f1a', 'O(n): é preciso deslocar todos os nós', FALSE),
    ('6f31e36c-ed55-4fa2-9821-d081143b876a', '043250a1-4916-41d3-b639-baaf32df2f1a', 'O(log n): como na busca binária', FALSE),
    ('5f127109-08e5-4d7b-b1f8-a4e076db4f96', '043250a1-4916-41d3-b639-baaf32df2f1a', 'O(n²): é preciso reordenar a lista', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('1ea675b1-03a1-4a8c-8f1b-930ecc8efaae', 'Para acessar o 5º elemento de uma lista encadeada, o que é preciso fazer?', 'Os nós ficam espalhados na memória. Só dá para chegar ao 5º seguindo os ponteiros: acesso O(n).', 'ec533ce1-003b-4b91-baac-3120d9dc0f84');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('0efe6c74-6dd1-471c-b3ee-3d4e530fcc15', '1ea675b1-03a1-4a8c-8f1b-930ecc8efaae', 'Percorrer os nós a partir da cabeça, um por um', TRUE),
    ('a77f3c5d-601a-480c-8813-c586ce33b6b3', '1ea675b1-03a1-4a8c-8f1b-930ecc8efaae', 'Calcular o endereço direto, como em um vetor', FALSE),
    ('98091c85-8104-475f-b485-ec149dafbdf2', '1ea675b1-03a1-4a8c-8f1b-930ecc8efaae', 'Fazer uma busca binária na lista', FALSE),
    ('49e8167b-955b-4b5c-8758-3c971ed53c6b', '1ea675b1-03a1-4a8c-8f1b-930ecc8efaae', 'Nada: o acesso a qualquer posição é O(1)', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('8eb705e0-33a3-4fd2-828a-324efceb29f9', 'Como identificamos o último nó de uma lista simplesmente encadeada (não circular)?', 'O fim é marcado por PROX = NULL. Apontar de volta para a cabeça é coisa da lista circular.', 'ec533ce1-003b-4b91-baac-3120d9dc0f84');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('41e3a220-11a1-4c74-88d6-e7957d8403d2', '8eb705e0-33a3-4fd2-828a-324efceb29f9', 'O ponteiro PROX dele é nulo (NULL)', TRUE),
    ('4ff12f9c-ba15-4b8c-b49d-641e25afa24c', '8eb705e0-33a3-4fd2-828a-324efceb29f9', 'Ele aponta para si mesmo', FALSE),
    ('8c057d5f-1f0f-4f9f-bdac-b9630d39d003', '8eb705e0-33a3-4fd2-828a-324efceb29f9', 'O valor guardado nele é zero', FALSE),
    ('5974623b-ce85-4142-a9eb-5dc25e8a89df', '8eb705e0-33a3-4fd2-828a-324efceb29f9', 'Ele aponta de volta para a cabeça', FALSE);

INSERT INTO pergunta (id, conteudo, explicacao, id_quiz)
VALUES ('27051c30-7749-477d-84f2-c23af38a49b2', 'Na lista A → B → C, como removemos o nó B?', 'Basta pular o B: A passa a apontar para C e o B sai do encadeamento.', 'ec533ce1-003b-4b91-baac-3120d9dc0f84');

INSERT INTO alternativa (id, id_pergunta, texto, correta)
VALUES
    ('8025d551-3e09-46c9-a54e-460b7f9aacd8', '27051c30-7749-477d-84f2-c23af38a49b2', 'Fazemos A.prox apontar para C', TRUE),
    ('4e10c339-1d2f-4e86-b3e9-b9e14651ad22', '27051c30-7749-477d-84f2-c23af38a49b2', 'Fazemos C.prox apontar para A', FALSE),
    ('674bdb92-9072-4913-a58d-9b93fefc1bd5', '27051c30-7749-477d-84f2-c23af38a49b2', 'Apagamos o valor de B e mantemos os ponteiros', FALSE),
    ('05a43cc9-d1e0-47bb-8b6b-a8b575329a8c', '27051c30-7749-477d-84f2-c23af38a49b2', 'Deslocamos todos os nós seguintes uma posição', FALSE);

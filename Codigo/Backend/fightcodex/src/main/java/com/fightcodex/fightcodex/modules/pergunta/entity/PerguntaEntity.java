package com.fightcodex.fightcodex.modules.pergunta.entity;

import jakarta.persistence.*;
import lombok.*;

import java.util.UUID;

@Table(name = "pergunta")
@Entity
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
public class PerguntaEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(columnDefinition = "TEXT", nullable = false)
    private String conteudo;

    @Column(columnDefinition = "TEXT")
    private String explicacao;

    @Column(name = "id_quiz", nullable = false)
    private UUID idQuiz;

}

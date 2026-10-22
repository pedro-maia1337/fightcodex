package com.fightcodex.fightcodex.modules.alternativa.entity;

import jakarta.persistence.*;
import lombok.*;

import java.util.UUID;

@Table(name = "alternativa")
@Entity
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
public class AlternativaEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(name = "id_pergunta", nullable = false)
    private UUID idPergunta;

    @Column(columnDefinition = "TEXT", nullable = false)
    private String texto;

    @Column(nullable = false)
    private Boolean correta;

}

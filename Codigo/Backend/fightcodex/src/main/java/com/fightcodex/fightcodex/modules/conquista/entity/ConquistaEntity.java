package com.fightcodex.fightcodex.modules.conquista.entity;

import jakarta.persistence.*;
import lombok.*;

import java.util.UUID;

@Table(name = "conquista")
@Entity
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
public class ConquistaEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(length = 100, nullable = false)
    private String nome;

    @Column(columnDefinition = "TEXT")
    private String descricao;

    @Column(length = 500)
    private String logo;

}

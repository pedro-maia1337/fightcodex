package com.fightcodex.fightcodex.modules.fase.entity;

import jakarta.persistence.*;
import lombok.*;

import java.util.UUID;

@Table(name = "fase")
@Entity
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
public class FaseEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(length = 100, nullable = false)
    private String nome;

    @Column(unique = true)
    private Integer ordem;

}

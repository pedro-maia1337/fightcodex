package com.fightcodex.fightcodex.modules.player.entity;

import jakarta.persistence.*;
import lombok.*;

import java.util.UUID;

@Table(name = "player")
@Entity
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
public class PlayerEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(length = 100, nullable = false)
    private String nome;

    @Column(length = 255, nullable = false, unique = true)
    private String email;

    @Column(length = 255, nullable = false)
    private String senha;

    @Column(nullable = false)
    private Integer saldo;

}

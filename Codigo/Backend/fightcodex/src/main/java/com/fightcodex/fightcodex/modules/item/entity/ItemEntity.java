package com.fightcodex.fightcodex.modules.item.entity;

import jakarta.persistence.*;
import lombok.*;

import java.util.UUID;

@Table(name = "item")
@Entity
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
public class ItemEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(length = 100, nullable = false)
    private String nome;

    @Column(length = 50, nullable = false)
    private String tipo;

    @Column(nullable = false)
    private Integer valor;

}

package com.fightcodex.fightcodex.modules.player.dto;

import lombok.*;

import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class PlayerResponseDTO {
    private UUID id;

    private String nome;

    private String email;

    private Integer saldo;
}

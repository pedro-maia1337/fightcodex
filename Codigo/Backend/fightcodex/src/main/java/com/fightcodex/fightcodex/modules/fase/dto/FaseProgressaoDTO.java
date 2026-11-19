package com.fightcodex.fightcodex.modules.fase.dto;

import lombok.*;

import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class FaseProgressaoDTO {
    private UUID id;

    private String nome;

    private Integer ordem;

    private boolean concluida;

    private boolean desbloqueada;
}

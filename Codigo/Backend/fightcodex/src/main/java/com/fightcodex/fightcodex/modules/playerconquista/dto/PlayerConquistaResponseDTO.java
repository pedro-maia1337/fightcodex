package com.fightcodex.fightcodex.modules.playerconquista.dto;

import lombok.*;

import java.time.OffsetDateTime;
import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class PlayerConquistaResponseDTO {
    private UUID idConquista;

    private String nome;

    private String descricao;

    private String logo;

    private OffsetDateTime data;
}

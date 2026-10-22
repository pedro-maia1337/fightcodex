package com.fightcodex.fightcodex.modules.progresso.dto;

import lombok.*;

import java.time.OffsetDateTime;
import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class ProgressoResponseDTO {
    private UUID idFase;

    private String nomeFase;

    private OffsetDateTime data;

    private Integer quantidadeMortes;
}

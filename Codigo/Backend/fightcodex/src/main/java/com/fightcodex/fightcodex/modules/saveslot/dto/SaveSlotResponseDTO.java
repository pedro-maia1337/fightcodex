package com.fightcodex.fightcodex.modules.saveslot.dto;

import lombok.*;

import java.time.OffsetDateTime;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class SaveSlotResponseDTO {

    private Integer slot;

    private String personagemId;

    private Integer saldo;

    private Integer fasesVencidas;

    private String diaLabel;

    private Boolean concluido;

    private String estadoJson;

    private OffsetDateTime atualizadoEm;

}

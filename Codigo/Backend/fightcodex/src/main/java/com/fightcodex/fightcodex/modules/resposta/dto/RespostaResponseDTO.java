package com.fightcodex.fightcodex.modules.resposta.dto;

import lombok.*;

import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class RespostaResponseDTO {
    private UUID idPergunta;

    private UUID idAlternativa;

    private Boolean correta;
}

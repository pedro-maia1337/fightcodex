package com.fightcodex.fightcodex.modules.resposta.dto;

import jakarta.validation.constraints.NotNull;
import lombok.*;

import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class RespostaCreateDTO {

    @NotNull(message = "é obrigatório")
    private UUID idPergunta;

    @NotNull(message = "é obrigatório")
    private UUID idAlternativa;
}

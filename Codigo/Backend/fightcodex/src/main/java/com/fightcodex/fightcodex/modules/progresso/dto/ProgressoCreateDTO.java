package com.fightcodex.fightcodex.modules.progresso.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import lombok.*;

import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class ProgressoCreateDTO {

    @NotNull(message = "é obrigatório")
    private UUID idFase;

    @NotNull(message = "é obrigatório")
    @Min(value = 0, message = "não pode ser negativo")
    private Integer quantidadeMortes;
}

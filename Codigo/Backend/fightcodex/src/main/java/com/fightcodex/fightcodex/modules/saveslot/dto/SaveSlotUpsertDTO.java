package com.fightcodex.fightcodex.modules.saveslot.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import lombok.*;

import java.util.List;
import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class SaveSlotUpsertDTO {

    @NotBlank(message = "é obrigatório")
    private String personagemId;

    @NotNull(message = "é obrigatório")
    @Min(value = 0, message = "não pode ser negativo")
    private Integer saldo;

    @NotNull(message = "é obrigatório")
    @Min(value = 0, message = "não pode ser negativo")
    private Integer fasesVencidas;

    @NotBlank(message = "é obrigatório")
    private String diaLabel;

    @NotNull(message = "é obrigatório")
    private Boolean concluido;

    @NotNull(message = "é obrigatório")
    private String estadoJson;

    private List<UUID> conquistasDesbloqueadas;

}

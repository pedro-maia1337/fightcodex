package com.fightcodex.fightcodex.modules.playerconquista.dto;

import jakarta.validation.constraints.NotNull;
import lombok.*;

import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class PlayerConquistaCreateDTO {

    @NotNull(message = "é obrigatório")
    private UUID idConquista;
}

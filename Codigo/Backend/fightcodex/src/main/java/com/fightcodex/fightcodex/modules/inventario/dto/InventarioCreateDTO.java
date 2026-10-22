package com.fightcodex.fightcodex.modules.inventario.dto;

import jakarta.validation.constraints.NotNull;
import lombok.*;

import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class InventarioCreateDTO {

    @NotNull(message = "é obrigatório")
    private UUID idItem;
}

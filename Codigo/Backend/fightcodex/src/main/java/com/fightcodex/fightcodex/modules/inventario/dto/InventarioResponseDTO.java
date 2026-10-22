package com.fightcodex.fightcodex.modules.inventario.dto;

import lombok.*;

import java.time.OffsetDateTime;
import java.util.UUID;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
@ToString
public class InventarioResponseDTO {
    private UUID idItem;

    private String nome;

    private String tipo;

    private Integer valor;

    private OffsetDateTime dataCompra;
}

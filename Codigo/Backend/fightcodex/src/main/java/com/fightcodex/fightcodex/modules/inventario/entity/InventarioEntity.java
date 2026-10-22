package com.fightcodex.fightcodex.modules.inventario.entity;

import com.fightcodex.fightcodex.modules.item.entity.ItemEntity;
import jakarta.persistence.*;
import lombok.*;

import java.time.OffsetDateTime;

@Table(name = "inventario")
@Entity
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
public class InventarioEntity {

    @EmbeddedId
    private InventarioId id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "id_item", insertable = false, updatable = false)
    private ItemEntity item;

    @Column(name = "data_compra", columnDefinition = "TIMESTAMPTZ", nullable = false)
    private OffsetDateTime dataCompra;

}

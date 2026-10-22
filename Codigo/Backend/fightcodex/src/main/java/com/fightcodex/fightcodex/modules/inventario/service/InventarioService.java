package com.fightcodex.fightcodex.modules.inventario.service;

import com.fightcodex.fightcodex.common.exception.ConflitoException;
import com.fightcodex.fightcodex.common.exception.NaoEncontradoException;
import com.fightcodex.fightcodex.common.exception.RegraNegocioException;
import com.fightcodex.fightcodex.modules.inventario.dto.InventarioCreateDTO;
import com.fightcodex.fightcodex.modules.inventario.dto.InventarioResponseDTO;
import com.fightcodex.fightcodex.modules.inventario.entity.InventarioEntity;
import com.fightcodex.fightcodex.modules.inventario.entity.InventarioId;
import com.fightcodex.fightcodex.modules.inventario.repository.IInventarioRepository;
import com.fightcodex.fightcodex.modules.item.entity.ItemEntity;
import com.fightcodex.fightcodex.modules.item.repository.IItemRepository;
import com.fightcodex.fightcodex.modules.player.entity.PlayerEntity;
import com.fightcodex.fightcodex.modules.player.repository.IPlayerRepository;
import jakarta.transaction.Transactional;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;

import java.time.OffsetDateTime;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class InventarioService {

    private static final String NAO_ENCONTRADO = "Item não encontrado no inventário";
    private static final String ITEM_NAO_ENCONTRADO = "Item não encontrado";
    private static final String PLAYER_NAO_ENCONTRADO = "Player não encontrado";
    private static final String ITEM_EXISTENTE = "Este item já está no inventário.";
    private static final String SALDO_INSUFICIENTE = "Saldo insuficiente para comprar este item.";

    private final IInventarioRepository inventarioRepository;
    private final IItemRepository itemRepository;
    private final IPlayerRepository playerRepository;

    public Page<InventarioResponseDTO> listAll(UUID idPlayer, Pageable pageable) {
        return inventarioRepository.findAllByIdIdPlayer(idPlayer, pageable).map(this::toResponseDTO);
    }

    public InventarioResponseDTO find(UUID idPlayer, UUID idItem) throws NaoEncontradoException {
        return toResponseDTO(inventarioRepository.findWithItemById(new InventarioId(idPlayer, idItem))
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO)));
    }

    @Transactional
    public InventarioResponseDTO create(UUID idPlayer, InventarioCreateDTO inventario)
            throws NaoEncontradoException, ConflitoException, RegraNegocioException {
        PlayerEntity player = playerRepository.findById(idPlayer)
                .orElseThrow(() -> new NaoEncontradoException(PLAYER_NAO_ENCONTRADO));

        ItemEntity item = itemRepository.findById(inventario.getIdItem())
                .orElseThrow(() -> new NaoEncontradoException(ITEM_NAO_ENCONTRADO));

        InventarioId id = new InventarioId(player.getId(), item.getId());

        if (inventarioRepository.existsById(id)) {
            throw new ConflitoException(ITEM_EXISTENTE);
        }

        if (player.getSaldo() < item.getValor()) {
            throw new RegraNegocioException(SALDO_INSUFICIENTE);
        }

        player.setSaldo(player.getSaldo() - item.getValor());
        playerRepository.save(player);

        InventarioEntity created = inventarioRepository.save(InventarioEntity.builder()
                .id(id)
                .item(item)
                .dataCompra(OffsetDateTime.now())
                .build());

        return toResponseDTO(created);
    }

    @Transactional
    public void delete(UUID idPlayer, UUID idItem) throws NaoEncontradoException {
        InventarioEntity existente = inventarioRepository.findById(new InventarioId(idPlayer, idItem))
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO));

        inventarioRepository.delete(existente);
    }

    private InventarioResponseDTO toResponseDTO(InventarioEntity entidade) {
        return InventarioResponseDTO.builder()
                .idItem(entidade.getId().getIdItem())
                .nome(entidade.getItem().getNome())
                .tipo(entidade.getItem().getTipo())
                .valor(entidade.getItem().getValor())
                .dataCompra(entidade.getDataCompra())
                .build();
    }
}

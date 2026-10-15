package com.fightcodex.fightcodex.modules.item.service;

import com.fightcodex.fightcodex.common.exception.NaoEncontradoException;
import com.fightcodex.fightcodex.modules.item.dto.ItemCreateDTO;
import com.fightcodex.fightcodex.modules.item.dto.ItemFilterDTO;
import com.fightcodex.fightcodex.modules.item.dto.ItemResponseDTO;
import com.fightcodex.fightcodex.modules.item.entity.ItemEntity;
import com.fightcodex.fightcodex.modules.item.repository.IItemRepository;
import jakarta.transaction.Transactional;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.util.Locale;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class ItemService {

    private static final String NAO_ENCONTRADO = "Item não encontrado";

    private final IItemRepository itemRepository;

    public Page<ItemResponseDTO> listAllByFilter(Pageable pageable, ItemFilterDTO filtro) {

        String nome = null;
        String tipo = null;

        if (filtro != null) {
            if (StringUtils.hasText(filtro.getNome())) {
                nome = "%" + filtro.getNome().trim().toLowerCase(Locale.ROOT) + "%";
            }
            if (StringUtils.hasText(filtro.getTipo())) {
                tipo = filtro.getTipo().trim();
            }
        }

        return itemRepository.findAllByFilter(nome, tipo, pageable).map(this::toResponseDTO);
    }

    public ItemResponseDTO find(UUID id) throws NaoEncontradoException {
        return toResponseDTO(itemRepository.findById(id)
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO)));
    }

    @Transactional
    public ItemResponseDTO create(ItemCreateDTO item) {
        ItemEntity created = itemRepository.save(ItemEntity.builder()
                .nome(item.getNome().trim())
                .tipo(item.getTipo().trim())
                .valor(item.getValor())
                .build());

        return toResponseDTO(created);
    }

    @Transactional
    public ItemResponseDTO update(ItemCreateDTO item, UUID id) throws NaoEncontradoException {
        ItemEntity existente = itemRepository.findById(id)
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO));

        existente.setNome(item.getNome().trim());
        existente.setTipo(item.getTipo().trim());
        existente.setValor(item.getValor());

        return toResponseDTO(itemRepository.save(existente));
    }

    @Transactional
    public void delete(UUID id) throws NaoEncontradoException {
        ItemEntity existente = itemRepository.findById(id)
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO));

        itemRepository.delete(existente);
    }

    private ItemResponseDTO toResponseDTO(ItemEntity entidade) {
        return ItemResponseDTO.builder()
                .id(entidade.getId())
                .nome(entidade.getNome())
                .tipo(entidade.getTipo())
                .valor(entidade.getValor())
                .build();
    }
}

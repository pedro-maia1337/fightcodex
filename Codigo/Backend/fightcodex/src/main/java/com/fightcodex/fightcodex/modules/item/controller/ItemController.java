package com.fightcodex.fightcodex.modules.item.controller;

import com.fightcodex.fightcodex.modules.item.dto.ItemCreateDTO;
import com.fightcodex.fightcodex.modules.item.dto.ItemFilterDTO;
import com.fightcodex.fightcodex.modules.item.dto.ItemResponseDTO;
import com.fightcodex.fightcodex.modules.item.service.ItemService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@Tag(name = "Item")
@SecurityRequirement(name = "bearerAuth")
@RestController
@RequestMapping("/v1/item")
@RequiredArgsConstructor
public class ItemController {

    private final ItemService itemService;

    @Operation(summary = "Lista itens, com filtro opcional por nome e tipo")
    @GetMapping
    @ResponseStatus(HttpStatus.OK)
    public Page<ItemResponseDTO> listAll(@PageableDefault(sort = "nome") Pageable pageable,
                                         @ModelAttribute ItemFilterDTO filtro) {
        return itemService.listAllByFilter(pageable, filtro);
    }

    @Operation(summary = "Busca um item pelo id")
    @GetMapping("/{id}")
    @ResponseStatus(HttpStatus.OK)
    public ItemResponseDTO find(@PathVariable UUID id) {
        return itemService.find(id);
    }

    @Operation(summary = "Cadastra um item")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public ItemResponseDTO create(@Valid @RequestBody ItemCreateDTO item) {
        return itemService.create(item);
    }

    @Operation(summary = "Atualiza um item")
    @PutMapping("/{id}")
    @ResponseStatus(HttpStatus.OK)
    public ItemResponseDTO update(@Valid @RequestBody ItemCreateDTO item, @PathVariable UUID id) {
        return itemService.update(item, id);
    }

    @Operation(summary = "Exclui um item (remove também das compras nos inventários)")
    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@PathVariable UUID id) {
        itemService.delete(id);
    }

}

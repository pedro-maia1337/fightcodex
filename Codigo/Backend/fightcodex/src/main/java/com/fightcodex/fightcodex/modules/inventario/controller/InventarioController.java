package com.fightcodex.fightcodex.modules.inventario.controller;

import com.fightcodex.fightcodex.modules.inventario.dto.InventarioCreateDTO;
import com.fightcodex.fightcodex.modules.inventario.dto.InventarioResponseDTO;
import com.fightcodex.fightcodex.modules.inventario.service.InventarioService;
import com.fightcodex.fightcodex.security.PlayerAutenticado;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@Tag(name = "Inventario")
@SecurityRequirement(name = "bearerAuth")
@RestController
@RequestMapping("/v1/inventario")
@RequiredArgsConstructor
public class InventarioController {

    private final InventarioService inventarioService;

    @Operation(summary = "Lista os itens do inventário do player autenticado")
    @GetMapping
    @ResponseStatus(HttpStatus.OK)
    public Page<InventarioResponseDTO> listAll(@AuthenticationPrincipal PlayerAutenticado player,
                                               @PageableDefault(sort = "dataCompra", direction = Sort.Direction.DESC) Pageable pageable) {
        return inventarioService.listAll(player.getId(), pageable);
    }

    @Operation(summary = "Busca um item do inventário do player autenticado")
    @GetMapping("/{idItem}")
    @ResponseStatus(HttpStatus.OK)
    public InventarioResponseDTO find(@AuthenticationPrincipal PlayerAutenticado player, @PathVariable UUID idItem) {
        return inventarioService.find(player.getId(), idItem);
    }

    @Operation(summary = "Compra um item: debita o valor do saldo e adiciona ao inventário")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public InventarioResponseDTO create(@AuthenticationPrincipal PlayerAutenticado player,
                                        @Valid @RequestBody InventarioCreateDTO inventario) {
        return inventarioService.create(player.getId(), inventario);
    }

    @Operation(summary = "Remove um item do inventário do player autenticado")
    @DeleteMapping("/{idItem}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal PlayerAutenticado player, @PathVariable UUID idItem) {
        inventarioService.delete(player.getId(), idItem);
    }

}

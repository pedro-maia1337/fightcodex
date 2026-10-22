package com.fightcodex.fightcodex.modules.progresso.controller;

import com.fightcodex.fightcodex.modules.progresso.dto.ProgressoCreateDTO;
import com.fightcodex.fightcodex.modules.progresso.dto.ProgressoResponseDTO;
import com.fightcodex.fightcodex.modules.progresso.dto.ProgressoUpdateDTO;
import com.fightcodex.fightcodex.modules.progresso.service.ProgressoService;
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

@Tag(name = "Progresso")
@SecurityRequirement(name = "bearerAuth")
@RestController
@RequestMapping("/v1/progresso")
@RequiredArgsConstructor
public class ProgressoController {

    private final ProgressoService progressoService;

    @Operation(summary = "Lista o progresso do player autenticado nas fases")
    @GetMapping
    @ResponseStatus(HttpStatus.OK)
    public Page<ProgressoResponseDTO> listAll(@AuthenticationPrincipal PlayerAutenticado player,
                                              @PageableDefault(sort = "data", direction = Sort.Direction.DESC) Pageable pageable) {
        return progressoService.listAll(player.getId(), pageable);
    }

    @Operation(summary = "Busca o progresso do player autenticado em uma fase")
    @GetMapping("/{idFase}")
    @ResponseStatus(HttpStatus.OK)
    public ProgressoResponseDTO find(@AuthenticationPrincipal PlayerAutenticado player, @PathVariable UUID idFase) {
        return progressoService.find(player.getId(), idFase);
    }

    @Operation(summary = "Registra o progresso do player autenticado em uma fase")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public ProgressoResponseDTO create(@AuthenticationPrincipal PlayerAutenticado player,
                                       @Valid @RequestBody ProgressoCreateDTO progresso) {
        return progressoService.create(player.getId(), progresso);
    }

    @Operation(summary = "Atualiza o progresso do player autenticado em uma fase")
    @PutMapping("/{idFase}")
    @ResponseStatus(HttpStatus.OK)
    public ProgressoResponseDTO update(@AuthenticationPrincipal PlayerAutenticado player,
                                       @Valid @RequestBody ProgressoUpdateDTO progresso,
                                       @PathVariable UUID idFase) {
        return progressoService.update(player.getId(), progresso, idFase);
    }

    @Operation(summary = "Exclui o progresso do player autenticado em uma fase")
    @DeleteMapping("/{idFase}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal PlayerAutenticado player, @PathVariable UUID idFase) {
        progressoService.delete(player.getId(), idFase);
    }

}

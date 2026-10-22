package com.fightcodex.fightcodex.modules.resposta.controller;

import com.fightcodex.fightcodex.modules.resposta.dto.RespostaCreateDTO;
import com.fightcodex.fightcodex.modules.resposta.dto.RespostaFilterDTO;
import com.fightcodex.fightcodex.modules.resposta.dto.RespostaResponseDTO;
import com.fightcodex.fightcodex.modules.resposta.dto.RespostaUpdateDTO;
import com.fightcodex.fightcodex.modules.resposta.service.RespostaService;
import com.fightcodex.fightcodex.security.PlayerAutenticado;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@Tag(name = "Resposta")
@SecurityRequirement(name = "bearerAuth")
@RestController
@RequestMapping("/v1/resposta")
@RequiredArgsConstructor
public class RespostaController {

    private final RespostaService respostaService;

    @Operation(summary = "Lista as respostas do player autenticado, com filtro opcional por quiz")
    @GetMapping
    @ResponseStatus(HttpStatus.OK)
    public Page<RespostaResponseDTO> listAll(@AuthenticationPrincipal PlayerAutenticado player,
                                             @PageableDefault Pageable pageable,
                                             @ModelAttribute RespostaFilterDTO filtro) {
        return respostaService.listAllByFilter(player.getId(), pageable, filtro);
    }

    @Operation(summary = "Busca a resposta do player autenticado para uma pergunta")
    @GetMapping("/{idPergunta}")
    @ResponseStatus(HttpStatus.OK)
    public RespostaResponseDTO find(@AuthenticationPrincipal PlayerAutenticado player, @PathVariable UUID idPergunta) {
        return respostaService.find(player.getId(), idPergunta);
    }

    @Operation(summary = "Registra a resposta do player autenticado para uma pergunta")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public RespostaResponseDTO create(@AuthenticationPrincipal PlayerAutenticado player,
                                      @Valid @RequestBody RespostaCreateDTO resposta) {
        return respostaService.create(player.getId(), resposta);
    }

    @Operation(summary = "Altera a alternativa respondida pelo player autenticado")
    @PutMapping("/{idPergunta}")
    @ResponseStatus(HttpStatus.OK)
    public RespostaResponseDTO update(@AuthenticationPrincipal PlayerAutenticado player,
                                      @Valid @RequestBody RespostaUpdateDTO resposta,
                                      @PathVariable UUID idPergunta) {
        return respostaService.update(player.getId(), resposta, idPergunta);
    }

    @Operation(summary = "Exclui a resposta do player autenticado para uma pergunta")
    @DeleteMapping("/{idPergunta}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal PlayerAutenticado player, @PathVariable UUID idPergunta) {
        respostaService.delete(player.getId(), idPergunta);
    }

}

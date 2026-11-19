package com.fightcodex.fightcodex.modules.progresso.service;

import com.fightcodex.fightcodex.common.exception.ConflitoException;
import com.fightcodex.fightcodex.common.exception.NaoEncontradoException;
import com.fightcodex.fightcodex.common.exception.RegraNegocioException;
import com.fightcodex.fightcodex.modules.fase.entity.FaseEntity;
import com.fightcodex.fightcodex.modules.fase.repository.IFaseRepository;
import com.fightcodex.fightcodex.modules.fase.service.FaseService;
import com.fightcodex.fightcodex.modules.player.entity.PlayerEntity;
import com.fightcodex.fightcodex.modules.player.repository.IPlayerRepository;
import com.fightcodex.fightcodex.modules.progresso.dto.ProgressoCreateDTO;
import com.fightcodex.fightcodex.modules.progresso.dto.ProgressoResponseDTO;
import com.fightcodex.fightcodex.modules.progresso.dto.ProgressoUpdateDTO;
import com.fightcodex.fightcodex.modules.progresso.entity.ProgressoEntity;
import com.fightcodex.fightcodex.modules.progresso.entity.ProgressoId;
import com.fightcodex.fightcodex.modules.progresso.repository.IProgressoRepository;
import jakarta.transaction.Transactional;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;

import java.time.OffsetDateTime;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class ProgressoService {

    private static final String NAO_ENCONTRADO = "Progresso não encontrado";
    private static final String FASE_NAO_ENCONTRADA = "Fase não encontrada";
    private static final String PLAYER_NAO_ENCONTRADO = "Player não encontrado";
    private static final String PROGRESSO_EXISTENTE = "Já existe progresso registrado para esta fase.";
    private static final int MOEDAS_POR_FASE = 50;

    private final IProgressoRepository progressoRepository;
    private final IFaseRepository faseRepository;
    private final IPlayerRepository playerRepository;
    private final FaseService faseService;

    public Page<ProgressoResponseDTO> listAll(UUID idPlayer, Pageable pageable) {
        return progressoRepository.findAllByIdIdPlayer(idPlayer, pageable).map(this::toResponseDTO);
    }

    public ProgressoResponseDTO find(UUID idPlayer, UUID idFase) throws NaoEncontradoException {
        return toResponseDTO(progressoRepository.findWithFaseById(new ProgressoId(idPlayer, idFase))
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO)));
    }

    @Transactional
    public ProgressoResponseDTO create(UUID idPlayer, ProgressoCreateDTO progresso)
            throws NaoEncontradoException, ConflitoException, RegraNegocioException {
        FaseEntity fase = faseRepository.findById(progresso.getIdFase())
                .orElseThrow(() -> new NaoEncontradoException(FASE_NAO_ENCONTRADA));

        ProgressoId id = new ProgressoId(idPlayer, fase.getId());

        if (progressoRepository.existsById(id)) {
            throw new ConflitoException(PROGRESSO_EXISTENTE);
        }

        faseService.exigirDesbloqueio(idPlayer, fase);

        PlayerEntity player = playerRepository.findById(idPlayer)
                .orElseThrow(() -> new NaoEncontradoException(PLAYER_NAO_ENCONTRADO));

        player.setSaldo(player.getSaldo() + MOEDAS_POR_FASE);
        playerRepository.save(player);

        ProgressoEntity created = progressoRepository.save(ProgressoEntity.builder()
                .id(id)
                .fase(fase)
                .data(OffsetDateTime.now())
                .quantidadeMortes(progresso.getQuantidadeMortes())
                .build());

        return toResponseDTO(created);
    }

    @Transactional
    public ProgressoResponseDTO update(UUID idPlayer, ProgressoUpdateDTO progresso, UUID idFase) throws NaoEncontradoException {
        ProgressoEntity existente = progressoRepository.findWithFaseById(new ProgressoId(idPlayer, idFase))
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO));

        existente.setQuantidadeMortes(progresso.getQuantidadeMortes());
        existente.setData(OffsetDateTime.now());

        return toResponseDTO(progressoRepository.save(existente));
    }

    @Transactional
    public void delete(UUID idPlayer, UUID idFase) throws NaoEncontradoException {
        ProgressoEntity existente = progressoRepository.findById(new ProgressoId(idPlayer, idFase))
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO));

        progressoRepository.delete(existente);
    }

    private ProgressoResponseDTO toResponseDTO(ProgressoEntity entidade) {
        return ProgressoResponseDTO.builder()
                .idFase(entidade.getId().getIdFase())
                .nomeFase(entidade.getFase().getNome())
                .data(entidade.getData())
                .quantidadeMortes(entidade.getQuantidadeMortes())
                .build();
    }
}

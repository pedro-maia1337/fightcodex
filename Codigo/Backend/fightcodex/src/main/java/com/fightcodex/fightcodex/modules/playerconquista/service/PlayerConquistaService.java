package com.fightcodex.fightcodex.modules.playerconquista.service;

import com.fightcodex.fightcodex.common.exception.ConflitoException;
import com.fightcodex.fightcodex.common.exception.NaoEncontradoException;
import com.fightcodex.fightcodex.modules.conquista.entity.ConquistaEntity;
import com.fightcodex.fightcodex.modules.conquista.repository.IConquistaRepository;
import com.fightcodex.fightcodex.modules.playerconquista.dto.PlayerConquistaCreateDTO;
import com.fightcodex.fightcodex.modules.playerconquista.dto.PlayerConquistaResponseDTO;
import com.fightcodex.fightcodex.modules.playerconquista.entity.PlayerConquistaEntity;
import com.fightcodex.fightcodex.modules.playerconquista.entity.PlayerConquistaId;
import com.fightcodex.fightcodex.modules.playerconquista.repository.IPlayerConquistaRepository;
import jakarta.transaction.Transactional;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;

import java.time.OffsetDateTime;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PlayerConquistaService {

    private static final String NAO_ENCONTRADO = "Conquista não desbloqueada pelo player";
    private static final String CONQUISTA_NAO_ENCONTRADA = "Conquista não encontrada";
    private static final String CONQUISTA_EXISTENTE = "Esta conquista já foi desbloqueada.";

    private final IPlayerConquistaRepository playerConquistaRepository;
    private final IConquistaRepository conquistaRepository;

    public Page<PlayerConquistaResponseDTO> listAll(UUID idPlayer, Pageable pageable) {
        return playerConquistaRepository.findAllByIdIdPlayer(idPlayer, pageable).map(this::toResponseDTO);
    }

    public PlayerConquistaResponseDTO find(UUID idPlayer, UUID idConquista) throws NaoEncontradoException {
        return toResponseDTO(playerConquistaRepository.findWithConquistaById(new PlayerConquistaId(idPlayer, idConquista))
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO)));
    }

    @Transactional
    public PlayerConquistaResponseDTO create(UUID idPlayer, PlayerConquistaCreateDTO playerConquista)
            throws NaoEncontradoException, ConflitoException {
        ConquistaEntity conquista = conquistaRepository.findById(playerConquista.getIdConquista())
                .orElseThrow(() -> new NaoEncontradoException(CONQUISTA_NAO_ENCONTRADA));

        PlayerConquistaId id = new PlayerConquistaId(idPlayer, conquista.getId());

        if (playerConquistaRepository.existsById(id)) {
            throw new ConflitoException(CONQUISTA_EXISTENTE);
        }

        PlayerConquistaEntity created = playerConquistaRepository.save(PlayerConquistaEntity.builder()
                .id(id)
                .conquista(conquista)
                .data(OffsetDateTime.now())
                .build());

        return toResponseDTO(created);
    }

    @Transactional
    public void delete(UUID idPlayer, UUID idConquista) throws NaoEncontradoException {
        PlayerConquistaEntity existente = playerConquistaRepository.findById(new PlayerConquistaId(idPlayer, idConquista))
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO));

        playerConquistaRepository.delete(existente);
    }

    private PlayerConquistaResponseDTO toResponseDTO(PlayerConquistaEntity entidade) {
        return PlayerConquistaResponseDTO.builder()
                .idConquista(entidade.getId().getIdConquista())
                .nome(entidade.getConquista().getNome())
                .descricao(entidade.getConquista().getDescricao())
                .logo(entidade.getConquista().getLogo())
                .data(entidade.getData())
                .build();
    }
}

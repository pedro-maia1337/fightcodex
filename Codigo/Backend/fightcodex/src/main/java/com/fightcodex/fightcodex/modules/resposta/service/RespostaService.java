package com.fightcodex.fightcodex.modules.resposta.service;

import com.fightcodex.fightcodex.common.exception.ConflitoException;
import com.fightcodex.fightcodex.common.exception.NaoEncontradoException;
import com.fightcodex.fightcodex.common.exception.RegraNegocioException;
import com.fightcodex.fightcodex.modules.alternativa.entity.AlternativaEntity;
import com.fightcodex.fightcodex.modules.alternativa.repository.IAlternativaRepository;
import com.fightcodex.fightcodex.modules.pergunta.entity.PerguntaEntity;
import com.fightcodex.fightcodex.modules.pergunta.repository.IPerguntaRepository;
import com.fightcodex.fightcodex.modules.resposta.dto.RespostaCreateDTO;
import com.fightcodex.fightcodex.modules.resposta.dto.RespostaFilterDTO;
import com.fightcodex.fightcodex.modules.resposta.dto.RespostaResponseDTO;
import com.fightcodex.fightcodex.modules.resposta.dto.RespostaUpdateDTO;
import com.fightcodex.fightcodex.modules.resposta.entity.RespostaEntity;
import com.fightcodex.fightcodex.modules.resposta.entity.RespostaId;
import com.fightcodex.fightcodex.modules.resposta.repository.IRespostaRepository;
import jakarta.transaction.Transactional;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;

import java.util.UUID;

@Service
@RequiredArgsConstructor
public class RespostaService {

    private static final String NAO_ENCONTRADO = "Resposta não encontrada";
    private static final String PERGUNTA_NAO_ENCONTRADA = "Pergunta não encontrada";
    private static final String ALTERNATIVA_NAO_ENCONTRADA = "Alternativa não encontrada";
    private static final String RESPOSTA_EXISTENTE = "Esta pergunta já foi respondida.";
    private static final String ALTERNATIVA_INVALIDA = "A alternativa não pertence à pergunta informada.";

    private final IRespostaRepository respostaRepository;
    private final IPerguntaRepository perguntaRepository;
    private final IAlternativaRepository alternativaRepository;

    public Page<RespostaResponseDTO> listAllByFilter(UUID idPlayer, Pageable pageable, RespostaFilterDTO filtro) {
        if (filtro != null && filtro.getIdQuiz() != null) {
            return respostaRepository.findAllByIdIdPlayerAndPerguntaIdQuiz(idPlayer, filtro.getIdQuiz(), pageable)
                    .map(this::toResponseDTO);
        }

        return respostaRepository.findAllByIdIdPlayer(idPlayer, pageable).map(this::toResponseDTO);
    }

    public RespostaResponseDTO find(UUID idPlayer, UUID idPergunta) throws NaoEncontradoException {
        return toResponseDTO(respostaRepository.findWithAlternativaById(new RespostaId(idPergunta, idPlayer))
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO)));
    }

    @Transactional
    public RespostaResponseDTO create(UUID idPlayer, RespostaCreateDTO resposta)
            throws NaoEncontradoException, ConflitoException, RegraNegocioException {
        PerguntaEntity pergunta = perguntaRepository.findById(resposta.getIdPergunta())
                .orElseThrow(() -> new NaoEncontradoException(PERGUNTA_NAO_ENCONTRADA));

        RespostaId id = new RespostaId(pergunta.getId(), idPlayer);

        if (respostaRepository.existsById(id)) {
            throw new ConflitoException(RESPOSTA_EXISTENTE);
        }

        RespostaEntity created = respostaRepository.save(RespostaEntity.builder()
                .id(id)
                .pergunta(pergunta)
                .alternativa(buscarAlternativa(resposta.getIdAlternativa(), pergunta.getId()))
                .build());

        return toResponseDTO(created);
    }

    @Transactional
    public RespostaResponseDTO update(UUID idPlayer, RespostaUpdateDTO resposta, UUID idPergunta)
            throws NaoEncontradoException, RegraNegocioException {
        RespostaEntity existente = respostaRepository.findById(new RespostaId(idPergunta, idPlayer))
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO));

        existente.setAlternativa(buscarAlternativa(resposta.getIdAlternativa(), idPergunta));

        return toResponseDTO(respostaRepository.save(existente));
    }

    @Transactional
    public void delete(UUID idPlayer, UUID idPergunta) throws NaoEncontradoException {
        RespostaEntity existente = respostaRepository.findById(new RespostaId(idPergunta, idPlayer))
                .orElseThrow(() -> new NaoEncontradoException(NAO_ENCONTRADO));

        respostaRepository.delete(existente);
    }

    private AlternativaEntity buscarAlternativa(UUID idAlternativa, UUID idPergunta)
            throws NaoEncontradoException, RegraNegocioException {
        AlternativaEntity alternativa = alternativaRepository.findById(idAlternativa)
                .orElseThrow(() -> new NaoEncontradoException(ALTERNATIVA_NAO_ENCONTRADA));

        if (!alternativa.getIdPergunta().equals(idPergunta)) {
            throw new RegraNegocioException(ALTERNATIVA_INVALIDA);
        }

        return alternativa;
    }

    private RespostaResponseDTO toResponseDTO(RespostaEntity entidade) {
        return RespostaResponseDTO.builder()
                .idPergunta(entidade.getId().getIdPergunta())
                .idAlternativa(entidade.getAlternativa().getId())
                .correta(entidade.getAlternativa().getCorreta())
                .build();
    }
}

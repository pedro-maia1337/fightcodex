package com.fightcodex.fightcodex.modules.resposta.entity;

import com.fightcodex.fightcodex.modules.alternativa.entity.AlternativaEntity;
import com.fightcodex.fightcodex.modules.pergunta.entity.PerguntaEntity;
import jakarta.persistence.*;
import lombok.*;

@Table(name = "resposta")
@Entity
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
public class RespostaEntity {

    @EmbeddedId
    private RespostaId id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "id_pergunta", insertable = false, updatable = false)
    private PerguntaEntity pergunta;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "id_alternativa", nullable = false)
    private AlternativaEntity alternativa;

}

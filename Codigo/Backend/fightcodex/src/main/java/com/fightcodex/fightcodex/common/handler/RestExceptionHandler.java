package com.fightcodex.fightcodex.common.handler;

import com.fightcodex.fightcodex.common.exception.ConflitoException;
import com.fightcodex.fightcodex.common.exception.CredenciaisInvalidasException;
import com.fightcodex.fightcodex.common.exception.NaoEncontradoException;
import com.fightcodex.fightcodex.common.exception.RegraNegocioException;
import org.hibernate.query.sqm.PathElementException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.InvalidDataAccessApiUsageException;
import org.springframework.data.core.PropertyReferenceException;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ControllerAdvice;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.context.request.WebRequest;
import org.springframework.web.servlet.mvc.method.annotation.ResponseEntityExceptionHandler;

import java.util.LinkedHashMap;
import java.util.Map;

@ControllerAdvice
public class RestExceptionHandler extends ResponseEntityExceptionHandler {

    @Override
    protected ResponseEntity<Object> handleMethodArgumentNotValid(MethodArgumentNotValidException exception,
                                                                  HttpHeaders headers,
                                                                  HttpStatusCode status,
                                                                  WebRequest request) {
        Map<String, String> erros = new LinkedHashMap<>();
        exception.getBindingResult().getFieldErrors()
                .forEach(erro -> erros.putIfAbsent(erro.getField(), erro.getDefaultMessage()));

        ProblemDetail problema = ProblemDetail.forStatusAndDetail(HttpStatus.BAD_REQUEST, "Dados inválidos");
        problema.setProperty("erros", erros);

        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(problema);
    }

    @ExceptionHandler(InvalidDataAccessApiUsageException.class)
    private ResponseEntity<String> usoInvalidoHandler(InvalidDataAccessApiUsageException exception) {
        Throwable causa = exception.getMostSpecificCause();

        if (causa instanceof PathElementException || causa instanceof PropertyReferenceException) {
            return ResponseEntity.status(HttpStatus.BAD_REQUEST).body("Parâmetro de ordenação inválido.");
        }

        throw exception;
    }

    @ExceptionHandler(NaoEncontradoException.class)
    private ResponseEntity<String> naoEncontradoHandler(NaoEncontradoException exception) {
        return ResponseEntity.status(HttpStatus.NOT_FOUND).body(exception.getMessage());
    }

    @ExceptionHandler(ConflitoException.class)
    private ResponseEntity<String> conflitoHandler(ConflitoException exception) {
        return ResponseEntity.status(HttpStatus.CONFLICT).body(exception.getMessage());
    }

    @ExceptionHandler(RegraNegocioException.class)
    private ResponseEntity<String> regraNegocioHandler(RegraNegocioException exception) {
        return ResponseEntity.status(HttpStatus.UNPROCESSABLE_CONTENT).body(exception.getMessage());
    }

    @ExceptionHandler(DataIntegrityViolationException.class)
    private ResponseEntity<String> integridadeHandler(DataIntegrityViolationException exception) {
        String detalhe = exception.getMostSpecificCause().getMessage();
        String texto = detalhe == null ? "" : detalhe.toLowerCase();

        String mensagem = texto.contains("email")
                ? "Já existe um registro cadastrado com este e-mail."
                : "Não foi possível salvar: os dados conflitam com um registro existente.";

        return ResponseEntity.status(HttpStatus.CONFLICT).body(mensagem);
    }

    @ExceptionHandler(CredenciaisInvalidasException.class)
    private ResponseEntity<String> credenciaisInvalidasHandler(CredenciaisInvalidasException exception) {
        return ResponseEntity.status(HttpStatus.UNAUTHORIZED).body(exception.getMessage());
    }
}

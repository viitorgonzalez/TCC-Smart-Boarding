package com.smartboarding.smartboarding_api.infrastructure.fcm;

import com.google.firebase.FirebaseApp;
import com.google.firebase.messaging.BatchResponse;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.MessagingErrorCode;
import com.google.firebase.messaging.Notification;
import com.google.firebase.messaging.SendResponse;
import com.smartboarding.smartboarding_api.domain.notification.port.out.FcmPort;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import java.util.List;

@Slf4j
@Component
public class FcmAdapter implements FcmPort {

    @Override
    public List<String> sendToTokens(List<String> tokens, String title, String body) {
        if (FirebaseApp.getApps().isEmpty()) {
            log.warn("Firebase não inicializado. Notificação ignorada: {}", title);
            return List.of();
        }

        List<Message> messages = tokens.stream()
                .map(token -> Message.builder()
                        .setToken(token)
                        .setNotification(Notification.builder()
                                .setTitle(title)
                                .setBody(body)
                                .build())
                        .build())
                .toList();

        try {
            var result = FirebaseMessaging.getInstance().sendEach(messages);
            log.info("FCM: {} enviados, {} falhas. Título: '{}'",
                    result.getSuccessCount(), result.getFailureCount(), title);
            result.getResponses().stream()
                    .filter(r -> !r.isSuccessful() && r.getException() != null)
                    .forEach(r -> log.warn("FCM falhou: {} ({})",
                            r.getException().getMessagingErrorCode(), r.getException().getMessage()));
            return invalidTokens(tokens, result);
        } catch (Exception e) {
            log.error("Erro ao enviar notificações FCM: {}", e.getMessage());
            return List.of();
        }
    }

    /**
     * Tokens que não voltam mais (app desinstalado, token trocado): o FCM responde
     * UNREGISTERED ou INVALID_ARGUMENT. Falha passageira (UNAVAILABLE etc.) fica.
     * As respostas vêm na mesma ordem das mensagens enviadas.
     */
    static List<String> invalidTokens(List<String> tokens, BatchResponse result) {
        List<SendResponse> responses = result.getResponses();
        return java.util.stream.IntStream.range(0, responses.size())
                .filter(i -> !responses.get(i).isSuccessful())
                .filter(i -> {
                    var e = responses.get(i).getException();
                    return e != null && (e.getMessagingErrorCode() == MessagingErrorCode.UNREGISTERED
                            || e.getMessagingErrorCode() == MessagingErrorCode.INVALID_ARGUMENT);
                })
                .mapToObj(tokens::get)
                .toList();
    }
}
